<?php

namespace App\Services;

use App\Models\Announcement;
use App\Models\AnnouncementRecipient;
use App\Models\Employee;
use App\Models\OperationalNotification;
use App\Models\Tenant;
use App\Models\User;
use App\Services\Attendance\ScheduleTimeResolver;
use App\Services\Authentication\EmployeeUserLinkService;
use Carbon\CarbonImmutable;
use Illuminate\Contracts\Pagination\LengthAwarePaginator;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Str;
use Illuminate\Validation\ValidationException;
use Symfony\Component\HttpKernel\Exception\ConflictHttpException;
use Throwable;

class AnnouncementService
{
    private const CHUNK = 500;

    public function __construct(
        private readonly OperationalNotificationService $notifications,
        private readonly EmployeeUserLinkService $links,
        private readonly ScheduleTimeResolver $timeResolver,
    ) {}

    /**
     * Send a message. Recipients are fixed at this moment: employees who join later do not receive it.
     *
     * @param  array{type: string, title: string, body: string, audience: string, location?: string|null, starts_at?: string|null, ends_at?: string|null, remind_minutes_before?: int|string|null, employee_ids?: list<string>}  $data
     */
    public function send(Tenant $tenant, User $actor, array $data): Announcement
    {
        $timezone = $tenant->companyProfile?->timezone;
        if (! is_string($timezone) || ! $this->timeResolver->isValidIanaTimezone($timezone)) {
            throw new ConflictHttpException('A valid company timezone is required to send announcements.');
        }
        $now = CarbonImmutable::now('UTC');
        $startsAt = $this->localTime($data['starts_at'] ?? null, $timezone);
        $endsAt = $this->localTime($data['ends_at'] ?? null, $timezone);
        $minutes = $data['remind_minutes_before'] ?? null;
        $remindAt = $startsAt === null || $minutes === null ? null : $startsAt->subMinutes((int) $minutes);
        if ($startsAt !== null && $startsAt->lessThanOrEqualTo($now)) {
            throw ValidationException::withMessages(['starts_at' => 'The start time must be in the future.']);
        }
        if ($remindAt !== null && $remindAt->lessThanOrEqualTo($now)) {
            throw ValidationException::withMessages(['remind_minutes_before' => 'The reminder time has already passed.']);
        }

        return DB::transaction(function () use ($tenant, $actor, $data, $timezone, $startsAt, $endsAt, $remindAt, $now): Announcement {
            $employeeIds = $this->recipientIds($tenant, $data);
            $announcement = Announcement::query()->create([
                'tenant_id' => $tenant->getKey(),
                'type' => $data['type'],
                'title' => $data['title'],
                'body' => $data['body'],
                'location' => $data['location'] ?? null,
                'audience' => $data['audience'],
                'starts_at' => $startsAt,
                'ends_at' => $endsAt,
                'timezone' => $timezone,
                'remind_at' => $remindAt,
                'created_by_user_id' => $actor->getKey(),
            ]);
            foreach (array_chunk($employeeIds, self::CHUNK) as $chunk) {
                AnnouncementRecipient::query()->insert(array_map(fn (string $employeeId): array => [
                    'id' => (string) Str::uuid7(),
                    'tenant_id' => $tenant->getKey(),
                    'announcement_id' => $announcement->getKey(),
                    'employee_id' => $employeeId,
                    'created_at' => $now,
                    'updated_at' => $now,
                ], $chunk));
            }
            $this->notify($tenant, $announcement, 'announcement_published');

            return $this->find($tenant, $announcement->getKey());
        });
    }

    public function cancel(Tenant $tenant, User $actor, string $id): Announcement
    {
        return DB::transaction(function () use ($tenant, $actor, $id): Announcement {
            $announcement = Announcement::query()->where('tenant_id', $tenant->getKey())->lockForUpdate()->findOrFail($id);
            if ($announcement->cancelled_at !== null) {
                throw new ConflictHttpException('This announcement was already cancelled.');
            }
            if ($announcement->hasStarted()) {
                throw new ConflictHttpException('An announcement cannot be cancelled after its start time.');
            }
            $announcement->update(['cancelled_at' => now('UTC'), 'cancelled_by_user_id' => $actor->getKey()]);
            $this->notify($tenant, $announcement, 'announcement_cancelled');

            return $this->find($tenant, $id);
        });
    }

    /**
     * @param  array{type?: string|null, search?: string|null}  $filters
     * @return LengthAwarePaginator<int, Announcement>
     */
    public function list(Tenant $tenant, array $filters, int $perPage): LengthAwarePaginator
    {
        return Announcement::query()->where('tenant_id', $tenant->getKey())
            ->when($filters['type'] ?? null, fn ($query, string $type) => $query->where('type', $type))
            ->when($filters['search'] ?? null, fn ($query, string $search) => $query->where(
                'title', 'like', '%'.str_replace(['%', '_'], ['\\%', '\\_'], trim($search)).'%',
            ))
            ->with('createdBy')
            ->withCount($this->counts())
            ->orderByDesc('created_at')->orderByDesc('id')
            ->paginate($perPage)->withQueryString();
    }

    public function find(Tenant $tenant, string $id): Announcement
    {
        return Announcement::query()->where('tenant_id', $tenant->getKey())
            ->with('createdBy')->withCount($this->counts())->findOrFail($id);
    }

    /**
     * @return LengthAwarePaginator<int, AnnouncementRecipient>
     */
    public function recipients(Announcement $announcement, int $perPage): LengthAwarePaginator
    {
        return AnnouncementRecipient::query()
            ->where('announcement_recipients.tenant_id', $announcement->tenant_id)
            ->where('announcement_id', $announcement->getKey())
            ->join('employees', 'employees.id', '=', 'announcement_recipients.employee_id')
            ->select('announcement_recipients.*')->with('employee')
            ->orderBy('employees.first_name')->orderBy('employees.employee_number')
            ->paginate($perPage)->withQueryString();
    }

    /**
     * @return LengthAwarePaginator<int, AnnouncementRecipient>
     */
    public function mine(Tenant $tenant, User $user, bool $upcoming, int $perPage): LengthAwarePaginator
    {
        return AnnouncementRecipient::query()
            ->where('tenant_id', $tenant->getKey())
            ->where('employee_id', $this->employeeId($tenant, $user))
            ->when($upcoming, fn (Builder $query) => $query->whereHas(
                'announcement', fn (Builder $announcement) => $announcement->where('starts_at', '>', now('UTC')),
            ))
            ->with('announcement.createdBy')
            ->orderByDesc('created_at')->orderByDesc('id')
            ->paginate($perPage);
    }

    /** Open a message as its recipient, which also clears its unread notifications. */
    public function read(Tenant $tenant, User $user, string $id): AnnouncementRecipient
    {
        return DB::transaction(function () use ($tenant, $user, $id): AnnouncementRecipient {
            $recipient = AnnouncementRecipient::query()
                ->where('tenant_id', $tenant->getKey())
                ->where('employee_id', $this->employeeId($tenant, $user))
                ->where('announcement_id', $id)
                ->lockForUpdate()->firstOrFail();
            if ($recipient->read_at === null) {
                $recipient->update(['read_at' => now('UTC')]);
            }
            OperationalNotification::query()->where('tenant_id', $tenant->getKey())
                ->where('recipient_user_id', $user->getKey())
                ->where('employee_id', $recipient->employee_id)
                ->where('subject_id', $id)->whereNull('read_at')
                ->update(['read_at' => now('UTC')]);

            return $recipient->load('announcement.createdBy');
        });
    }

    /**
     * Send reminders that are due. Reminders missed until after the start are not sent anymore.
     *
     * @return array{sent: int, failed: int}
     */
    public function remindDue(): array
    {
        $now = now('UTC');
        $result = ['sent' => 0, 'failed' => 0];
        $due = Announcement::query()->whereNull('reminded_at')->whereNull('cancelled_at')
            ->where('remind_at', '<=', $now)->where('starts_at', '>', $now)
            ->orderBy('remind_at')->pluck('id');
        foreach ($due as $id) {
            try {
                $result['sent'] += DB::transaction(function () use ($id): int {
                    $announcement = Announcement::query()->lockForUpdate()->findOrFail($id);
                    if ($announcement->reminded_at !== null || $announcement->cancelled_at !== null) {
                        return 0;
                    }
                    $announcement->update(['reminded_at' => now('UTC')]);
                    $this->notify(Tenant::query()->findOrFail($announcement->tenant_id), $announcement, 'announcement_reminder');

                    return 1;
                });
            } catch (Throwable $exception) {
                $result['failed']++;
                Log::error('Announcement reminder failed.', ['announcement_id' => $id, 'exception' => $exception::class]);
            }
        }

        return $result;
    }

    /**
     * @param  array{audience: string, employee_ids?: list<string>}  $data
     * @return list<string>
     */
    private function recipientIds(Tenant $tenant, array $data): array
    {
        $active = Employee::query()->where('tenant_id', $tenant->getKey())->where('status', 'active');
        if ($data['audience'] === Announcement::AUDIENCE_ALL) {
            $ids = $active->pluck('id')->all();
            if ($ids === []) {
                throw ValidationException::withMessages(['audience' => 'The company has no active employees.']);
            }

            return $ids;
        }
        $requested = array_values(array_unique($data['employee_ids'] ?? []));
        $ids = $active->whereIn('id', $requested)->pluck('id')->all();
        if ($ids === [] || count($ids) !== count($requested)) {
            throw ValidationException::withMessages(['employee_ids' => 'Every recipient must be an active employee of this company.']);
        }

        return $ids;
    }

    private function notify(Tenant $tenant, Announcement $announcement, string $event): void
    {
        $announcement->recipients()->toBase()->select(['id', 'employee_id'])
            ->chunkById(self::CHUNK, fn ($recipients) => $this->notifications->forEmployees(
                $tenant, $recipients->pluck('employee_id')->all(), $event, $announcement->getKey(), [
                    'type' => $announcement->type,
                    'title' => $announcement->title,
                    'starts_at' => $announcement->starts_at?->toIso8601String(),
                ],
            ));
    }

    /** @return array<int|string, mixed> */
    private function counts(): array
    {
        return ['recipients', 'recipients as read_count' => fn ($query) => $query->whereNotNull('read_at')];
    }

    private function employeeId(Tenant $tenant, User $user): string
    {
        $link = $this->links->currentForUser($tenant, $user);
        abort_if($link === null, 403);
        abort_if($this->notifications->eligibilityFailure($tenant, $link->employee_id, $user, 'employee') !== null, 403);

        return $link->employee_id;
    }

    private function localTime(?string $value, string $timezone): ?CarbonImmutable
    {
        return $value === null ? null : CarbonImmutable::createFromFormat('!Y-m-d\TH:i', $value, $timezone)->utc();
    }
}

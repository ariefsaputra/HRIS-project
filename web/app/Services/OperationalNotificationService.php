<?php

namespace App\Services;

use App\Jobs\SendOperationalNotificationEmail;
use App\Jobs\SendPushNotification;
use App\Models\CompanyProfile;
use App\Models\EmployeeUserLink;
use App\Models\LeaveRequest;
use App\Models\OperationalNotification;
use App\Models\OvertimeRequest;
use App\Models\PushDevice;
use App\Models\Tenant;
use App\Models\User;
use App\Notifications\OperationalNotificationMail;
use App\Services\Attendance\ScheduleTimeResolver;
use App\Services\Authentication\EmailOutboxQueue;
use App\Services\Authentication\EmployeeUserLinkService;
use App\Services\Push\FirebaseMessaging;
use App\Services\Push\PushMessage;
use App\Tenancy\TenantContext;
use Illuminate\Contracts\Pagination\LengthAwarePaginator;
use Illuminate\Database\Query\JoinClause;
use Illuminate\Support\Collection;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Gate;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Str;
use LogicException;
use RuntimeException;
use Throwable;

class OperationalNotificationService
{
    public function __construct(
        private readonly TenantContext $tenantContext,
        private readonly EmployeeUserLinkService $links,
        private readonly ScheduleTimeResolver $timeResolver,
        private readonly EmailOutboxQueue $queue,
        private readonly FirebaseMessaging $firebase,
    ) {}

    /** @param array<string, mixed> $details */
    public function forOwner(Tenant $tenant, string $employeeId, int $userId, string $event, string $subjectId, array $details): void
    {
        $user = User::query()->find($userId);
        $reason = $this->eligibilityFailure($tenant, $employeeId, $user, 'owner');
        $this->record($tenant, $employeeId, $user, 'owner', $event, $subjectId, $details, $reason);
    }

    /** @param array<string, mixed> $details */
    public function forEmployee(Tenant $tenant, string $employeeId, string $event, string $subjectId, array $details): void
    {
        $link = $this->links->activeForEmployee($tenant, $employeeId);
        $user = $link === null ? null : User::query()->find($link->user_id);
        $reason = $this->eligibilityFailure($tenant, $employeeId, $user, 'employee');
        $this->record($tenant, $employeeId, $user, 'employee', $event, $subjectId, $details, $reason);
    }

    /**
     * Notify many employees at once. Employees without a usable account are left out,
     * so the caller must keep its own list of intended recipients.
     *
     * @param  list<string>  $employeeIds
     * @param  array<string, mixed>  $details
     */
    public function forEmployees(Tenant $tenant, array $employeeIds, string $event, string $subjectId, array $details): void
    {
        if (DB::connection()->transactionLevel() < 1) {
            throw new LogicException('Notifications must be recorded within the business transaction.');
        }
        $now = now('UTC');
        $rows = $this->reachableEmployees($tenant, $employeeIds)->map(fn (int $userId, string $employeeId): array => [
            'id' => (string) Str::uuid7(), 'tenant_id' => $tenant->id, 'employee_id' => $employeeId,
            'recipient_user_id' => $userId, 'recipient_role' => 'employee', 'event_type' => $event,
            'subject_id' => $subjectId, 'details' => json_encode($details, JSON_THROW_ON_ERROR),
            'email_status' => 'queued', 'created_at' => $now, 'updated_at' => $now,
        ])->values();
        if ($rows->isEmpty()) {
            return;
        }
        OperationalNotification::query()->insert($rows->all());
        $this->queuePush($event, $rows->pluck('id', 'recipient_user_id')->all());
        $this->queue->connection()->bulk(
            $rows->map(fn (array $row): SendOperationalNotificationEmail => new SendOperationalNotificationEmail($row['id']))->all(),
        );
    }

    /**
     * The set-based form of eligibilityFailure() for employees.
     *
     * @param  list<string>|null  $employeeIds
     * @return Collection<string, int> user ids keyed by employee id
     */
    public function reachableEmployees(Tenant $tenant, ?array $employeeIds = null): Collection
    {
        $timezone = CompanyProfile::query()->where('tenant_id', $tenant->id)->value('timezone');
        if (! is_string($timezone) || ! $this->timeResolver->isValidIanaTimezone($timezone)) {
            return collect();
        }

        return EmployeeUserLink::query()
            ->join('tenant_memberships', fn (JoinClause $join) => $join
                ->on('tenant_memberships.tenant_id', '=', 'employee_user_links.tenant_id')
                ->on('tenant_memberships.user_id', '=', 'employee_user_links.user_id')
                ->where('tenant_memberships.status', 'active')->where('tenant_memberships.role', 'employee'))
            ->join('users', 'users.id', '=', 'employee_user_links.user_id')
            ->where('employee_user_links.tenant_id', $tenant->id)
            ->whereNull('employee_user_links.revoked_at')->whereNull('employee_user_links.effective_to')
            ->whereDate('employee_user_links.effective_from', '<=', now($timezone)->toDateString())
            ->where('users.account_status', User::ACCOUNT_STATUS_ACTIVE)->whereNotNull('users.email_verified_at')
            ->when($employeeIds !== null, fn ($query) => $query->whereIn('employee_user_links.employee_id', $employeeIds))
            ->pluck('employee_user_links.user_id', 'employee_user_links.employee_id')
            ->map(fn (int|string $userId): int => (int) $userId);
    }

    public function inbox(User $user, int $perPage): LengthAwarePaginator
    {
        Gate::forUser($user)->authorize('viewAny', OperationalNotification::class);
        $tenant = $this->tenantContext->current();
        $membership = DB::table('tenant_memberships')->where('tenant_id', $tenant->id)
            ->where('user_id', $user->id)->where('status', 'active')->first();
        abort_if($membership === null, 403);
        $query = OperationalNotification::query()->where('tenant_id', $tenant->id)
            ->where('recipient_user_id', $user->id)->where('recipient_role', $membership->role);
        if ($membership->role === 'employee') {
            $link = $this->links->currentForUser($tenant, $user);
            abort_if($link === null, 403);
            abort_if($this->eligibilityFailure($tenant, $link->employee_id, $user, 'employee') !== null, 403);
            $query->where('employee_id', $link->employee_id);
        }

        return $query->orderByDesc('created_at')->orderByDesc('id')->paginate($perPage)->withQueryString();
    }

    public function markRead(User $user, string $id): OperationalNotification
    {
        $tenant = $this->tenantContext->current();
        $notification = OperationalNotification::query()->where('tenant_id', $tenant->id)
            ->where('recipient_user_id', $user->id)->findOrFail($id);
        Gate::forUser($user)->authorize('view', $notification);
        if ($notification->read_at === null) {
            OperationalNotification::query()->whereKey($notification->id)->whereNull('read_at')->update(['read_at' => now('UTC')]);
        }

        return $notification->refresh();
    }

    public function deliveryIssues(User $user, int $perPage): LengthAwarePaginator
    {
        Gate::forUser($user)->authorize('viewDeliveryIssues', OperationalNotification::class);

        return OperationalNotification::query()->where('tenant_id', $this->tenantContext->current()->id)
            ->whereIn('email_status', ['skipped', 'failed'])->orderByDesc('created_at')->orderByDesc('id')
            ->paginate($perPage)->withQueryString();
    }

    public function deliverEmail(string $id): void
    {
        DB::transaction(function () use ($id): void {
            $notification = OperationalNotification::query()->lockForUpdate()->findOrFail($id);
            if ($notification->email_status !== 'queued') {
                return;
            }
            $tenant = Tenant::query()->findOrFail($notification->tenant_id);
            $user = User::query()->find($notification->recipient_user_id);
            $reason = $this->eligibilityFailure($tenant, $notification->employee_id, $user, $notification->recipient_role);
            if ($reason === null && ! $this->approvalStillNeeded($notification)) {
                $reason = 'approval_no_longer_current';
            }
            if ($reason !== null) {
                $notification->update(['email_status' => 'skipped', 'email_error_code' => $reason]);
                Log::warning('Operational notification email skipped.', ['notification_id' => $id, 'error_code' => $reason]);

                return;
            }
            try {
                $user->notify(new OperationalNotificationMail);
            } catch (Throwable) {
                Log::warning('Operational notification email attempt failed.', [
                    'notification_id' => $id,
                    'error_code' => 'email_delivery_failed',
                ]);
                throw new RuntimeException('Operational notification email delivery failed.');
            }
            $notification->update(['email_status' => 'sent', 'email_sent_at' => now('UTC'), 'email_error_code' => null]);
        });
    }

    /** Eligibility is checked again here because access may have ended while the job was waiting. */
    public function deliverPush(string $id, string $deviceId): void
    {
        $notification = OperationalNotification::query()->findOrFail($id);
        $device = PushDevice::query()->whereKey($deviceId)->where('user_id', $notification->recipient_user_id)->first();
        if ($device === null || $notification->read_at !== null) {
            return;
        }
        $tenant = Tenant::query()->findOrFail($notification->tenant_id);
        $user = User::query()->find($notification->recipient_user_id);
        if ($this->eligibilityFailure($tenant, $notification->employee_id, $user, $notification->recipient_role) !== null
            || ! $this->approvalStillNeeded($notification)) {
            return;
        }
        $message = PushMessage::for($notification, $device->fid);
        if ($message !== null && ! $this->firebase->send($message)) {
            $device->delete();
        }
    }

    /** An approver should not be called on for a step that was decided, cancelled, or reassigned meanwhile. */
    private function approvalStillNeeded(OperationalNotification $notification): bool
    {
        $model = match ($notification->event_type) {
            'leave_approval_needed' => LeaveRequest::class,
            'overtime_approval_needed' => OvertimeRequest::class,
            default => null,
        };
        if ($model === null) {
            return true;
        }
        if (! isset($notification->details['step_order']) || ! is_numeric($notification->details['step_order'])) {
            throw new LogicException('Approval notification step order is invalid.');
        }
        $request = $model::query()->where('tenant_id', $notification->tenant_id)->whereKey($notification->subject_id)->first();
        $step = $request?->approvalSteps()->where('status', 'pending')->first();

        return $request?->status === 'pending' && $step !== null
            && (int) $step->approver_user_id === $notification->recipient_user_id
            && (int) $step->step_order === (int) $notification->details['step_order'];
    }

    public function eligibilityFailure(Tenant $tenant, string $employeeId, ?User $user, string $role): ?string
    {
        if ($user === null || ! $user->isActive() || ! $user->hasVerifiedEmail()) {
            return 'recipient_unavailable';
        }
        $member = DB::table('tenant_memberships')->where('tenant_id', $tenant->id)->where('user_id', $user->id)
            ->where('status', 'active')->where('role', $role)->exists();
        if (! $member) {
            return 'membership_unavailable';
        }
        if ($role === 'employee') {
            $link = $this->links->currentForUser($tenant, $user);
            if ($link === null || $link->employee_id !== $employeeId) {
                return 'employee_link_unavailable';
            }
            $profile = CompanyProfile::query()->where('tenant_id', $tenant->id)->first();
            if ($profile === null || ! is_string($profile->timezone) || ! $this->timeResolver->isValidIanaTimezone($profile->timezone)) {
                return 'company_timezone_unavailable';
            }
            if ($link->effective_from->toDateString() > now($profile->timezone)->toDateString()) {
                return 'employee_link_not_yet_effective';
            }
        }

        return null;
    }

    /**
     * Queued before the emails so a slow mail server does not hold up the phones.
     *
     * @param  array<int, string>  $notificationIds  keyed by recipient user id
     */
    private function queuePush(string $event, array $notificationIds): void
    {
        if (! in_array($event, PushMessage::EVENTS, true) || ! $this->firebase->isConfigured()) {
            return;
        }
        $jobs = PushDevice::query()->whereIn('user_id', array_keys($notificationIds))->get(['id', 'user_id'])
            ->map(fn (PushDevice $device): SendPushNotification => new SendPushNotification(
                $notificationIds[$device->user_id], $device->id,
            ))->all();
        if ($jobs !== []) {
            $this->queue->connection()->bulk($jobs);
        }
    }

    /** @param array<string, mixed> $details */
    private function record(Tenant $tenant, string $employeeId, ?User $user, string $role, string $event, string $subjectId, array $details, ?string $reason): void
    {
        if (DB::connection()->transactionLevel() < 1) {
            throw new LogicException('Notifications must be recorded within the business transaction.');
        }
        $notification = OperationalNotification::query()->create([
            'tenant_id' => $tenant->id, 'employee_id' => $employeeId,
            'recipient_user_id' => $reason === null ? $user->id : null,
            'recipient_role' => $role, 'event_type' => $event, 'subject_id' => $subjectId,
            'details' => $details, 'email_status' => $reason === null ? 'queued' : 'skipped', 'email_error_code' => $reason,
        ]);
        if ($reason !== null) {
            Log::warning('Operational notification recipient unavailable.', ['notification_id' => $notification->id, 'error_code' => $reason]);

            return;
        }
        $this->queuePush($event, [$user->id => $notification->id]);
        $jobId = $this->queue->connection()->push(new SendOperationalNotificationEmail($notification->id));
        if (! is_numeric($jobId) || (int) $jobId < 1) {
            throw new LogicException('Notification email queue did not return a valid job ID.');
        }
    }
}

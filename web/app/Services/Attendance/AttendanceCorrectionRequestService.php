<?php

namespace App\Services\Attendance;

use App\Models\AttendanceCorrectionRequest;
use App\Models\AttendanceRecord;
use App\Models\Employee;
use App\Models\EmployeeUserLink;
use App\Models\Tenant;
use App\Models\User;
use App\Services\Authentication\EmployeeUserLinkService;
use App\Services\OperationalNotificationService;
use DateTimeImmutable;
use DateTimeZone;
use Illuminate\Contracts\Pagination\LengthAwarePaginator;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Support\Facades\DB;

class AttendanceCorrectionRequestService
{
    public function __construct(
        private readonly AttendanceCorrectionService $corrections,
        private readonly EmployeeUserLinkService $links,
        private readonly OperationalNotificationService $notifications,
    ) {}

    public function submit(
        Tenant $tenant,
        User $user,
        string $recordId,
        DateTimeImmutable $clockedOutAt,
        string $reason,
        DateTimeImmutable $now,
    ): AttendanceCorrectionRequest {
        return DB::transaction(function () use ($tenant, $user, $recordId, $clockedOutAt, $reason, $now): AttendanceCorrectionRequest {
            $link = $this->link($tenant, $user);
            // Clock commands lock the employee before the record; keep that order.
            $this->lockEmployee($tenant, $link->employee_id);
            $record = AttendanceRecord::query()
                ->where('tenant_id', $tenant->getKey())
                ->where('employee_id', $link->employee_id)
                ->whereDate('work_date', '>=', $link->effective_from->toDateString())
                ->lockForUpdate()
                ->findOrFail($recordId);

            if ($record->corrected_at !== null) {
                throw new AttendanceCommandException(
                    'ATTENDANCE_NOT_CORRECTABLE', 409, 'This attendance occurrence was already corrected.',
                );
            }
            $clockedOutAt = $clockedOutAt->setTimezone(new DateTimeZone('UTC'));
            $this->corrections->assertCorrectable($record, $clockedOutAt, $now);

            if (AttendanceCorrectionRequest::query()
                ->where('attendance_record_id', $record->getKey())
                ->where('status', AttendanceCorrectionRequest::STATUS_PENDING)
                ->exists()) {
                throw new AttendanceCommandException(
                    'CORRECTION_REQUEST_PENDING', 409, 'This attendance occurrence already has a pending correction request.',
                );
            }

            $request = AttendanceCorrectionRequest::query()->create([
                'tenant_id' => $tenant->getKey(),
                'employee_id' => $link->employee_id,
                'attendance_record_id' => $record->getKey(),
                'requested_by_user_id' => $user->getKey(),
                'proposed_clocked_out_at' => $clockedOutAt->format('Y-m-d H:i:s.u'),
                'reason' => $reason,
                'status' => AttendanceCorrectionRequest::STATUS_PENDING,
            ]);

            $owners = $tenant->users()->wherePivot('role', 'owner')->wherePivot('status', 'active')->pluck('users.id');
            foreach ($owners as $ownerId) {
                $this->notifications->forOwner(
                    $tenant, $link->employee_id, (int) $ownerId, 'attendance_correction_requested', $request->id,
                    ['work_date' => $record->work_date->toDateString()],
                );
            }

            return $request->load(['record', 'employee']);
        }, 3);
    }

    /**
     * @return LengthAwarePaginator<int, AttendanceCorrectionRequest>
     */
    public function mine(Tenant $tenant, User $user, int $perPage): LengthAwarePaginator
    {
        return $this->list($tenant, ['employee_id' => $this->link($tenant, $user)->employee_id], $perPage);
    }

    /**
     * @param  array{status?: string|null, employee_id?: string, search?: string|null}  $filters
     * @return LengthAwarePaginator<int, AttendanceCorrectionRequest>
     */
    public function list(Tenant $tenant, array $filters, int $perPage): LengthAwarePaginator
    {
        return AttendanceCorrectionRequest::query()
            ->where('tenant_id', $tenant->getKey())
            ->when($filters['status'] ?? null, fn ($query, $status) => $query->where('status', $status))
            ->when($filters['employee_id'] ?? null, fn ($query, $employee) => $query->where('employee_id', $employee))
            ->when($filters['search'] ?? null, fn (Builder $query, string $search): Builder => $query->whereHas(
                'employee',
                fn (Builder $employee): Builder => $employee->withTrashed()->matchingIdentity($search),
            ))
            ->with(['record', 'employee'])
            ->orderByDesc('created_at')
            ->orderByDesc('id')
            ->paginate($perPage)
            ->withQueryString();
    }

    /**
     * @return array<string, int>
     */
    public function statusCounts(Tenant $tenant): array
    {
        return AttendanceCorrectionRequest::query()->where('tenant_id', $tenant->getKey())->toBase()
            ->selectRaw('status, count(*) as total')->groupBy('status')->pluck('total', 'status')
            ->map(static fn (int|string $total): int => (int) $total)->all();
    }

    public function cancel(Tenant $tenant, User $user, string $requestId): AttendanceCorrectionRequest
    {
        return DB::transaction(function () use ($tenant, $user, $requestId): AttendanceCorrectionRequest {
            $request = AttendanceCorrectionRequest::query()
                ->where('tenant_id', $tenant->getKey())
                ->where('employee_id', $this->link($tenant, $user)->employee_id)
                ->lockForUpdate()
                ->findOrFail($requestId);
            $this->assertPending($request);
            $request->update(['status' => AttendanceCorrectionRequest::STATUS_CANCELLED]);

            return $request->load(['record', 'employee']);
        });
    }

    public function decide(
        Tenant $tenant,
        User $actor,
        string $requestId,
        bool $approve,
        ?string $reason,
        DateTimeImmutable $now,
    ): AttendanceCorrectionRequest {
        return DB::transaction(function () use ($tenant, $actor, $requestId, $approve, $reason, $now): AttendanceCorrectionRequest {
            $query = AttendanceCorrectionRequest::query()->where('tenant_id', $tenant->getKey());
            $this->lockEmployee($tenant, (clone $query)->findOrFail($requestId)->employee_id);
            $request = $query->lockForUpdate()->findOrFail($requestId);
            $this->assertPending($request);

            // Close the request first: a direct correction supersedes pending ones.
            $request->update([
                'status' => $approve ? AttendanceCorrectionRequest::STATUS_APPROVED : AttendanceCorrectionRequest::STATUS_REJECTED,
                'decided_by_user_id' => $actor->getKey(),
                'decision_reason' => $reason,
                'decided_at' => $now,
            ]);
            if ($approve) {
                $this->corrections->correctClockOut(
                    $tenant,
                    $actor,
                    $request->attendance_record_id,
                    $request->proposed_clocked_out_at->toDateTimeImmutable(),
                    $request->reason,
                    $now,
                );
            }

            $request->load(['record', 'employee']);
            $this->notifications->forEmployee(
                $tenant, $request->employee_id, 'attendance_correction_decided', $request->id,
                ['work_date' => $request->record->work_date->toDateString(), 'status' => $request->status],
            );

            return $request;
        }, 3);
    }

    private function link(Tenant $tenant, User $user): EmployeeUserLink
    {
        return $this->links->currentForUser($tenant, $user)
            ?? throw new AttendanceCommandException('EMPLOYEE_NOT_LINKED', 404, 'The employee account link was not found.');
    }

    private function lockEmployee(Tenant $tenant, string $employeeId): void
    {
        Employee::withTrashed()->where('tenant_id', $tenant->getKey())->lockForUpdate()->findOrFail($employeeId);
    }

    private function assertPending(AttendanceCorrectionRequest $request): void
    {
        if ($request->status !== AttendanceCorrectionRequest::STATUS_PENDING) {
            throw new AttendanceCommandException(
                'CORRECTION_REQUEST_CLOSED', 409, 'This correction request is no longer pending.',
            );
        }
    }
}

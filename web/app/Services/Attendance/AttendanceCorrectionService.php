<?php

namespace App\Services\Attendance;

use App\Models\AttendanceCorrectionRequest;
use App\Models\AttendanceEvent;
use App\Models\AttendanceRecord;
use App\Models\Employee;
use App\Models\Tenant;
use App\Models\User;
use DateTimeImmutable;
use DateTimeInterface;
use DateTimeZone;
use Illuminate\Contracts\Pagination\LengthAwarePaginator;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Support\Facades\DB;

class AttendanceCorrectionService
{
    public const EVENT_TYPE = 'clock_out_corrected';

    public function __construct(private readonly AttendanceClosureService $closures) {}

    /**
     * Supply the clock-out of a record that was closed without one. Punch events
     * stay untouched; every correction appends an event with the prior result.
     */
    public function correctClockOut(
        Tenant $tenant,
        User $actor,
        string $recordId,
        DateTimeImmutable $clockedOutAt,
        string $reason,
        DateTimeImmutable $now,
    ): AttendanceRecord {
        return DB::transaction(function () use ($tenant, $actor, $recordId, $clockedOutAt, $reason, $now): AttendanceRecord {
            $employeeId = $this->query($tenant)->whereKey($recordId)->firstOrFail()->employee_id;
            // Clock commands lock the employee before the record; keep that order.
            Employee::withTrashed()
                ->where('tenant_id', $tenant->getKey())
                ->whereKey($employeeId)
                ->lockForUpdate()
                ->firstOrFail();
            $record = $this->query($tenant)->whereKey($recordId)->lockForUpdate()->firstOrFail();

            $this->closures->closeIfOverdue($record, $now, AttendanceClosureService::TRIGGER_CORRECTION);
            $clockedOutAt = $clockedOutAt->setTimezone(new DateTimeZone('UTC'));
            $departure = $this->assertCorrectable($record, $clockedOutAt, $now);

            $before = $this->result($record);
            $record->forceFill([
                'status' => 'completed',
                'clocked_out_at' => $this->databaseTime($clockedOutAt),
                'departure_status' => $departure['status'],
                'core_hours_covered' => $departure['core_hours_covered'],
                'early_departure_minutes' => $departure['early_departure_minutes'],
                'worked_minutes' => $departure['worked_minutes'],
                'unpaid_break_minutes' => $departure['unpaid_break_minutes'],
                'corrected_at' => $this->databaseTime($now),
            ])->save();
            AttendanceEvent::query()->create([
                'tenant_id' => $tenant->getKey(),
                'attendance_record_id' => $record->getKey(),
                'event_type' => self::EVENT_TYPE,
                'punch_slot' => null,
                'actor_user_id' => $actor->getKey(),
                'occurred_at' => $this->databaseTime($now),
                'metadata' => [
                    'reason' => $reason,
                    'before' => $before,
                    'after' => $this->result($record),
                ],
            ]);

            AttendanceCorrectionRequest::query()
                ->where('attendance_record_id', $record->getKey())
                ->where('status', AttendanceCorrectionRequest::STATUS_PENDING)
                ->update(['status' => AttendanceCorrectionRequest::STATUS_SUPERSEDED, 'updated_at' => $now]);

            return $record->load([
                'employee' => fn ($query) => $query->withTrashed(),
                'workLocation',
                'shift',
            ]);
        }, 3);
    }

    /**
     * @return array<string, mixed> The departure outcome at the given clock-out.
     */
    public function assertCorrectable(AttendanceRecord $record, DateTimeImmutable $clockedOutAt, DateTimeImmutable $now): array
    {
        if ($record->status === 'clocked_in' && ! $this->closures->isOverdue($record, $now)) {
            throw new AttendanceCommandException(
                'ATTENDANCE_STILL_OPEN',
                409,
                'The employee can still clock out of this attendance occurrence.',
            );
        }
        if (! in_array($record->status, ['clocked_in', 'missing_clock_out'], true) && $record->corrected_at === null) {
            throw new AttendanceCommandException(
                'ATTENDANCE_NOT_CORRECTABLE',
                409,
                'Only an attendance occurrence closed without a clock-out can be corrected.',
            );
        }

        $departure = $this->closures->departure($record, $clockedOutAt);
        if ($clockedOutAt <= $record->clocked_in_at
            || $clockedOutAt > $departure['closure_at']
            || $clockedOutAt > $now) {
            throw new AttendanceCommandException(
                'INVALID_CORRECTION_TIME',
                422,
                'The clock-out must be after the clock-in and no later than the end of the clock-out window.',
            );
        }

        return $departure;
    }

    /**
     * The closure and every correction of one record, oldest first.
     *
     * @return LengthAwarePaginator<int, AttendanceEvent>
     */
    public function history(Tenant $tenant, string $recordId, int $perPage): LengthAwarePaginator
    {
        $record = $this->query($tenant)->whereKey($recordId)->firstOrFail();

        return AttendanceEvent::query()
            ->where('tenant_id', $tenant->getKey())
            ->where('attendance_record_id', $record->getKey())
            ->whereIn('event_type', ['marked_missing_clock_out', self::EVENT_TYPE])
            ->orderBy('occurred_at')
            ->orderBy('id')
            ->paginate($perPage);
    }

    /** @return Builder<AttendanceRecord> */
    private function query(Tenant $tenant): Builder
    {
        return AttendanceRecord::query()->where('tenant_id', $tenant->getKey());
    }

    /** @return array<string, bool|int|string|null> */
    private function result(AttendanceRecord $record): array
    {
        return [
            'status' => $record->status,
            'clocked_out_at' => $this->isoTime($record->clocked_out_at),
            'departure_status' => $record->departure_status,
            'core_hours_covered' => $record->core_hours_covered,
            'early_departure_minutes' => $record->early_departure_minutes,
            'worked_minutes' => $record->worked_minutes,
            'unpaid_break_minutes' => $record->unpaid_break_minutes,
        ];
    }

    private function isoTime(?DateTimeInterface $dateTime): ?string
    {
        return $dateTime?->format('Y-m-d\TH:i:s.u\Z');
    }

    private function databaseTime(DateTimeImmutable $dateTime): string
    {
        return $dateTime->setTimezone(new DateTimeZone('UTC'))->format('Y-m-d H:i:s.u');
    }
}

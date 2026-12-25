<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Concerns\HasUuids;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

#[Fillable([
    'tenant_id', 'employee_id', 'attendance_record_id', 'requested_by_user_id', 'proposed_clocked_out_at',
    'reason', 'status', 'decided_by_user_id', 'decision_reason', 'decided_at',
])]
class AttendanceCorrectionRequest extends Model
{
    use HasUuids;

    public const STATUS_PENDING = 'pending';

    public const STATUS_APPROVED = 'approved';

    public const STATUS_REJECTED = 'rejected';

    public const STATUS_CANCELLED = 'cancelled';

    /** The owner corrected the record directly while the request was open. */
    public const STATUS_SUPERSEDED = 'superseded';

    public const STATUSES = [
        self::STATUS_PENDING, self::STATUS_APPROVED, self::STATUS_REJECTED,
        self::STATUS_CANCELLED, self::STATUS_SUPERSEDED,
    ];

    /** @return BelongsTo<AttendanceRecord, $this> */
    public function record(): BelongsTo
    {
        return $this->belongsTo(AttendanceRecord::class, 'attendance_record_id');
    }

    /** @return BelongsTo<Employee, $this> */
    public function employee(): BelongsTo
    {
        return $this->belongsTo(Employee::class)->withTrashed();
    }

    /** @return array<string, string> */
    protected function casts(): array
    {
        return ['proposed_clocked_out_at' => 'immutable_datetime', 'decided_at' => 'immutable_datetime'];
    }
}

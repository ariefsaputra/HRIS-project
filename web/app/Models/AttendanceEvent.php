<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Concerns\HasUuids;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasOne;
use LogicException;

#[Fillable([
    'tenant_id',
    'attendance_record_id',
    'event_type',
    'punch_slot',
    'actor_user_id',
    'occurred_at',
    'captured_at',
    'latitude',
    'longitude',
    'accuracy_meters',
    'distance_meters',
    'geofence_result',
    'work_location_id',
    'location_latitude',
    'location_longitude',
    'geofence_radius_meters',
    'metadata',
])]
class AttendanceEvent extends Model
{
    use HasUuids;

    public $timestamps = false;

    protected static function booted(): void
    {
        static::updating(static function (): never {
            throw new LogicException('Attendance events are immutable.');
        });
        static::deleting(static function (): never {
            throw new LogicException('Attendance events are immutable.');
        });
    }

    /**
     * @return BelongsTo<AttendanceRecord, $this>
     */
    public function attendanceRecord(): BelongsTo
    {
        return $this->belongsTo(AttendanceRecord::class);
    }

    /**
     * The location this punch was checked against; null before it was recorded.
     *
     * @return BelongsTo<WorkLocation, $this>
     */
    public function workLocation(): BelongsTo
    {
        return $this->belongsTo(WorkLocation::class);
    }

    /**
     * @return HasOne<AttendancePhoto, $this>
     */
    public function photo(): HasOne
    {
        return $this->hasOne(AttendancePhoto::class);
    }

    /**
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'occurred_at' => 'immutable_datetime',
            'captured_at' => 'immutable_datetime',
            'latitude' => 'decimal:7',
            'longitude' => 'decimal:7',
            'accuracy_meters' => 'decimal:2',
            'distance_meters' => 'decimal:2',
            'location_latitude' => 'decimal:7',
            'location_longitude' => 'decimal:7',
            'geofence_radius_meters' => 'integer',
            'metadata' => 'array',
        ];
    }
}

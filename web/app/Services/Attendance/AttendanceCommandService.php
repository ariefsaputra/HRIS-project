<?php

namespace App\Services\Attendance;

use App\Http\Resources\Api\V1\AttendanceRecordResource;
use App\Models\AttendanceDefaultConfiguration;
use App\Models\AttendanceEvent;
use App\Models\AttendanceIdempotencyKey;
use App\Models\AttendancePhoto;
use App\Models\AttendancePolicy;
use App\Models\AttendanceRecord;
use App\Models\AttendanceShift;
use App\Models\Employee;
use App\Models\EmployeeAssignment;
use App\Models\EmployeeUserLink;
use App\Models\Tenant;
use App\Models\User;
use App\Models\WorkLocation;
use App\Services\Authentication\EmployeeUserLinkService;
use DateTimeImmutable;
use DateTimeZone;
use Illuminate\Contracts\Pagination\LengthAwarePaginator;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\DB;
use RuntimeException;
use Throwable;

class AttendanceCommandService
{
    public function __construct(
        private readonly EmployeeUserLinkService $employeeUserLinks,
        private readonly ScheduleResolutionService $scheduleResolution,
        private readonly ScheduleTimeResolver $timeResolver,
        private readonly AttendancePolicyService $policies,
        private readonly AttendanceGeofenceValidator $geofence,
        private readonly PrivateAttendancePhotoStorage $photos,
        private readonly AttendancePhotoRecoveryService $photoRecovery,
        private readonly AttendanceCalculationService $calculations,
        private readonly AttendanceClosureService $closures,
        private readonly AdditionalLocationAssignmentService $additionalLocations,
    ) {}

    /**
     * @param  array<string, mixed>  $input
     * @return array{status: int, body: array<string, mixed>}
     */
    public function clockIn(
        User $authenticatedUser,
        Tenant $tenant,
        array $input,
        UploadedFile $selfie,
        string $idempotencyKey,
    ): array {
        $this->photoRecovery->assertNoTransaction();
        $preparedPhoto = $this->photos->prepare($selfie, 5242880);
        $capturedAt = $this->parseCapturedAt((string) $input['captured_at']);
        $now = Carbon::now('UTC')->toDateTimeImmutable();
        $fingerprint = $this->fingerprint('clock_in', $input, $capturedAt, $preparedPhoto);
        $this->validateIdempotencyKey($idempotencyKey);

        return $this->withPhotoIntent($tenant, $preparedPhoto, function (string $path, string $intentId) use (
            $authenticatedUser, $tenant, $input, $idempotencyKey, $fingerprint, $preparedPhoto, $capturedAt, $now,
        ): array {
            return DB::transaction(function () use (
                $authenticatedUser,
                $tenant,
                $input,
                $idempotencyKey,
                $fingerprint,
                $preparedPhoto,
                $capturedAt,
                $now,
                $path,
                $intentId,
            ): array {
                $this->photoRecovery->lockIntent((string) $tenant->getKey(), $intentId);

                [$user, $employee, $membership, $link] = $this->lockPrincipal(
                    $authenticatedUser,
                    $tenant,
                    false,
                );

                $retry = $this->findIdempotentResult(
                    $tenant,
                    $employee,
                    $idempotencyKey,
                    'clock_in',
                    $fingerprint,
                );
                if ($retry !== null) {
                    return $retry;
                }

                $policy = $this->policies->forTenant($tenant);
                [$resolution, $multiLocation] = $this->resolveClockIn($user, $tenant, $employee, $policy, $input, $now);
                if ($resolution === null || ! $resolution['eligible']) {
                    throw new AttendanceCommandException(
                        'NOT_SCHEDULED',
                        422,
                        'No eligible work schedule was found for this time.',
                    );
                }

                $workDate = (string) $resolution['work_date'];
                $this->assertLinkEffective($link, $workDate);
                if (Carbon::parse($employee->join_date)->toDateString() > $workDate) {
                    throw new AttendanceCommandException(
                        'EMPLOYEE_NOT_ACTIVE',
                        403,
                        'The employee is not eligible for attendance on this work date.',
                    );
                }

                $this->assertPhotoWithinPolicy($preparedPhoto, $policy);
                $this->assertCaptureFreshness($capturedAt, $now, $policy);
                $location = $resolution['work_location'];
                if (! $location instanceof WorkLocation) {
                    throw new AttendanceCommandException(
                        'LOCATION_NOT_CONFIGURED',
                        422,
                        'The scheduled work location is not configured for attendance.',
                    );
                }

                $gps = $this->geofence->validate(
                    $location,
                    $policy,
                    (float) $input['latitude'],
                    (float) $input['longitude'],
                    (float) $input['accuracy_meters'],
                    $input['outside_geofence_reason'] ?? null,
                );

                $record = AttendanceRecord::query()
                    ->where('tenant_id', $tenant->getKey())
                    ->where('employee_id', $employee->getKey())
                    ->where('work_date', $workDate)
                    ->lockForUpdate()
                    ->first();

                if ($record !== null) {
                    throw new AttendanceCommandException(
                        'OCCURRENCE_ALREADY_EXISTS',
                        409,
                        'An attendance occurrence already exists for this work date.',
                    );
                }
                $openRecord = AttendanceRecord::query()
                    ->where('tenant_id', $tenant->getKey())
                    ->where('employee_id', $employee->getKey())
                    ->where('status', 'clocked_in')
                    ->first();
                if ($openRecord !== null) {
                    // Re-read under a primary-key lock: the first read may predate a concurrent closure.
                    $openRecord = AttendanceRecord::query()
                        ->where('tenant_id', $tenant->getKey())
                        ->whereKey($openRecord->getKey())
                        ->lockForUpdate()
                        ->firstOrFail();
                }
                if ($openRecord?->status === 'clocked_in' && ! $this->closures->closeIfOverdue(
                    $openRecord,
                    $now,
                    AttendanceClosureService::TRIGGER_CLOCK_IN,
                )) {
                    throw new AttendanceCommandException(
                        'OPEN_OCCURRENCE_EXISTS',
                        409,
                        'An open attendance occurrence must be completed before another clock-in.',
                    );
                }
                $conflict = $multiLocation ? $this->shiftConflict($employee, $resolution) : null;
                if ($conflict !== null) {
                    throw new AttendanceCommandException(
                        strtoupper($conflict),
                        409,
                        $conflict === 'shift_overlap'
                            ? 'The shift overlaps another attendance occurrence.'
                            : 'An earlier flexible attendance has no verified end time.',
                    );
                }
                $windowReason = $this->assertClockInTime(
                    $resolution,
                    $policy,
                    $now,
                    $input['outside_window_reason'] ?? null,
                );

                $shift = $resolution['shift'];
                if (! $shift instanceof AttendanceShift) {
                    throw new AttendanceCommandException(
                        'NOT_SCHEDULED',
                        422,
                        'The scheduled shift is not available.',
                    );
                }

                $breaks = $shift->breaks
                    ->map(fn ($break): array => [
                        'start_offset_minutes' => (int) $break->start_offset_minutes,
                        'end_offset_minutes' => (int) $break->end_offset_minutes,
                        'is_paid' => (bool) $break->is_paid,
                    ])
                    ->all();
                $policySnapshot = $this->policySnapshot($policy);
                $record = AttendanceRecord::query()->create([
                    'tenant_id' => $tenant->getKey(),
                    'employee_id' => $employee->getKey(),
                    'work_date' => $workDate,
                    'schedule_day_of_week' => $resolution['day_of_week'],
                    'status' => 'scheduled',
                    'employee_assignment_id' => $resolution['employee_assignment']?->getKey(),
                    'employee_schedule_assignment_id' => $resolution['schedule_assignment']?->getKey(),
                    'attendance_default_configuration_id' => $resolution['default_configuration']?->getKey(),
                    'work_schedule_id' => $resolution['work_schedule']->getKey(),
                    'shift_id' => $shift->getKey(),
                    'work_location_id' => $location->getKey(),
                    'timezone' => $resolution['timezone'],
                    'location_latitude' => $location->latitude,
                    'location_longitude' => $location->longitude,
                    'geofence_radius_meters' => $location->geofence_radius_meters,
                    'shift_kind' => $shift->kind,
                    'scheduled_start_at' => $resolution['scheduled_start_at'],
                    'scheduled_end_at' => $resolution['scheduled_end_at'],
                    'rule_snapshot' => $this->calculations->snapshot(
                        $shift,
                        $breaks,
                        $policySnapshot,
                    ),
                ]);
                AttendanceEvent::query()->create([
                    'tenant_id' => $tenant->getKey(),
                    'attendance_record_id' => $record->getKey(),
                    'event_type' => 'scheduled',
                    'punch_slot' => null,
                    'actor_user_id' => null,
                    'occurred_at' => $this->databaseTime($now),
                ]);

                $arrival = $this->calculations->arrival(
                    $shift,
                    $workDate,
                    (string) $resolution['timezone'],
                    $resolution['scheduled_start_at'],
                    $now,
                );
                $record->forceFill([
                    'status' => 'clocked_in',
                    'clocked_in_at' => $this->databaseTime($now),
                    'arrival_status' => $arrival['status'],
                    'late_minutes' => $arrival['late_minutes'],
                ])->save();

                $event = AttendanceEvent::query()->create([
                    'tenant_id' => $tenant->getKey(),
                    'attendance_record_id' => $record->getKey(),
                    'event_type' => 'clocked_in',
                    'punch_slot' => 'clock_in',
                    'actor_user_id' => $user->getKey(),
                    'occurred_at' => $this->databaseTime($now),
                    'captured_at' => $this->databaseTime($capturedAt),
                    'latitude' => $input['latitude'],
                    'longitude' => $input['longitude'],
                    'accuracy_meters' => $input['accuracy_meters'],
                    'distance_meters' => $gps['distance_meters'],
                    'geofence_result' => $gps['result'],
                    ...$this->eventLocation($location),
                    'metadata' => [
                        'device_id_present' => isset($input['device_id']),
                        'is_mock_location' => filter_var($input['is_mock_location'] ?? false, FILTER_VALIDATE_BOOLEAN),
                        ...($gps['result'] === 'outside'
                            ? ['outside_geofence_reason' => trim($input['outside_geofence_reason'])]
                            : []),
                        ...($windowReason !== null ? ['outside_window_reason' => $windowReason] : []),
                    ],
                ]);

                $this->photos->store($preparedPhoto, $path);
                $this->createPhoto($tenant, $event, $path, $preparedPhoto, $now);
                $record->load(['shift', 'workLocation', 'events.photo', 'events.workLocation']);
                $body = $this->recordBody($record);
                $this->storeIdempotencyResult(
                    $tenant,
                    $employee,
                    $idempotencyKey,
                    'clock_in',
                    $fingerprint,
                    $record,
                    201,
                    $body,
                );

                return ['status' => 201, 'body' => $body];
            }, 3);
        });
    }

    /**
     * @param  array<string, mixed>  $input
     * @return array{status: int, body: array<string, mixed>}
     */
    public function clockOut(
        User $authenticatedUser,
        Tenant $tenant,
        array $input,
        UploadedFile $selfie,
        string $idempotencyKey,
    ): array {
        $this->photoRecovery->assertNoTransaction();
        $preparedPhoto = $this->photos->prepare($selfie, 5242880);
        $capturedAt = $this->parseCapturedAt((string) $input['captured_at']);
        $now = Carbon::now('UTC')->toDateTimeImmutable();
        $fingerprint = $this->fingerprint('clock_out', $input, $capturedAt, $preparedPhoto);
        $this->validateIdempotencyKey($idempotencyKey);

        return $this->withPhotoIntent($tenant, $preparedPhoto, function (string $path, string $intentId) use (
            $authenticatedUser, $tenant, $input, $idempotencyKey, $fingerprint, $preparedPhoto, $capturedAt, $now,
        ): array {
            return DB::transaction(function () use (
                $authenticatedUser,
                $tenant,
                $input,
                $idempotencyKey,
                $fingerprint,
                $preparedPhoto,
                $capturedAt,
                $now,
                $path,
                $intentId,
            ): array {
                $this->photoRecovery->lockIntent((string) $tenant->getKey(), $intentId);

                [$user, $employee, , $link] = $this->lockPrincipal(
                    $authenticatedUser,
                    $tenant,
                    true,
                );
                $retry = $this->findIdempotentResult(
                    $tenant,
                    $employee,
                    $idempotencyKey,
                    'clock_out',
                    $fingerprint,
                );
                if ($retry !== null) {
                    return $retry;
                }

                $records = AttendanceRecord::query()
                    ->where('tenant_id', $tenant->getKey())
                    ->where('employee_id', $employee->getKey())
                    ->where('status', 'clocked_in')
                    ->with(['shift', 'workLocation', 'events.photo', 'events.workLocation'])
                    ->lockForUpdate()
                    ->get();
                if ($records->count() !== 1) {
                    throw new AttendanceCommandException(
                        $records->isEmpty() ? 'NOT_CLOCKED_IN' : 'AMBIGUOUS_OPEN_OCCURRENCE',
                        409,
                        'There is no single open attendance occurrence to clock out.',
                    );
                }

                $record = $records->first();
                $this->assertLinkEffective($link, $record->work_date->toDateString());
                $policy = $this->policyFromSnapshot($record->rule_snapshot['policy']);
                $this->assertPhotoWithinPolicy($preparedPhoto, $policy);
                $this->assertCaptureFreshness($capturedAt, $now, $policy);
                $locations = $this->clockOutLocations($employee, $record, $now);
                if ($locations === []) {
                    throw new AttendanceCommandException(
                        'LOCATION_NOT_CONFIGURED',
                        422,
                        'No attendance location is available for this clock-out.',
                    );
                }
                $location = $this->geofence->match(
                    $locations,
                    $policy,
                    (float) $input['latitude'],
                    (float) $input['longitude'],
                    (float) $input['accuracy_meters'],
                );
                $gps = $this->geofence->validate(
                    $location,
                    $policy,
                    (float) $input['latitude'],
                    (float) $input['longitude'],
                    (float) $input['accuracy_meters'],
                    $input['outside_geofence_reason'] ?? null,
                );

                $departure = $this->closures->departure($record, $now);
                if ($now->getTimestamp() > $departure['closure_at']->getTimestamp()) {
                    throw new AttendanceCommandException(
                        'ATTENDANCE_WINDOW_CLOSED',
                        409,
                        'The attendance occurrence is closed for clocking.',
                    );
                }
                $earlyReason = trim((string) ($input['early_departure_reason'] ?? ''));
                if ($departure['status'] === 'early' && $earlyReason === '') {
                    throw new AttendanceCommandException(
                        'EARLY_DEPARTURE_REASON_REQUIRED',
                        422,
                        'A reason is required to clock out before the scheduled end of work.',
                    );
                }

                $record->forceFill([
                    'status' => 'completed',
                    'clocked_out_at' => $this->databaseTime($now),
                    'departure_status' => $departure['status'],
                    'core_hours_covered' => $departure['core_hours_covered'],
                    'early_departure_minutes' => $departure['early_departure_minutes'],
                    'worked_minutes' => $departure['worked_minutes'],
                    'unpaid_break_minutes' => $departure['unpaid_break_minutes'],
                ])->save();
                $event = AttendanceEvent::query()->create([
                    'tenant_id' => $tenant->getKey(),
                    'attendance_record_id' => $record->getKey(),
                    'event_type' => 'clocked_out',
                    'punch_slot' => 'clock_out',
                    'actor_user_id' => $user->getKey(),
                    'occurred_at' => $this->databaseTime($now),
                    'captured_at' => $this->databaseTime($capturedAt),
                    'latitude' => $input['latitude'],
                    'longitude' => $input['longitude'],
                    'accuracy_meters' => $input['accuracy_meters'],
                    'distance_meters' => $gps['distance_meters'],
                    'geofence_result' => $gps['result'],
                    ...$this->eventLocation($location),
                    'metadata' => [
                        'device_id_present' => isset($input['device_id']),
                        'is_mock_location' => filter_var($input['is_mock_location'] ?? false, FILTER_VALIDATE_BOOLEAN),
                        ...($gps['result'] === 'outside'
                            ? ['outside_geofence_reason' => trim($input['outside_geofence_reason'])]
                            : []),
                        ...($departure['status'] === 'early'
                            ? ['early_departure_reason' => $earlyReason]
                            : []),
                    ],
                ]);
                $this->photos->store($preparedPhoto, $path);
                $this->createPhoto($tenant, $event, $path, $preparedPhoto, $now);
                $record->load(['shift', 'workLocation', 'events.photo', 'events.workLocation']);
                $body = $this->recordBody($record);
                $this->storeIdempotencyResult(
                    $tenant,
                    $employee,
                    $idempotencyKey,
                    'clock_out',
                    $fingerprint,
                    $record,
                    200,
                    $body,
                );

                return ['status' => 200, 'body' => $body];
            }, 3);
        });
    }

    /**
     * @return array{
     *     occurrence: ?AttendanceRecord,
     *     candidate_work_date: ?string,
     *     timezone: ?string,
     *     can_clock_in: bool,
     *     can_clock_out: bool,
     *     reason: ?string,
     *     reason_detail?: ?string,
     *     clock_in_opens_at?: ?DateTimeImmutable,
     *     clock_in_closes_at?: ?DateTimeImmutable,
     *     clock_out_on_time_from?: ?DateTimeImmutable,
     *     geofence?: ?array{latitude: float, longitude: float, radius_meters: int, max_accuracy_meters: float},
     *     geofences?: list<array{name: ?string, latitude: float, longitude: float, radius_meters: int, max_accuracy_meters: float}>
     * }
     */
    public function today(User $user, Tenant $tenant, DateTimeImmutable $now): array
    {
        [$employee, $link] = $this->readEmployee($user, $tenant);
        $openRecord = AttendanceRecord::query()
            ->where('tenant_id', $tenant->getKey())
            ->where('employee_id', $employee->getKey())
            ->where('status', 'clocked_in')
            ->with(['shift', 'workLocation', 'events.photo', 'events.workLocation'])
            ->orderByDesc('work_date')
            ->first();

        if ($openRecord !== null && ! $this->closures->isOverdue($openRecord, $now)) {
            $locations = $this->clockOutLocations($employee, $openRecord, $now);
            $locationActive = $locations !== [];
            $linkIsEffective = $link->effective_from->toDateString()
                <= $openRecord->work_date->toDateString();
            $canClockOut = $locationActive && $linkIsEffective;

            return [
                'occurrence' => $openRecord,
                'candidate_work_date' => $openRecord->work_date->toDateString(),
                'timezone' => $openRecord->timezone,
                'can_clock_in' => false,
                'can_clock_out' => $canClockOut,
                'reason' => ! $locationActive
                    ? 'location_not_configured'
                    : ($canClockOut ? null : 'not_eligible'),
                'reason_detail' => $locationActive && ! $canClockOut ? 'employee_link_not_effective' : null,
                'clock_out_on_time_from' => $canClockOut
                    ? $this->closures->departure($openRecord, $now)['on_time_from']?->setTimezone(new DateTimeZone('UTC'))
                    : null,
                ...$this->geofencePreviews(
                    $canClockOut ? $locations : [],
                    $this->policyFromSnapshot($openRecord->rule_snapshot['policy']),
                ),
            ];
        }

        return $this->clockInStatus($user, $tenant, $employee, $now);
    }

    /**
     * Clock-in status across the primary and additional locations. When several
     * accept a clock-in, only what they have in common is stated, because the
     * submitted position decides which one applies.
     *
     * @return array<string, mixed>
     */
    private function clockInStatus(User $user, Tenant $tenant, Employee $employee, DateTimeImmutable $now): array
    {
        $policy = $this->policies->forTenant($tenant);
        [$primary, $resolution] = $this->clockInStatusAt($user, $tenant, $employee, $policy, $now);
        $location = $resolution['work_location'];
        if (! $location instanceof WorkLocation || ! $location->hasUsableGeofence()) {
            return $primary;
        }

        $candidates = [[$primary, $resolution]];
        foreach ($this->additionalLocations->usableLocations($employee, $now) as $id => $additional) {
            if ($id === (string) $location->getKey()) {
                continue;
            }
            $candidate = $this->clockInStatusAt($user, $tenant, $employee, $policy, $now, $additional);
            if (! $this->isFlexible($candidate[1])) {
                $candidates[] = $candidate;
            }
        }
        if (count($candidates) === 1) {
            return $primary;
        }

        $statuses = [];
        foreach ($candidates as [$status, $candidateResolution]) {
            $conflict = $status['can_clock_in'] ? $this->shiftConflict($employee, $candidateResolution) : null;
            $statuses[] = $conflict === null ? $status : [
                ...$status,
                'can_clock_in' => false,
                'reason' => 'not_eligible',
                'reason_detail' => $conflict,
                'clock_in_opens_at' => null,
                'clock_in_closes_at' => null,
                ...$this->geofencePreviews([], $policy),
            ];
        }
        $available = array_values(array_filter($statuses, fn (array $status): bool => $status['can_clock_in']));
        if (count($available) <= 1) {
            return $available[0] ?? $statuses[0];
        }

        $result = $available[0];
        foreach (['candidate_work_date', 'timezone', 'clock_in_opens_at', 'clock_in_closes_at'] as $key) {
            foreach ($available as $status) {
                if ($status[$key] != $available[0][$key]) {
                    $result[$key] = null;
                }
            }
        }
        $result['geofence'] = null;
        $result['geofences'] = array_merge(...array_column($available, 'geofences'));

        return $result;
    }

    /**
     * @return array{0: array<string, mixed>, 1: array<string, mixed>} The status and its schedule resolution.
     */
    private function clockInStatusAt(
        User $user,
        Tenant $tenant,
        Employee $employee,
        AttendancePolicy $policy,
        DateTimeImmutable $now,
        ?WorkLocation $clockInLocation = null,
    ): array {
        $resolution = $this->scheduleResolution->resolveForUser($user, $now, $clockInLocation);
        try {
            $target = $this->resolveClockInSchedule($user, $tenant, $now, $clockInLocation);
        } catch (AttendanceCommandException) {
            $target = null;
        }
        if ($target !== null && $this->canClockInAt($target, $policy, $now)) {
            $resolution = $target;
        }
        if (! $resolution['eligible']) {
            return [[
                'occurrence' => null,
                'candidate_work_date' => null,
                'timezone' => $resolution['timezone'],
                'can_clock_in' => false,
                'can_clock_out' => false,
                'reason' => in_array($resolution['reason'], [
                    'schedule_assignment_not_found',
                    'schedule_day_not_configured',
                    'non_working_day',
                    'shift_inactive',
                ], true) ? 'not_scheduled' : 'not_eligible',
                'reason_detail' => $resolution['reason'],
            ], $resolution];
        }

        $workDate = (string) $resolution['work_date'];
        $record = AttendanceRecord::query()
            ->where('tenant_id', $tenant->getKey())
            ->where('employee_id', $employee->getKey())
            ->whereDate('work_date', $workDate)
            ->with(['shift', 'workLocation', 'events.photo', 'events.workLocation'])
            ->first();
        if ($record?->status === 'completed') {
            return [[
                'occurrence' => $record,
                'candidate_work_date' => $workDate,
                'timezone' => $resolution['timezone'],
                'can_clock_in' => false,
                'can_clock_out' => false,
                'reason' => 'completed',
            ], $resolution];
        }
        if ($record !== null && in_array($record->status, ['clocked_in', 'missing_clock_out'], true)) {
            return [[
                'occurrence' => $record,
                'candidate_work_date' => $workDate,
                'timezone' => $resolution['timezone'],
                'can_clock_in' => false,
                'can_clock_out' => false,
                'reason' => 'not_eligible',
                'reason_detail' => 'missing_clock_out',
            ], $resolution];
        }

        $location = $resolution['work_location'];
        $configured = $location instanceof WorkLocation && $location->hasUsableGeofence();
        $accepted = $this->canClockInAt($resolution, $policy, $now);
        $window = $configured && $record === null ? $this->clockInWindow($resolution, $policy) : null;

        return [[
            'occurrence' => $record,
            'candidate_work_date' => $workDate,
            'timezone' => $resolution['timezone'],
            'can_clock_in' => $configured && $accepted && $record === null,
            'can_clock_out' => false,
            'reason' => ! $configured
                ? 'location_not_configured'
                : ($record === null && ! $accepted ? 'outside_window' : null),
            'clock_in_opens_at' => $window['opens_at'] ?? null,
            'clock_in_closes_at' => $window['closes_at'] ?? null,
            ...$this->geofencePreviews($configured && $accepted && $record === null ? [$location] : [], $policy),
        ], $resolution];
    }

    /**
     * Values that let the employee check their position before clocking. The
     * server still validates every submitted location. `geofence` is set only
     * when a single location applies.
     *
     * @param  list<WorkLocation>  $locations
     * @return array{geofence: ?array<string, mixed>, geofences: list<array<string, mixed>>}
     */
    private function geofencePreviews(array $locations, AttendancePolicy $policy): array
    {
        $areas = array_map(fn (WorkLocation $location): array => [
            'latitude' => (float) $location->latitude,
            'longitude' => (float) $location->longitude,
            'radius_meters' => (int) $location->geofence_radius_meters,
            'max_accuracy_meters' => (float) $policy->max_gps_accuracy_meters,
        ], $locations);

        return [
            'geofence' => count($areas) === 1 ? $areas[0] : null,
            'geofences' => array_map(
                fn (array $area, WorkLocation $location): array => ['name' => $location->name, ...$area],
                $areas,
                $locations,
            ),
        ];
    }

    /**
     * The schedule for the location the submitted position is in: an additional
     * location when inside its geofence, otherwise the primary one.
     *
     * @param  array<string, mixed>  $input
     * @return array{0: ?array<string, mixed>, 1: bool} The resolution and whether multi-location rules apply.
     */
    private function resolveClockIn(
        User $user,
        Tenant $tenant,
        Employee $employee,
        AttendancePolicy $policy,
        array $input,
        DateTimeImmutable $now,
    ): array {
        $resolution = $this->resolveClockInSchedule($user, $tenant, $now);
        $primary = ($resolution ?? $this->scheduleResolution->resolveForUser($user, $now))['work_location'];
        if (! $primary instanceof WorkLocation || ! $primary->hasUsableGeofence()) {
            return [$resolution, false];
        }

        $additional = $this->additionalLocations->usableLocations($employee, $now);
        unset($additional[(string) $primary->getKey()]);
        if ($additional === []) {
            return [$resolution, false];
        }

        $latitude = (float) $input['latitude'];
        $longitude = (float) $input['longitude'];
        $locations = [$primary];
        $resolutions = [(string) $primary->getKey() => $resolution];
        foreach ($additional as $id => $location) {
            if (! $this->geofence->contains($location, $latitude, $longitude)) {
                continue;
            }
            $candidate = $this->resolveClockInSchedule($user, $tenant, $now, $location);
            // A flexible shift has no fixed interval, so it stays at the primary location.
            if ($candidate === null || ! $this->isFlexible($candidate)) {
                $locations[] = $location;
                $resolutions[$id] = $candidate;
            }
        }
        $matched = $this->geofence->match(
            $locations,
            $policy,
            $latitude,
            $longitude,
            (float) $input['accuracy_meters'],
        );

        return [$resolutions[(string) $matched->getKey()], true];
    }

    /**
     * Locations accepting this clock-out: the primary location of the occurrence
     * and the additional locations usable now. The clock-in location comes first
     * while it is still allowed and keeps its snapshot.
     *
     * @return list<WorkLocation>
     */
    private function clockOutLocations(Employee $employee, AttendanceRecord $record, DateTimeImmutable $now): array
    {
        $clockIn = $this->snapshotLocation($record, $record->workLocation);
        $additional = $record->shift_kind === AttendanceShift::KIND_FIXED
            ? $this->additionalLocations->usableLocations($employee, $now)
            : [];
        $primaryId = $this->primaryLocationId($record);

        $locations = [];
        if ($record->work_location_id === $primaryId || isset($additional[$record->work_location_id])) {
            $locations[$record->work_location_id] = $clockIn;
        }
        $primary = $record->work_location_id === $primaryId ? null : WorkLocation::query()
            ->where('tenant_id', $record->tenant_id)
            ->find($primaryId);
        if ($primary !== null) {
            $locations[$primaryId] = $primary;
        }

        return array_values(array_filter(
            $locations + $additional,
            fn (WorkLocation $location): bool => $location->hasUsableGeofence(),
        ));
    }

    private function primaryLocationId(AttendanceRecord $record): ?string
    {
        $assigned = $record->employee_assignment_id === null ? null : EmployeeAssignment::query()
            ->where('tenant_id', $record->tenant_id)
            ->whereKey($record->employee_assignment_id)
            ->value('work_location_id');

        return $assigned ?? AttendanceDefaultConfiguration::query()
            ->where('tenant_id', $record->tenant_id)
            ->whereKey($record->attendance_default_configuration_id)
            ->value('work_location_id');
    }

    /**
     * With several timezones, shifts on different local dates can overlap. Fixed
     * shifts are compared by schedule; a flexible one has no scheduled interval,
     * so its recorded punches are used and a missing clock-out blocks until it
     * is corrected.
     *
     * @param  array<string, mixed>  $resolution
     * @return 'shift_overlap'|'previous_attendance_unverified'|null
     */
    private function shiftConflict(Employee $employee, array $resolution): ?string
    {
        $start = $resolution['scheduled_start_at'];
        $end = $resolution['scheduled_end_at'];
        if (! $start instanceof DateTimeImmutable || ! $end instanceof DateTimeImmutable) {
            return null;
        }

        $workDate = Carbon::parse($resolution['work_date']);
        $records = AttendanceRecord::query()
            ->where('tenant_id', $employee->tenant_id)
            ->where('employee_id', $employee->getKey())
            ->whereNotNull('clocked_in_at')
            ->whereDate('work_date', '>=', $workDate->copy()->subDays(2)->toDateString())
            ->whereDate('work_date', '<=', $workDate->copy()->addDays(2)->toDateString())
            ->whereDate('work_date', '!=', $workDate->toDateString())
            ->get();
        foreach ($records as $record) {
            $fixed = $record->shift_kind === AttendanceShift::KIND_FIXED;
            $otherStart = $fixed ? $record->scheduled_start_at : $record->clocked_in_at;
            $otherEnd = $fixed ? $record->scheduled_end_at : $record->clocked_out_at;
            if ($otherStart === null || $otherEnd === null) {
                return 'previous_attendance_unverified';
            }
            if ($otherStart->getTimestamp() < $end->getTimestamp()
                && $otherEnd->getTimestamp() > $start->getTimestamp()) {
                return 'shift_overlap';
            }
        }

        return null;
    }

    /** @param  array<string, mixed>  $resolution */
    private function isFlexible(array $resolution): bool
    {
        return $resolution['shift'] instanceof AttendanceShift
            && $resolution['shift']->kind !== AttendanceShift::KIND_FIXED;
    }

    /** @return array<string, mixed> */
    private function eventLocation(WorkLocation $location): array
    {
        return [
            'work_location_id' => $location->getKey(),
            'location_latitude' => $location->latitude,
            'location_longitude' => $location->longitude,
            'geofence_radius_meters' => $location->geofence_radius_meters,
        ];
    }

    /**
     * @param  array<string, mixed>  $filters
     * @return LengthAwarePaginator<AttendanceRecord>
     */
    public function history(User $user, Tenant $tenant, array $filters): LengthAwarePaginator
    {
        [$employee, $link] = $this->readEmployee($user, $tenant);
        $query = AttendanceRecord::query()
            ->where('tenant_id', $tenant->getKey())
            ->where('employee_id', $employee->getKey())
            ->whereDate('work_date', '>=', $link->effective_from->toDateString())
            ->with(['shift', 'workLocation', 'events.photo', 'events.workLocation']);

        foreach (['from' => '>=', 'to' => '<='] as $field => $operator) {
            if (isset($filters[$field])) {
                $query->whereDate('work_date', $operator, $filters[$field]);
            }
        }
        if (isset($filters['status'])) {
            $query->where('status', $filters['status']);
        }

        return $query->orderByDesc('work_date')
            ->orderByDesc('created_at')
            ->paginate((int) ($filters['per_page'] ?? 20));
    }

    public function record(User $user, Tenant $tenant, string $recordId): AttendanceRecord
    {
        [$employee, $link] = $this->readEmployee($user, $tenant);

        return AttendanceRecord::query()
            ->where('tenant_id', $tenant->getKey())
            ->where('employee_id', $employee->getKey())
            ->whereDate('work_date', '>=', $link->effective_from->toDateString())
            ->with(['shift', 'workLocation', 'events.photo', 'events.workLocation'])
            ->findOrFail($recordId);
    }

    /**
     * @return array{0: User, 1: Employee, 2: object, 3: EmployeeUserLink}
     */
    private function lockPrincipal(User $authenticatedUser, Tenant $tenant, bool $allowInactive): array
    {
        $user = User::query()->whereKey($authenticatedUser->getKey())->lockForUpdate()->first();
        if ($user === null || ! $user->isActive() || $user->email_verified_at === null) {
            throw new AttendanceCommandException('FORBIDDEN', 403, 'The authenticated account is not eligible.');
        }

        $candidateLink = EmployeeUserLink::query()
            ->where('tenant_id', $tenant->getKey())
            ->where('user_id', $user->getKey())
            ->whereNull('revoked_at')
            ->whereNull('effective_to')
            ->first();
        if ($candidateLink === null) {
            throw new AttendanceCommandException('EMPLOYEE_NOT_LINKED', 404, 'The employee account link was not found.');
        }

        $employee = Employee::withTrashed()
            ->where('tenant_id', $tenant->getKey())
            ->whereKey($candidateLink->employee_id)
            ->lockForUpdate()
            ->first();
        if ($employee === null) {
            throw new AttendanceCommandException('EMPLOYEE_NOT_LINKED', 404, 'The employee account link was not found.');
        }
        $membership = DB::table('tenant_memberships')
            ->where('tenant_id', $tenant->getKey())
            ->where('user_id', $user->getKey())
            ->where('role', 'employee')
            ->where('status', 'active')
            ->lockForUpdate()
            ->first();
        if ($membership === null) {
            throw new AttendanceCommandException('EMPLOYEE_NOT_LINKED', 404, 'The employee account link was not found.');
        }

        $link = EmployeeUserLink::query()
            ->whereKey($candidateLink->getKey())
            ->where('tenant_id', $tenant->getKey())
            ->where('user_id', $user->getKey())
            ->where('employee_id', $employee->getKey())
            ->whereNull('revoked_at')
            ->whereNull('effective_to')
            ->lockForUpdate()
            ->first();
        if ($link === null) {
            throw new AttendanceCommandException('EMPLOYEE_NOT_LINKED', 404, 'The employee account link was not found.');
        }

        if (! $allowInactive && ($employee->trashed() || $employee->status !== 'active')) {
            throw new AttendanceCommandException('EMPLOYEE_NOT_ACTIVE', 403, 'The employee is not active.');
        }

        return [$user, $employee, $membership, $link];
    }

    /**
     * @return array{0: Employee, 1: EmployeeUserLink}
     */
    private function readEmployee(User $user, Tenant $tenant): array
    {
        if (! $user->isActive() || $user->email_verified_at === null) {
            throw new AttendanceCommandException('FORBIDDEN', 403, 'The authenticated account is not eligible.');
        }

        $link = $this->employeeUserLinks->currentForUser($tenant, $user);
        if ($link === null || $link->employee === null) {
            throw new AttendanceCommandException('EMPLOYEE_NOT_LINKED', 404, 'The employee account link was not found.');
        }

        return [$link->employee, $link];
    }

    private function assertLinkEffective(EmployeeUserLink $link, string $workDate): void
    {
        if ($link->effective_from->toDateString() > $workDate) {
            throw new AttendanceCommandException(
                'EMPLOYEE_LINK_NOT_EFFECTIVE',
                403,
                'The employee account link was not effective on this work date.',
            );
        }
    }

    /**
     * @return array<string, mixed>|null
     */
    private function resolveClockInSchedule(
        User $user,
        Tenant $tenant,
        DateTimeImmutable $now,
        ?WorkLocation $clockInLocation = null,
    ): ?array {
        $current = $this->scheduleResolution->resolveForUser($user, $now, $clockInLocation);
        $candidates = [];
        if ($current['eligible']) {
            $candidates[] = $current;
            $timezone = new DateTimeZone((string) $current['timezone']);
            $previousLocalInstant = $now->setTimezone($timezone)->modify('-1 day');
        }
        $candidateInstants = [
            $now->modify('-24 hours'),
        ];
        if (isset($previousLocalInstant)) {
            $candidateInstants[] = $previousLocalInstant->setTimezone(new DateTimeZone('UTC'));
        }
        foreach ($candidateInstants as $candidateInstant) {
            $candidate = $this->scheduleResolution->resolveForUser($user, $candidateInstant, $clockInLocation);
            if ($candidate['eligible']) {
                $candidates[] = $candidate;
            }
        }

        $candidates = collect($candidates)
            ->unique(fn (array $candidate): string => $candidate['work_date'].'|'.(
                $candidate['schedule_assignment']?->getKey()
                    ?? $candidate['default_configuration']?->getKey()
            ))
            ->values()
            ->all();

        $matches = array_values(array_filter(
            $candidates,
            fn (array $candidate): bool => $this->isWithinClockInWindow(
                $candidate,
                $this->policies->forTenant($tenant),
                $now,
            ),
        ));

        if (count($matches) > 1) {
            throw new AttendanceCommandException(
                'AMBIGUOUS_SCHEDULE',
                409,
                'More than one scheduled occurrence is eligible for clock-in.',
            );
        }

        return $matches[0] ?? $this->outsideWindowCandidate($tenant, $candidates, $now) ?? $candidates[0] ?? null;
    }

    /**
     * An occurrence without a record can still be clocked in to outside its
     * window. A shift that has already started wins over one that has not.
     *
     * @param  array<int, array<string, mixed>>  $candidates
     * @return array<string, mixed>|null
     */
    private function outsideWindowCandidate(Tenant $tenant, array $candidates, DateTimeImmutable $now): ?array
    {
        $policy = $this->policies->forTenant($tenant);

        return collect($candidates)
            ->filter(fn (array $candidate): bool => $this->canClockInAt($candidate, $policy, $now)
                && ! AttendanceRecord::query()
                    ->where('tenant_id', $tenant->getKey())
                    ->where('employee_id', $candidate['employee']->getKey())
                    ->whereDate('work_date', $candidate['work_date'])
                    ->exists())
            ->sortBy('work_date')
            ->first();
    }

    /**
     * @param  array<string, mixed>  $resolution
     * @return ?string The reason to record, or null inside the clock-in window.
     */
    private function assertClockInTime(
        array $resolution,
        AttendancePolicy $policy,
        DateTimeImmutable $now,
        ?string $reason,
    ): ?string {
        if ($this->isWithinClockInWindow($resolution, $policy, $now)) {
            return null;
        }
        if (! $this->canClockInAt($resolution, $policy, $now)) {
            throw new AttendanceCommandException(
                'OUTSIDE_WINDOW',
                422,
                'The scheduled occurrence no longer accepts a clock-in.',
            );
        }
        $reason = trim((string) $reason);
        if ($reason === '') {
            throw new AttendanceCommandException(
                'CLOCK_IN_REASON_REQUIRED',
                422,
                'A reason is required to clock in outside the clock-in window.',
            );
        }

        return $reason;
    }

    /**
     * Whether an occurrence accepts a clock-in, with a reason when outside its
     * window. A fixed shift stops at its closure instant, because no clock-out
     * would be possible afterwards; a flexible shift stops with its work date.
     *
     * @param  array<string, mixed>  $resolution
     */
    private function canClockInAt(array $resolution, AttendancePolicy $policy, DateTimeImmutable $now): bool
    {
        if ($this->isWithinClockInWindow($resolution, $policy, $now)) {
            return true;
        }
        if ($this->clockInWindow($resolution, $policy) === null) {
            return false;
        }
        $scheduledEnd = $resolution['scheduled_end_at'];
        $localDate = $now->setTimezone(new DateTimeZone((string) $resolution['timezone']))->format('Y-m-d');

        return $scheduledEnd instanceof DateTimeImmutable
            ? $localDate >= $resolution['work_date'] && $now->getTimestamp() <= $scheduledEnd->getTimestamp()
                + (int) $policy->missing_clock_out_grace_minutes * 60
            : $localDate === $resolution['work_date'];
    }

    /**
     * @param  array<string, mixed>  $resolution
     */
    private function isWithinClockInWindow(
        array $resolution,
        AttendancePolicy $policy,
        DateTimeImmutable $now,
    ): bool {
        $window = $this->clockInWindow($resolution, $policy);

        return $window !== null
            && $now->getTimestamp() >= $window['opens_at']->getTimestamp()
            && $now->getTimestamp() <= $window['closes_at']->getTimestamp();
    }

    /**
     * @param  array<string, mixed>  $resolution
     * @return array{opens_at: DateTimeImmutable, closes_at: DateTimeImmutable}|null
     */
    private function clockInWindow(array $resolution, AttendancePolicy $policy): ?array
    {
        $shift = $resolution['shift'] ?? null;
        if (! $shift instanceof AttendanceShift) {
            return null;
        }

        if ($shift->kind === AttendanceShift::KIND_FIXED) {
            $earliest = $latest = $resolution['scheduled_start_at'];
            if (! $earliest instanceof DateTimeImmutable) {
                return null;
            }
        } else {
            if ($shift->earliest_start_time === null || $shift->latest_start_time === null) {
                return null;
            }
            [$earliest, $latest] = array_map(
                fn (string $time): DateTimeImmutable => $this->timeResolver->localDateTimeToUtc(
                    (string) $resolution['work_date'],
                    $time,
                    (string) $resolution['timezone'],
                ),
                [(string) $shift->earliest_start_time, (string) $shift->latest_start_time],
            );
        }

        return [
            'opens_at' => $earliest->modify('-'.(int) $policy->early_clock_in_minutes.' minutes'),
            'closes_at' => $latest->modify('+'.(int) $policy->late_clock_in_cutoff_minutes.' minutes'),
        ];
    }

    private function assertCaptureFreshness(
        DateTimeImmutable $capturedAt,
        DateTimeImmutable $now,
        AttendancePolicy $policy,
    ): void {
        $age = (float) $now->format('U.u') - (float) $capturedAt->format('U.u');
        if ($age < 0 || $age > $policy->capture_freshness_seconds) {
            throw new AttendanceCommandException(
                'STALE_CAPTURE',
                422,
                'The submitted location capture is stale or in the future.',
            );
        }
    }

    /**
     * @param  array<string, mixed>  $photo
     */
    private function assertPhotoWithinPolicy(array $photo, AttendancePolicy $policy): void
    {
        if ($photo['source_size_bytes'] > $policy->selfie_max_bytes) {
            throw new AttendanceCommandException(
                'INVALID_SELFIE',
                422,
                'The selfie exceeds the tenant attendance policy size limit.',
            );
        }
    }

    private function parseCapturedAt(string $value): DateTimeImmutable
    {
        if (! preg_match('/(?:Z|[+-]\d{2}:\d{2})$/i', $value)) {
            throw new AttendanceCommandException(
                'INVALID_CAPTURE_TIME',
                422,
                'The capture timestamp must include an RFC 3339 timezone offset.',
            );
        }

        return (new DateTimeImmutable($value))->setTimezone(new DateTimeZone('UTC'));
    }

    /**
     * @param  array<string, mixed>  $input
     * @param  array<string, mixed>  $photo
     */
    private function fingerprint(
        string $command,
        array $input,
        DateTimeImmutable $capturedAt,
        array $photo,
    ): string {
        $canonical = [
            'command' => $command,
            'latitude' => sprintf('%.7F', (float) $input['latitude']),
            'longitude' => sprintf('%.7F', (float) $input['longitude']),
            'accuracy_meters' => sprintf('%.2F', (float) $input['accuracy_meters']),
            'captured_at' => $capturedAt->format('Y-m-d\TH:i:s.u\Z'),
            'device_id' => (string) ($input['device_id'] ?? ''),
            'is_mock_location' => filter_var($input['is_mock_location'] ?? false, FILTER_VALIDATE_BOOLEAN),
            'selfie_sha256' => $photo['source_sha256'],
        ];
        foreach (['outside_geofence_reason', 'early_departure_reason', 'outside_window_reason'] as $field) {
            if (isset($input[$field]) && trim($input[$field]) !== '') {
                $canonical[$field] = trim($input[$field]);
            }
        }

        return hash('sha256', json_encode($canonical, JSON_THROW_ON_ERROR));
    }

    private function validateIdempotencyKey(string $key): void
    {
        if (preg_match('/\A[\x21-\x7E]{1,128}\z/', $key) !== 1) {
            throw new AttendanceCommandException(
                'INVALID_IDEMPOTENCY_KEY',
                422,
                'The Idempotency-Key header must contain 1 to 128 printable ASCII characters.',
            );
        }
    }

    /**
     * @return array{status: 200, body: array<string, mixed>}|null
     */
    private function findIdempotentResult(
        Tenant $tenant,
        Employee $employee,
        string $key,
        string $command,
        string $fingerprint,
    ): ?array {
        $existing = AttendanceIdempotencyKey::query()
            ->where('tenant_id', $tenant->getKey())
            ->where('employee_id', $employee->getKey())
            ->where('key', $key)
            ->lockForUpdate()
            ->first();
        if ($existing === null) {
            return null;
        }
        if ($existing->command_type !== $command || ! hash_equals($existing->request_fingerprint, $fingerprint)) {
            throw new AttendanceCommandException(
                'IDEMPOTENCY_KEY_REUSED',
                409,
                'The Idempotency-Key was already used for a different request.',
            );
        }

        return ['status' => 200, 'body' => $existing->response_body];
    }

    /**
     * @param  array<string, mixed>  $body
     */
    private function storeIdempotencyResult(
        Tenant $tenant,
        Employee $employee,
        string $key,
        string $command,
        string $fingerprint,
        AttendanceRecord $record,
        int $status,
        array $body,
    ): void {
        AttendanceIdempotencyKey::query()->create([
            'tenant_id' => $tenant->getKey(),
            'employee_id' => $employee->getKey(),
            'key' => $key,
            'command_type' => $command,
            'request_fingerprint' => $fingerprint,
            'attendance_record_id' => $record->getKey(),
            'response_status' => $status,
            'response_body' => $body,
        ]);
    }

    /**
     * @param  array<string, mixed>  $photo
     */
    private function createPhoto(
        Tenant $tenant,
        AttendanceEvent $event,
        string $path,
        array $photo,
        DateTimeImmutable $now,
    ): void {
        AttendancePhoto::query()->create([
            'tenant_id' => $tenant->getKey(),
            'attendance_event_id' => $event->getKey(),
            'storage_path' => $path,
            'mime_type' => $photo['mime_type'],
            'size_bytes' => $photo['size_bytes'],
            'sha256' => $photo['sha256'],
            'width' => $photo['width'],
            'height' => $photo['height'],
            'uploaded_at' => $this->databaseTime($now),
        ]);
    }

    private function withPhotoIntent(Tenant $tenant, array $photo, callable $command): array
    {
        return $this->photoRecovery->withLock(function () use ($tenant, $photo, $command): array {
            $tenantId = (string) $tenant->getKey();
            $path = $this->photos->newPath($photo, $tenantId);
            $intentId = $this->photoRecovery->createIntent($tenantId, $path);
            try {
                $result = $command($path, $intentId);
            } catch (Throwable $original) {
                try {
                    $this->photoRecovery->reconcile($tenantId, $intentId);
                } catch (Throwable $cleanupException) {
                    $this->photoRecovery->reportFailure($tenantId, $intentId, $cleanupException);
                    throw new RuntimeException(
                        'The attendance transaction failed and its private image could not be reconciled.',
                        0,
                        $original,
                    );
                }

                throw $original;
            }

            try {
                $this->photoRecovery->reconcile($tenantId, $intentId);
            } catch (Throwable $exception) {
                $this->photoRecovery->reportFailure($tenantId, $intentId, $exception);
            }

            return $result;
        });
    }

    /**
     * @return array<string, mixed>
     */
    private function recordBody(AttendanceRecord $record): array
    {
        return ['data' => (new AttendanceRecordResource($record))->resolve()];
    }

    /**
     * @param  array<string, mixed>  $snapshot
     */
    private function policyFromSnapshot(array $snapshot): AttendancePolicy
    {
        return (new AttendancePolicy)->forceFill($snapshot);
    }

    /**
     * @return array<string, int|float>
     */
    private function policySnapshot(AttendancePolicy $policy): array
    {
        return [
            'max_gps_accuracy_meters' => (float) $policy->max_gps_accuracy_meters,
            'capture_freshness_seconds' => $policy->capture_freshness_seconds,
            'early_clock_in_minutes' => $policy->early_clock_in_minutes,
            'late_clock_in_cutoff_minutes' => $policy->late_clock_in_cutoff_minutes,
            'missing_clock_out_grace_minutes' => $policy->missing_clock_out_grace_minutes,
            'selfie_max_bytes' => $policy->selfie_max_bytes,
        ];
    }

    private function snapshotLocation(AttendanceRecord $record, ?WorkLocation $currentLocation): WorkLocation
    {
        $location = new WorkLocation;
        $location->forceFill([
            'id' => $record->work_location_id,
            'name' => $currentLocation?->name,
            'is_active' => $currentLocation?->is_active ?? false,
            'latitude' => $record->location_latitude,
            'longitude' => $record->location_longitude,
            'geofence_radius_meters' => $record->geofence_radius_meters,
        ]);

        return $location;
    }

    private function databaseTime(DateTimeImmutable $dateTime): string
    {
        return $dateTime
            ->setTimezone(new DateTimeZone('UTC'))
            ->format('Y-m-d H:i:s.u');
    }
}

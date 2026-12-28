<?php

namespace Tests\Feature;

use App\Models\AttendanceDefaultConfiguration;
use App\Models\AttendanceEvent;
use App\Models\AttendanceLocationSetting;
use App\Models\AttendanceRecord;
use App\Models\AttendanceShift;
use App\Models\AttendanceShiftBreak;
use App\Models\AttendanceWorkSchedule;
use App\Models\Employee;
use App\Models\EmployeeAssignment;
use App\Models\EmployeeAttendanceLocationAssignment;
use App\Models\EmployeeScheduleAssignment;
use App\Models\EmployeeUserLink;
use App\Models\Tenant;
use App\Models\User;
use App\Models\WorkLocation;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
use Illuminate\Testing\TestResponse;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class MultiLocationAttendanceTest extends TestCase
{
    protected function setUp(): void
    {
        parent::setUp();

        // Clocking rejects an outer transaction, and the migrations refuse to roll
        // back attendance history, so neither database testing trait applies.
        $this->artisan('migrate:fresh')->assertSuccessful();

        Storage::fake('hr-private');
        config(['filesystems.attendance_selfie_host' => gethostname()]);
    }

    private const BRANCH = ['latitude' => -6.3, 'longitude' => 106.9];

    private const ELSEWHERE = ['latitude' => -6.4, 'longitude' => 107.0];

    public function test_employee_clocks_in_at_an_additional_location_and_out_at_the_primary_one(): void
    {
        $worker = $this->worker();
        $branch = $this->additional($worker);

        $this->at('2026-12-07 09:00');
        $this->today($worker)
            ->assertJsonPath('data.can_clock_in', true)
            ->assertJsonPath('data.candidate_work_date', '2026-12-07')
            ->assertJsonPath('data.geofence', null)
            ->assertJsonCount(2, 'data.geofences')
            ->assertJsonPath('data.geofences.0.name', $worker['location']->name)
            ->assertJsonPath('data.geofences.1.name', $branch->name);

        $this->clock($worker, 'clock-in', '2026-12-07 09:00', self::BRANCH)->assertCreated()
            ->assertJsonPath('data.work_location.id', $branch->id)
            ->assertJsonPath('data.location_validation.result', 'inside')
            ->assertJsonPath('data.clock_out_location', null);
        $this->today($worker)->assertJsonPath('data.can_clock_out', true)->assertJsonCount(2, 'data.geofences');

        $this->clock($worker, 'clock-out', '2026-12-07 17:00')->assertOk()
            ->assertJsonPath('data.work_location.id', $branch->id)
            ->assertJsonPath('data.clock_out_location.id', $worker['location']->id)
            ->assertJsonPath('data.location_validation.result', 'inside');

        $this->assertSame(
            [$branch->id, $worker['location']->id],
            AttendanceEvent::query()->whereNotNull('punch_slot')->orderBy('occurred_at')->pluck('work_location_id')->all(),
        );
        $this->assertNotNull(AttendanceRecord::query()->sole()->employee_assignment_id);
    }

    public function test_clocking_outside_every_location_needs_a_reason_and_uses_the_primary_location(): void
    {
        $worker = $this->worker();
        $this->additional($worker);

        $this->clock($worker, 'clock-in', '2026-12-07 09:00', self::ELSEWHERE)
            ->assertUnprocessable()->assertJsonPath('code', 'OUTSIDE_GEOFENCE');
        $this->clock($worker, 'clock-in', '2026-12-07 09:01', [...self::ELSEWHERE, 'outside_geofence_reason' => 'Rapat klien'])
            ->assertCreated()
            ->assertJsonPath('data.work_location.id', $worker['location']->id)
            ->assertJsonPath('data.location_validation.result', 'outside');
        $this->clock($worker, 'clock-out', '2026-12-07 17:00', self::BRANCH)->assertOk()
            ->assertJsonPath('data.location_validation.result', 'inside');
    }

    public function test_overlapping_locations_are_rejected_for_both_punches(): void
    {
        $worker = $this->worker();
        $this->additional($worker, ['latitude' => -6.2005, 'longitude' => 106.8]);

        // Halfway between the two centres, a reason does not make the choice clear.
        $between = ['latitude' => -6.20025, 'outside_geofence_reason' => 'Di antara'];
        $this->clock($worker, 'clock-in', '2026-12-07 09:00', $between)
            ->assertUnprocessable()->assertJsonPath('code', 'AMBIGUOUS_ATTENDANCE_LOCATION');
        $this->assertDatabaseCount('attendance_records', 0);
        $this->clock($worker, 'clock-in', '2026-12-07 09:01', [...$between, 'accuracy_meters' => 500])
            ->assertUnprocessable()->assertJsonPath('code', 'GPS_ACCURACY_TOO_LOW');

        $this->clock($worker, 'clock-in', '2026-12-07 09:02', ['latitude' => -6.1995])->assertCreated();
        $this->clock($worker, 'clock-out', '2026-12-07 17:00', $between)
            ->assertUnprocessable()->assertJsonPath('code', 'AMBIGUOUS_ATTENDANCE_LOCATION');
    }

    public function test_only_current_unarchived_active_locations_of_the_employee_apply(): void
    {
        $worker = $this->worker();
        $branch = $this->additional($worker, self::BRANCH, ['effective_from' => '2026-12-08', 'effective_to' => '2026-12-09']);
        $assignment = EmployeeAttendanceLocationAssignment::query()->sole();
        $colleague = $this->worker($worker['tenant']);
        $stranger = $this->worker();
        $this->additional($stranger, self::ELSEWHERE);

        foreach (['2026-12-07', '2026-12-10'] as $date) {
            $this->clock($worker, 'clock-in', "{$date} 09:00", self::BRANCH)
                ->assertUnprocessable()->assertJsonPath('code', 'OUTSIDE_GEOFENCE');
        }
        $this->clock($colleague, 'clock-in', '2026-12-08 09:00', self::BRANCH)->assertUnprocessable();
        $this->clock($worker, 'clock-in', '2026-12-08 09:00', self::ELSEWHERE)->assertUnprocessable();

        $branch->update(['is_active' => false]);
        $this->clock($worker, 'clock-in', '2026-12-08 09:01', self::BRANCH)->assertUnprocessable();
        $branch->update(['is_active' => true]);
        $assignment->forceFill(['archived_at' => now()])->save();
        $this->clock($worker, 'clock-in', '2026-12-08 09:02', self::BRANCH)->assertUnprocessable();
        $assignment->forceFill(['archived_at' => null])->save();
        $this->clock($worker, 'clock-in', '2026-12-09 09:00', self::BRANCH)->assertCreated();
    }

    public function test_expired_location_is_not_accepted_at_clock_out(): void
    {
        $worker = $this->worker(shift: null, overnight: true);
        $this->additional($worker, self::BRANCH, ['effective_from' => '2026-12-07', 'effective_to' => '2026-12-07']);

        $this->clock($worker, 'clock-in', '2026-12-07 22:00', self::BRANCH)->assertCreated();
        $this->clock($worker, 'clock-out', '2026-12-08 06:00', self::BRANCH)
            ->assertUnprocessable()->assertJsonPath('code', 'OUTSIDE_GEOFENCE');
        $this->today($worker)->assertJsonPath('data.can_clock_out', true)
            ->assertJsonPath('data.geofence.latitude', -6.2);
        $this->clock($worker, 'clock-out', '2026-12-08 06:01')->assertOk()
            ->assertJsonPath('data.work_date', '2026-12-07');
    }

    public function test_matched_location_decides_the_timezone_and_today_states_only_what_is_shared(): void
    {
        $worker = $this->worker();
        $this->additional($worker, self::BRANCH, timezone: 'Asia/Jayapura');

        // 09:00 in Jakarta is 11:00 in Jayapura.
        $this->at('2026-12-07 09:00');
        $this->today($worker)
            ->assertJsonPath('data.can_clock_in', true)
            ->assertJsonPath('data.candidate_work_date', '2026-12-07')
            ->assertJsonPath('data.timezone', null)
            ->assertJsonPath('data.clock_in_opens_at', null);
        $this->clock($worker, 'clock-in', '2026-12-07 09:00', self::BRANCH)->assertCreated()
            ->assertJsonPath('data.timezone', 'Asia/Jayapura')
            ->assertJsonPath('data.arrival_status', 'late')
            ->assertJsonPath('data.late_minutes', 115);
    }

    public function test_shifts_that_overlap_across_timezones_are_rejected(): void
    {
        $worker = $this->worker(overnight: true);
        $this->additional($worker, self::BRANCH, timezone: 'Pacific/Kiritimati');

        $this->clock($worker, 'clock-in', '2026-12-08 04:00', ['outside_window_reason' => 'Terlambat'])
            ->assertCreated()->assertJsonPath('data.work_date', '2026-12-07');
        $this->clock($worker, 'clock-out', '2026-12-08 06:00')->assertOk();
        // The 8 December shift in Kiritimati starts at 08:00 UTC; stretch the first shift past it.
        AttendanceRecord::query()->sole()->forceFill(['scheduled_end_at' => '2026-12-08 09:00:00'])->save();

        $this->clock($worker, 'clock-in', '2026-12-08 15:00', self::BRANCH)
            ->assertConflict()->assertJsonPath('code', 'SHIFT_OVERLAP');
        $this->assertDatabaseCount('attendance_records', 1);
    }

    public function test_flexible_shift_stays_at_the_primary_location(): void
    {
        $tenant = Tenant::factory()->create();
        $shift = AttendanceShift::factory()->forTenant($tenant)->flexible()->create();
        $worker = $this->worker($tenant, $shift);
        $this->additional($worker);

        $this->at('2026-12-07 09:00');
        $this->today($worker)->assertJsonCount(1, 'data.geofences')->assertJsonPath('data.geofence.latitude', -6.2);
        $this->clock($worker, 'clock-in', '2026-12-07 09:00', self::BRANCH)
            ->assertUnprocessable()->assertJsonPath('code', 'OUTSIDE_GEOFENCE');
        $this->clock($worker, 'clock-in', '2026-12-07 09:01')->assertCreated();
        $this->clock($worker, 'clock-out', '2026-12-07 17:00', self::BRANCH)
            ->assertUnprocessable()->assertJsonPath('code', 'OUTSIDE_GEOFENCE');

        // Without a clock-out the interval is unknown, so a fixed shift elsewhere waits for a correction.
        DB::table('attendance_records')->update(['status' => 'missing_clock_out']);
        $fixed = AttendanceShift::factory()->forTenant($tenant)->create();
        $schedule = $this->schedule($tenant, $fixed);
        EmployeeScheduleAssignment::query()->update(['effective_to' => '2026-12-07']);
        EmployeeScheduleAssignment::factory()->create([
            'tenant_id' => $tenant->id, 'employee_id' => $worker['employee']->id,
            'work_schedule_id' => $schedule->id, 'effective_from' => '2026-12-08',
        ]);
        $this->clock($worker, 'clock-in', '2026-12-08 09:00', self::BRANCH)
            ->assertConflict()->assertJsonPath('code', 'PREVIOUS_ATTENDANCE_UNVERIFIED');
        $this->today($worker)->assertJsonPath('data.can_clock_in', false)
            ->assertJsonPath('data.reason_detail', 'previous_attendance_unverified');
        DB::table('attendance_records')->update(['clocked_out_at' => '2026-12-07 10:00:00']);
        $this->clock($worker, 'clock-in', '2026-12-08 09:01', self::BRANCH)->assertCreated();
    }

    public function test_employee_without_an_hr_assignment_uses_the_company_default(): void
    {
        $worker = $this->worker();
        EmployeeAssignment::query()->delete();
        EmployeeScheduleAssignment::query()->delete();
        $this->at('2026-12-07 09:00');
        $this->today($worker)->assertJsonPath('data.reason_detail', 'hr_assignment_not_found');

        $default = $this->companyDefault($worker);
        $branch = $this->additional($worker);
        $this->today($worker)->assertJsonPath('data.can_clock_in', true)->assertJsonCount(2, 'data.geofences');
        $this->clock($worker, 'clock-in', '2026-12-07 09:00')->assertCreated()
            ->assertJsonPath('data.work_location.id', $worker['location']->id)
            ->assertJsonPath('data.default_configuration_id', $default->id);
        $this->assertNull(AttendanceRecord::query()->sole()->employee_assignment_id);
        $this->clock($worker, 'clock-out', '2026-12-07 17:00', self::BRANCH)->assertOk()
            ->assertJsonPath('data.clock_out_location.id', $branch->id);
    }

    public function test_unusable_hr_location_blocks_instead_of_falling_back(): void
    {
        $worker = $this->worker();
        $hrLocation = WorkLocation::factory()->forTenant($worker['tenant'])->create(['is_active' => false]);
        $this->companyDefault($worker);
        $this->additional($worker);
        EmployeeAssignment::query()->update(['work_location_id' => $hrLocation->id]);

        $this->at('2026-12-07 09:00');
        $this->today($worker)->assertJsonPath('data.can_clock_in', false)
            ->assertJsonPath('data.reason_detail', 'hr_assignment_not_found');
        foreach ([[], self::BRANCH] as $position) {
            $this->clock($worker, 'clock-in', '2026-12-07 09:00', $position)
                ->assertUnprocessable()->assertJsonPath('code', 'NOT_SCHEDULED');
        }
    }

    /** @param array<string, mixed> $worker */
    private function companyDefault(array $worker): AttendanceDefaultConfiguration
    {
        $owner = User::factory()->create();
        $owner->tenants()->attach($worker['tenant'], ['role' => 'owner']);

        return AttendanceDefaultConfiguration::query()->create([
            'tenant_id' => $worker['tenant']->id,
            'work_schedule_id' => $worker['schedule']->id,
            'work_location_id' => $worker['location']->id,
            'effective_from' => '2026-12-01',
            'company_timezone' => 'Asia/Jakarta',
            'created_by_user_id' => $owner->id,
        ]);
    }

    /**
     * @param  array<string, mixed>  $worker
     * @param  array<string, float>  $position
     * @param  array<string, string>  $period
     */
    private function additional(array $worker, array $position = self::BRANCH, array $period = [], string $timezone = 'Asia/Jakarta'): WorkLocation
    {
        $location = WorkLocation::factory()->forTenant($worker['tenant'])
            ->create([...$position, 'geofence_radius_meters' => 100]);
        AttendanceLocationSetting::factory()->forWorkLocation($location)->create(['timezone' => $timezone]);
        EmployeeAttendanceLocationAssignment::query()->create([
            'tenant_id' => $worker['tenant']->id,
            'employee_id' => $worker['employee']->id,
            'work_location_id' => $location->id,
            'effective_from' => '2026-12-01',
            'created_by_user_id' => $worker['user']->id,
            ...$period,
        ]);

        return $location;
    }

    /**
     * @return array<string, mixed>
     */
    private function worker(?Tenant $tenant = null, ?AttendanceShift $shift = null, bool $overnight = false): array
    {
        $tenant ??= Tenant::factory()->create();
        $from = '2026-12-01';
        $employee = Employee::factory()->forTenant($tenant)->create(['join_date' => $from]);
        $user = User::factory()->create();
        EmployeeUserLink::factory()->create([
            'tenant_id' => $tenant->id,
            'employee_id' => $employee->id,
            'user_id' => $user->id,
            'effective_from' => $from,
        ]);
        $location = WorkLocation::factory()->forTenant($tenant)->create([
            'latitude' => -6.2,
            'longitude' => 106.8,
            'geofence_radius_meters' => 100,
        ]);
        AttendanceLocationSetting::factory()->forWorkLocation($location)->create();
        EmployeeAssignment::factory()->forEmployee($employee)->create([
            'work_location_id' => $location->id,
            'effective_from' => $from,
        ]);
        $shift ??= AttendanceShift::factory()->forTenant($tenant)->create($overnight
            ? ['start_time' => '22:00:00', 'end_time' => '06:00:00', 'ends_next_day' => true]
            : []);
        AttendanceShiftBreak::query()->create([
            'tenant_id' => $tenant->id,
            'shift_id' => $shift->id,
            'start_offset_minutes' => 180,
            'end_offset_minutes' => 240,
            'is_paid' => false,
            'sort_order' => 1,
        ]);
        $schedule = $this->schedule($tenant, $shift);
        EmployeeScheduleAssignment::factory()->create([
            'tenant_id' => $tenant->id,
            'employee_id' => $employee->id,
            'work_schedule_id' => $schedule->id,
            'effective_from' => $from,
        ]);

        return ['tenant' => $tenant, 'user' => $user, 'employee' => $employee, 'location' => $location, 'schedule' => $schedule];
    }

    private function schedule(Tenant $tenant, AttendanceShift $shift): AttendanceWorkSchedule
    {
        $schedule = AttendanceWorkSchedule::factory()->forTenant($tenant)->create();
        foreach (range(1, 7) as $day) {
            DB::table('attendance_work_schedule_days')->insert([
                'tenant_id' => $tenant->id,
                'work_schedule_id' => $schedule->id,
                'day_of_week' => $day,
                'is_working_day' => true,
                'shift_id' => $shift->id,
            ]);
        }

        return $schedule;
    }

    /** Freeze the server clock at a Jakarta wall time. */
    private function at(string $localTime): void
    {
        $this->travelTo(Carbon::parse($localTime, 'Asia/Jakarta')->utc());
    }

    /** @param array<string, mixed> $worker */
    private function clock(array $worker, string $command, string $localTime, array $extra = []): TestResponse
    {
        $this->at($localTime);
        Sanctum::actingAs($worker['user']);

        return $this->withHeaders([
            'X-Tenant-ID' => $worker['tenant']->id,
            'Idempotency-Key' => (string) Str::uuid(),
        ])->postJson('/api/v1/attendance/me/'.$command, [
            'latitude' => -6.2,
            'longitude' => 106.8,
            'accuracy_meters' => 10,
            'captured_at' => now('UTC')->format('Y-m-d\TH:i:s\Z'),
            'selfie' => UploadedFile::fake()->image('selfie.jpg', 40, 40),
            ...$extra,
        ]);
    }

    /** @param array<string, mixed> $worker */
    private function today(array $worker): TestResponse
    {
        Sanctum::actingAs($worker['user']);

        return $this->withHeaders(['X-Tenant-ID' => $worker['tenant']->id])
            ->getJson('/api/v1/attendance/me/today')
            ->assertOk();
    }
}

<?php

namespace Tests\Feature;

use App\Models\AttendanceLocationSetting;
use App\Models\AttendanceShift;
use App\Models\AttendanceShiftBreak;
use App\Models\AttendanceWorkSchedule;
use App\Models\Employee;
use App\Models\EmployeeAssignment;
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

class AttendanceGeofencePreviewTest extends TestCase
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

    public function test_geofence_is_shown_only_while_the_employee_can_clock(): void
    {
        $worker = $this->worker();

        $this->at('2026-12-07 05:00');
        $this->today($worker)
            ->assertJsonPath('data.can_clock_in', false)
            ->assertJsonPath('data.geofence', null);

        $this->at('2026-12-07 09:00');
        $this->assertGeofence($this->today($worker)->assertJsonPath('data.can_clock_in', true));

        $this->clock($worker, 'clock-in', '2026-12-07 09:00')->assertCreated();
        $this->assertGeofence($this->today($worker)->assertJsonPath('data.can_clock_out', true));

        $this->clock($worker, 'clock-out', '2026-12-07 16:00')->assertOk();
        $this->today($worker)
            ->assertJsonPath('data.can_clock_out', false)
            ->assertJsonPath('data.geofence', null);
    }

    public function test_clock_out_preview_keeps_the_area_recorded_at_clock_in(): void
    {
        $worker = $this->worker();
        $this->clock($worker, 'clock-in', '2026-12-07 09:00')->assertCreated();
        WorkLocation::query()->where('tenant_id', $worker['tenant']->id)->sole()
            ->update(['latitude' => -6.3, 'geofence_radius_meters' => 500]);

        $this->assertGeofence($this->today($worker));
        $this->clock($worker, 'clock-out', '2026-12-07 17:00')->assertOk();
    }

    public function test_incomplete_work_location_has_no_geofence(): void
    {
        $worker = $this->worker();
        WorkLocation::query()->where('tenant_id', $worker['tenant']->id)->sole()
            ->update(['latitude' => null, 'longitude' => null, 'geofence_radius_meters' => null]);

        $this->at('2026-12-07 09:00');
        $this->today($worker)
            ->assertJsonPath('data.reason', 'location_not_configured')
            ->assertJsonPath('data.geofence', null);
    }

    private function assertGeofence(TestResponse $response): void
    {
        $this->assertEquals([
            'latitude' => -6.2,
            'longitude' => 106.8,
            'radius_meters' => 100,
            'max_accuracy_meters' => 50,
        ], $response->json('data.geofence'));
    }

    /**
     * @return array{tenant: Tenant, user: User, employee: Employee}
     */
    private function worker(?Tenant $tenant = null, ?AttendanceShift $shift = null): array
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
        $shift ??= AttendanceShift::factory()->forTenant($tenant)->create();
        AttendanceShiftBreak::query()->create([
            'tenant_id' => $tenant->id,
            'shift_id' => $shift->id,
            'start_offset_minutes' => 180,
            'end_offset_minutes' => 240,
            'is_paid' => false,
            'sort_order' => 1,
        ]);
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
        EmployeeScheduleAssignment::factory()->create([
            'tenant_id' => $tenant->id,
            'employee_id' => $employee->id,
            'work_schedule_id' => $schedule->id,
            'effective_from' => $from,
        ]);

        return ['tenant' => $tenant, 'user' => $user, 'employee' => $employee];
    }

    /** Freeze the server clock at a Jakarta wall time. */
    private function at(string $localTime): void
    {
        $this->travelTo(Carbon::parse($localTime, 'Asia/Jakarta')->utc());
    }

    /** @param array{tenant: Tenant, user: User, employee: Employee} $worker */
    private function clock(array $worker, string $command, string $localTime): TestResponse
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
        ]);
    }

    /** @param array{tenant: Tenant, user: User, employee: Employee} $worker */
    private function today(array $worker): TestResponse
    {
        Sanctum::actingAs($worker['user']);

        return $this->withHeaders(['X-Tenant-ID' => $worker['tenant']->id])
            ->getJson('/api/v1/attendance/me/today')
            ->assertOk();
    }
}

<?php

namespace Tests\Feature;

use App\Models\AttendanceEvent;
use App\Models\AttendanceLocationSetting;
use App\Models\AttendanceRecord;
use App\Models\AttendanceShift;
use App\Models\AttendanceWorkSchedule;
use App\Models\Employee;
use App\Models\EmployeeAssignment;
use App\Models\EmployeeScheduleAssignment;
use App\Models\EmployeeUserLink;
use App\Models\Tenant;
use App\Models\User;
use App\Models\WorkLocation;
use Illuminate\Foundation\Testing\TestCase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;
use Illuminate\Testing\TestResponse;
use Laravel\Sanctum\Sanctum;

class AttendanceClockRateLimitTest extends TestCase
{
    private const EFFECTIVE_FROM = '2026-11-01';

    private Tenant $tenant;

    private WorkLocation $location;

    private AttendanceWorkSchedule $schedule;

    protected function setUp(): void
    {
        parent::setUp();

        // Selfie writes reject an outer transaction, so RefreshDatabase cannot be used.
        $this->artisan('migrate:fresh');
        Storage::fake('hr-private');
        config(['filesystems.attendance_selfie_host' => gethostname()]);
        $this->travelTo('2026-12-02 02:00:00');

        $this->tenant = Tenant::factory()->create();
        $this->location = WorkLocation::factory()->forTenant($this->tenant)->create([
            'latitude' => -6.2,
            'longitude' => 106.8,
            'geofence_radius_meters' => 250,
        ]);
        AttendanceLocationSetting::factory()->forWorkLocation($this->location)->create();
        $shift = AttendanceShift::factory()->forTenant($this->tenant)->create();
        $this->schedule = AttendanceWorkSchedule::factory()->forTenant($this->tenant)->create();
        foreach (range(1, 7) as $day) {
            DB::table('attendance_work_schedule_days')->insert([
                'tenant_id' => $this->tenant->getKey(),
                'work_schedule_id' => $this->schedule->getKey(),
                'day_of_week' => $day,
                'is_working_day' => true,
                'shift_id' => $shift->getKey(),
            ]);
        }
    }

    public function test_employees_sharing_one_ip_can_all_clock_in_within_a_minute(): void
    {
        foreach (range(1, 25) as $number) {
            $this->clockIn($this->employeeUser(), "office-{$number}")->assertCreated();
        }

        $this->assertSame(25, AttendanceRecord::query()->count());
    }

    public function test_one_employee_is_limited_without_blocking_a_colleague_on_the_same_ip(): void
    {
        $user = $this->employeeUser();
        $this->clockIn($user, 'same-key')->assertCreated();
        foreach (range(1, 4) as $attempt) {
            $this->clockIn($user, 'same-key')->assertOk();
        }

        $this->clockIn($user, 'same-key')->assertTooManyRequests()->assertHeader('Retry-After');
        $this->clockIn($this->employeeUser(), 'colleague')->assertCreated();
    }

    public function test_one_ip_is_still_capped_across_employees(): void
    {
        $users = array_map(fn (): User => $this->employeeUser(), range(1, 25));
        foreach (range(0, 119) as $attempt) {
            Sanctum::actingAs($users[$attempt % 25]);
            $this->postJson('/api/v1/attendance/me/clock-in', [], $this->tenantHeader())
                ->assertUnprocessable();
        }

        $this->clockIn($this->employeeUser(), 'over-the-cap')->assertTooManyRequests();
    }

    public function test_clocking_in_again_after_an_unknown_result_does_not_record_twice(): void
    {
        $user = $this->employeeUser();
        $recordId = $this->clockIn($user, 'lost-response')->assertCreated()->json('data.id');

        $this->clockIn($user, 'lost-response')->assertOk()->assertJsonPath('data.id', $recordId);
        $rejection = $this->clockIn($user, 'after-restart')->assertConflict();
        $this->assertContains(
            $rejection->json('code'),
            ['OCCURRENCE_ALREADY_EXISTS', 'OPEN_OCCURRENCE_EXISTS'],
        );

        $this->assertSame(1, AttendanceRecord::query()->count());
        $this->assertSame(1, AttendanceEvent::query()->where('punch_slot', 'clock_in')->count());
    }

    private function clockIn(User $user, string $idempotencyKey): TestResponse
    {
        Sanctum::actingAs($user);

        return $this->post('/api/v1/attendance/me/clock-in', [
            'latitude' => '-6.2',
            'longitude' => '106.8',
            'accuracy_meters' => '12',
            'captured_at' => '2026-12-02T01:59:50Z',
            'selfie' => UploadedFile::fake()->image('selfie.jpg', 8, 8),
        ], [
            ...$this->tenantHeader(),
            'Accept' => 'application/json',
            'Idempotency-Key' => $idempotencyKey,
        ]);
    }

    /**
     * @return array{X-Tenant-ID: string}
     */
    private function tenantHeader(): array
    {
        return ['X-Tenant-ID' => (string) $this->tenant->getKey()];
    }

    private function employeeUser(): User
    {
        $employee = Employee::factory()->forTenant($this->tenant)->create(['join_date' => self::EFFECTIVE_FROM]);
        $link = EmployeeUserLink::factory()->create([
            'tenant_id' => $this->tenant->getKey(),
            'employee_id' => $employee->getKey(),
            'effective_from' => self::EFFECTIVE_FROM,
        ]);
        EmployeeAssignment::factory()->forEmployee($employee)->create([
            'work_location_id' => $this->location->getKey(),
            'effective_from' => self::EFFECTIVE_FROM,
        ]);
        EmployeeScheduleAssignment::factory()->create([
            'tenant_id' => $this->tenant->getKey(),
            'employee_id' => $employee->getKey(),
            'work_schedule_id' => $this->schedule->getKey(),
            'effective_from' => self::EFFECTIVE_FROM,
        ]);

        return $link->user;
    }
}

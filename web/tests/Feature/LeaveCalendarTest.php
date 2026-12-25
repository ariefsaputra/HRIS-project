<?php

namespace Tests\Feature;

use App\Models\AttendanceRecord;
use App\Models\AttendanceShift;
use App\Models\AttendanceWorkSchedule;
use App\Models\CompanyProfile;
use App\Models\Employee;
use App\Models\EmployeeAssignment;
use App\Models\EmployeeScheduleAssignment;
use App\Models\EmployeeUserLink;
use App\Models\LeaveBalance;
use App\Models\LeaveRequest;
use App\Models\LeaveType;
use App\Models\Tenant;
use App\Models\User;
use App\Models\WorkLocation;
use App\Services\Attendance\WorkdayCalendarService;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\DB;
use Illuminate\Testing\TestResponse;
use Inertia\Testing\AssertableInertia as Assert;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class LeaveCalendarTest extends TestCase
{
    use RefreshDatabase;

    private Tenant $tenant;

    private User $owner;

    private User $user;

    private Employee $employee;

    protected function setUp(): void
    {
        parent::setUp();
        // Friday 25 December 2026, 08:00 in Jakarta.
        $this->travelTo(Carbon::parse('2026-12-25 08:00', 'Asia/Jakarta')->utc());
        $this->tenant = Tenant::factory()->create();
        CompanyProfile::factory()->forTenant($this->tenant)->create(['timezone' => 'Asia/Jakarta']);
        $this->owner = User::factory()->create();
        $this->owner->tenants()->attach($this->tenant->id, ['role' => 'owner']);
        $this->user = User::factory()->create();
        $this->employee = Employee::factory()->forTenant($this->tenant)->create(['join_date' => '2025-01-15']);
        EmployeeUserLink::factory()->create([
            'tenant_id' => $this->tenant->id, 'employee_id' => $this->employee->id,
            'user_id' => $this->user->id, 'effective_from' => '2025-01-15',
        ]);
        $this->assignWeekdaySchedule();
    }

    public function test_balance_skips_days_off_and_holidays(): void
    {
        $type = $this->leaveType();
        LeaveBalance::factory()->create([
            'tenant_id' => $this->tenant->id, 'employee_id' => $this->employee->id,
            'leave_type_id' => $type->id, 'year' => 2026, 'allocated_days' => 3,
        ]);
        $this->api($this->owner, 'PUT', 'leave/approval-workflow', ['approver_user_ids' => [$this->owner->id]])->assertOk();
        $this->saveHolidays([['date' => '2026-12-25', 'name' => 'Natal']])->assertOk()->assertJsonPath('data.0.name', 'Natal');

        // Thursday to Monday: the holiday and the weekend are free.
        $this->api($this->user, 'GET', 'leave/me/day-count?start_date=2026-12-24&end_date=2026-12-28')
            ->assertOk()->assertExactJson(['data' => ['calendar_days' => 5, 'charged_days' => 2]]);
        $this->submit($type, '2026-12-24', '2026-12-28')->assertCreated();
        $this->assertDatabaseHas('leave_balance_reservations', ['days' => 2, 'status' => 'reserved']);
        $this->submit($type, '2026-12-19', '2026-12-20')
            ->assertUnprocessable()->assertJsonPath('code', 'LEAVE_NO_WORKING_DAYS');
        $this->assertSame(1, LeaveRequest::query()->count());
    }

    public function test_holidays_are_managed_by_owners_and_isolated(): void
    {
        $id = $this->saveHolidays([['date' => '2027-01-01', 'name' => 'Tahun Baru']])->json('data.0.id');
        $this->saveHolidays([['date' => '2027-01-01', 'name' => 'Tahun Baru Masehi']])
            ->assertJsonCount(1, 'data')->assertJsonPath('data.0.name', 'Tahun Baru Masehi');
        $this->saveHolidays([['date' => '01/01/2027', 'name' => 'Salah']])->assertUnprocessable();

        $hr = User::factory()->create();
        $hr->tenants()->attach($this->tenant->id, ['role' => 'hr']);
        $this->api($hr, 'GET', 'company-holidays?year=2027')->assertOk()->assertJsonCount(1, 'data');
        $this->api($hr, 'DELETE', "company-holidays/{$id}")->assertForbidden();
        $this->api($this->user, 'GET', 'company-holidays?year=2027')->assertForbidden();
        $this->api($this->user, 'GET', 'attendance/me/schedule?from=2027-01-01&to=2027-01-01')
            ->assertOk()->assertJsonPath('data.0.holiday', 'Tahun Baru Masehi');

        $other = Tenant::factory()->create();
        $foreignOwner = User::factory()->create();
        $foreignOwner->tenants()->attach($other->id, ['role' => 'owner']);
        $this->api($foreignOwner, 'DELETE', "company-holidays/{$id}", [], $other)->assertNotFound();
        $this->api($this->owner, 'DELETE', "company-holidays/{$id}")->assertNoContent();
        $this->assertDatabaseCount('company_holidays', 0);
    }

    public function test_summary_separates_presence_leave_holidays_and_absence(): void
    {
        $this->saveHolidays([['date' => '2026-12-24', 'name' => 'Cuti bersama']])->assertOk();
        $this->attend('2026-12-21', 'completed', 10);
        $this->attend('2026-12-18', 'missing_clock_out');
        LeaveRequest::query()->create([
            'tenant_id' => $this->tenant->id, 'employee_id' => $this->employee->id,
            'leave_type_id' => $this->leaveType()->id, 'requested_by_user_id' => $this->user->id,
            'start_date' => '2026-12-22', 'end_date' => '2026-12-22', 'reason' => 'Izin', 'status' => 'approved',
            'workflow_snapshot' => ['steps' => []], 'submitted_at' => now(),
        ]);

        // Friday 18 to Friday 25, which is still running.
        $this->api($this->owner, 'GET', 'attendance/summary?from=2026-12-18&to=2026-12-25')->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.scheduled_days', 5)
            ->assertJsonPath('data.0.holiday_days', 1)
            ->assertJsonPath('data.0.present_days', 2)
            ->assertJsonPath('data.0.late_days', 1)
            ->assertJsonPath('data.0.missing_clock_out_days', 1)
            ->assertJsonPath('data.0.leave_days', 1)
            ->assertJsonPath('data.0.absent_dates', ['2026-12-23']);

        $this->api($this->user, 'GET', 'attendance/summary?from=2026-12-19&to=2026-12-25')->assertForbidden();
        $this->api($this->user, 'GET', 'attendance/me/summary')->assertOk()
            ->assertJsonPath('data.month', '2026-12')->assertJsonPath('data.leave_days', 1);
        $this->api($this->user, 'GET', 'attendance/me/summary?month=2024-12')->assertOk()
            ->assertJsonPath('data.absent_days', 0);
    }

    public function test_yearly_grant_carries_over_once_and_respects_manual_balances(): void
    {
        $type = $this->leaveType(['annual_allocation_days' => 12, 'max_carryover_days' => 5]);
        $newcomer = Employee::factory()->forTenant($this->tenant)->create(['join_date' => '2026-06-01']);
        $manual = Employee::factory()->forTenant($this->tenant)->create(['join_date' => '2020-01-01']);
        $balance = fn (Employee $employee, int $year, array $values) => LeaveBalance::factory()->create([
            'tenant_id' => $this->tenant->id, 'employee_id' => $employee->id, 'leave_type_id' => $type->id, 'year' => $year, ...$values,
        ]);
        $balance($this->employee, 2026, ['allocated_days' => 12, 'used_days' => 4, 'reserved_days' => 1]);
        $balance($manual, 2027, ['allocated_days' => 3]);

        // 00:30 on 1 January in Jakarta is still 2026 in UTC.
        $this->travelTo(Carbon::parse('2027-01-01 00:30', 'Asia/Jakarta')->utc());
        $this->artisan('leave-balances:grant')->expectsOutput('Granted: 1; failed: 0.')->assertSuccessful();
        $this->artisan('leave-balances:grant')->expectsOutput('Granted: 0; failed: 0.')->assertSuccessful();

        $granted = LeaveBalance::query()->where('employee_id', $this->employee->id)->where('year', 2027)->sole();
        $this->assertSame([17, 5], [$granted->allocated_days, $granted->carried_over_days]);
        $this->assertSame(3, LeaveBalance::query()->where('employee_id', $manual->id)->sole()->allocated_days);
        $this->assertFalse(LeaveBalance::query()->where('employee_id', $newcomer->id)->exists());
        $this->assertDatabaseHas('leave_balance_events', ['leave_balance_id' => $granted->id, 'actor_user_id' => null, 'new_allocation' => 17]);

        $this->travelTo(Carbon::parse('2027-06-01 00:30', 'Asia/Jakarta')->utc());
        $this->artisan('leave-balances:grant')->expectsOutput('Granted: 1; failed: 0.');
        $this->assertSame(12, LeaveBalance::query()->where('employee_id', $newcomer->id)->sole()->allocated_days);
    }

    public function test_days_without_a_schedule_still_count(): void
    {
        EmployeeScheduleAssignment::query()->delete();
        $this->assertSame(7, app(WorkdayCalendarService::class)
            ->leaveDays($this->tenant, $this->employee, '2026-12-14', '2026-12-20'));
    }

    public function test_owner_configures_leave_in_the_portal(): void
    {
        $this->withoutVite();
        $settings = route('portal.leave.settings');
        $this->actingAs($this->owner, 'web')->get($settings)->assertOk()
            ->assertInertia(fn (Assert $page) => $page->component('Portal/LeaveSettings', false)
                ->has('types', 0)->has('owners', 1)->where('workflow', []));

        $tenant = $this->tenant->id;
        $web = fn () => $this->actingAs($this->owner, 'web')->from($settings);
        $web()->post(route('portal.leave.settings.types.store', $tenant), [
            'code' => 'tahunan', 'name' => 'Cuti Tahunan', 'tracks_balance' => true, 'annual_allocation_days' => 12,
        ])->assertRedirect($settings)->assertSessionHasNoErrors();
        $type = LeaveType::query()->sole();
        $web()->patch(route('portal.leave.settings.types.update', [$tenant, $type->id]), ['max_carryover_days' => 6])->assertSessionHasNoErrors();
        $web()->put(route('portal.leave.settings.workflow', $tenant), ['approver_user_ids' => [$this->owner->id]])->assertSessionHasNoErrors();
        $web()->put(route('portal.leave.settings.workflow', $tenant), ['approver_user_ids' => [$this->user->id]])->assertSessionHasErrors('form');
        $web()->post(route('portal.leave.settings.holidays.store', $tenant), ['holidays' => [['date' => '2026-12-31', 'name' => 'Akhir tahun']]])->assertSessionHasNoErrors();
        $web()->put(route('portal.employees.leave-balance', [$tenant, $this->employee->id, $type->id, 2026]), ['allocated_days' => 9])->assertSessionHasNoErrors();
        $this->assertSame(9, LeaveBalance::query()->sole()->allocated_days);
        $this->actingAs($this->owner, 'web')->get($settings)->assertInertia(fn (Assert $page) => $page
            ->where('types.0.max_carryover_days', 6)->where('workflow', [$this->owner->id])->has('holidays', 1));
        $this->actingAs($this->owner, 'web')->get(route('portal.employees.profile', [$tenant, $this->employee->id]))
            ->assertInertia(fn (Assert $page) => $page->where('leave.balances.0.available_days', 9)->has('leave.types', 1));

        $hr = User::factory()->create();
        $hr->tenants()->attach($tenant, ['role' => 'hr']);
        $this->actingAs($hr, 'web')->get($settings)->assertForbidden();
        $this->actingAs($hr, 'web')->post(route('portal.leave.settings.holidays.store', $tenant), ['holidays' => [['date' => '2026-12-30', 'name' => 'X']]])->assertForbidden();
    }

    /** @param array<string, mixed> $attributes */
    private function leaveType(array $attributes = []): LeaveType
    {
        return LeaveType::factory()->forTenant($this->tenant)->create(['tracks_balance' => true, ...$attributes]);
    }

    private function assignWeekdaySchedule(): void
    {
        $shift = AttendanceShift::factory()->forTenant($this->tenant)->create();
        $schedule = AttendanceWorkSchedule::factory()->forTenant($this->tenant)->create();
        foreach (range(1, 7) as $day) {
            DB::table('attendance_work_schedule_days')->insert([
                'tenant_id' => $this->tenant->id, 'work_schedule_id' => $schedule->id, 'day_of_week' => $day,
                'is_working_day' => $day < 6, 'shift_id' => $day < 6 ? $shift->id : null,
            ]);
        }
        EmployeeScheduleAssignment::factory()->create([
            'tenant_id' => $this->tenant->id, 'employee_id' => $this->employee->id,
            'work_schedule_id' => $schedule->id, 'effective_from' => '2025-01-15',
        ]);
    }

    private function attend(string $date, string $status, int $late = 0): void
    {
        $location = WorkLocation::factory()->forTenant($this->tenant)->create();
        $assignment = EmployeeAssignment::factory()->forEmployee($this->employee)->create([
            'work_location_id' => $location->id, 'effective_from' => $date, 'effective_to' => $date,
        ]);
        $schedule = EmployeeScheduleAssignment::query()->sole();
        AttendanceRecord::query()->forceCreate([
            'tenant_id' => $this->tenant->id, 'employee_id' => $this->employee->id, 'work_date' => $date,
            'status' => $status, 'late_minutes' => $late, 'clocked_in_at' => $date.' 02:00:00',
            'schedule_day_of_week' => Carbon::parse($date)->isoWeekday(), 'timezone' => 'Asia/Jakarta',
            'employee_assignment_id' => $assignment->id, 'work_location_id' => $location->id,
            'employee_schedule_assignment_id' => $schedule->id, 'work_schedule_id' => $schedule->work_schedule_id,
            'shift_id' => AttendanceShift::query()->sole()->id, 'shift_kind' => 'fixed',
            'location_latitude' => -6.2, 'location_longitude' => 106.8, 'geofence_radius_meters' => 100,
            'scheduled_start_at' => $date.' 02:00:00', 'scheduled_end_at' => $date.' 10:00:00', 'rule_snapshot' => [],
        ]);
    }

    /** @param list<array{date: string, name: string}> $holidays */
    private function saveHolidays(array $holidays): TestResponse
    {
        return $this->api($this->owner, 'POST', 'company-holidays', ['holidays' => $holidays]);
    }

    private function submit(LeaveType $type, string $start, string $end): TestResponse
    {
        return $this->api($this->user, 'POST', 'leave/me/requests', [
            'leave_type_id' => $type->id, 'start_date' => $start, 'end_date' => $end, 'reason' => 'Keluarga',
        ]);
    }

    /** @param array<string, mixed> $data */
    private function api(User $actor, string $method, string $path, array $data = [], ?Tenant $tenant = null): TestResponse
    {
        Sanctum::actingAs($actor);

        return $this->json($method, '/api/v1/'.$path, $data, ['X-Tenant-ID' => ($tenant ?? $this->tenant)->id]);
    }
}

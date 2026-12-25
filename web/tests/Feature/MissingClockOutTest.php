<?php

namespace Tests\Feature;

use App\Models\AttendanceEvent;
use App\Models\AttendanceLocationSetting;
use App\Models\AttendanceRecord;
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

class MissingClockOutTest extends TestCase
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

    public function test_employee_can_clock_in_the_next_day_after_forgetting_to_clock_out(): void
    {
        $worker = $this->worker();
        $this->clock($worker, 'clock-in', '2026-12-07 09:00')->assertCreated();
        $forgotten = AttendanceRecord::query()->sole();

        $this->at('2026-12-08 08:55');
        $this->today($worker)
            ->assertJsonPath('data.can_clock_in', true)
            ->assertJsonPath('data.candidate_work_date', '2026-12-08');
        $this->clock($worker, 'clock-in', '2026-12-08 08:55')->assertCreated();

        $forgotten->refresh();
        $this->assertSame('missing_clock_out', $forgotten->status);
        $this->assertNull($forgotten->clocked_out_at);
        $this->assertSame(0, $forgotten->worked_minutes);
        $this->assertSame(1, AttendanceRecord::query()->where('status', 'clocked_in')->count());
    }

    public function test_scheduler_closes_only_after_the_grace_period_and_is_idempotent(): void
    {
        $worker = $this->worker();
        $this->clock($worker, 'clock-in', '2026-12-07 09:00')->assertCreated();
        $record = AttendanceRecord::query()->sole();

        $this->at('2026-12-07 19:00');
        $this->artisan('attendance:close-overdue')->expectsOutput('Closed: 0; failed: 0.')->assertSuccessful();
        $this->today($worker)->assertJsonPath('data.can_clock_out', true);

        $this->travel(1)->seconds();
        $this->today($worker)
            ->assertJsonPath('data.can_clock_in', false)
            ->assertJsonPath('data.can_clock_out', false)
            ->assertJsonPath('data.reason', 'not_eligible');
        $this->artisan('attendance:close-overdue')->expectsOutput('Closed: 1; failed: 0.')->assertSuccessful();
        $this->artisan('attendance:close-overdue')->expectsOutput('Closed: 0; failed: 0.')->assertSuccessful();

        $this->assertSame('missing_clock_out', $record->refresh()->status);
        $event = AttendanceEvent::query()->where('event_type', 'marked_missing_clock_out')->sole();
        $this->assertSame($worker['tenant']->id, $event->tenant_id);
        $this->assertNull($event->actor_user_id);
        $this->assertSame('scheduler', $event->metadata['trigger']);
        $this->assertSame('2026-12-07T12:00:00.000000Z', $event->metadata['closure_at']);

        $this->today($worker)
            ->assertJsonPath('data.occurrence.status', 'missing_clock_out')
            ->assertJsonPath('data.can_clock_in', false);
        $this->clock($worker, 'clock-out', '2026-12-07 19:10')->assertConflict();
        $this->clock($worker, 'clock-in', '2026-12-08 09:00')->assertCreated();
    }

    public function test_an_open_overnight_shift_still_blocks_and_can_be_clocked_out(): void
    {
        $tenant = Tenant::factory()->create();
        $shift = AttendanceShift::factory()->forTenant($tenant)->create([
            'start_time' => '22:00:00', 'end_time' => '06:00:00', 'ends_next_day' => true,
        ]);
        $worker = $this->worker($tenant, $shift);
        $this->clock($worker, 'clock-in', '2026-12-07 22:00')->assertCreated();

        $this->at('2026-12-08 07:59');
        $this->artisan('attendance:close-overdue')->expectsOutput('Closed: 0; failed: 0.');
        $this->clock($worker, 'clock-out', '2026-12-08 07:59')
            ->assertOk()
            ->assertJsonPath('data.status', 'completed')
            ->assertJsonPath('data.worked_minutes', 539);
    }

    public function test_flexible_shift_closes_from_the_actual_clock_in(): void
    {
        $tenant = Tenant::factory()->create();
        $worker = $this->worker($tenant, AttendanceShift::factory()->forTenant($tenant)->flexible()->create());
        $this->clock($worker, 'clock-in', '2026-12-07 09:30')->assertCreated();

        // 8 hours of work + 1 hour unpaid break + 2 hours grace.
        $this->at('2026-12-07 20:30');
        $this->artisan('attendance:close-overdue')->expectsOutput('Closed: 0; failed: 0.');
        $this->travel(1)->seconds();
        $this->artisan('attendance:close-overdue')->expectsOutput('Closed: 1; failed: 0.');
    }

    public function test_owner_corrections_recalculate_and_keep_an_audit_trail(): void
    {
        $worker = $this->worker();
        $record = $this->forget($worker);
        $punches = AttendanceEvent::query()->where('event_type', 'clocked_in')->get()->toArray();
        $owner = $this->member($worker['tenant'], 'owner');

        $this->correct($owner, $worker['tenant'], $record, '2026-12-07T16:00:00+07:00', 'Lupa absen pulang')
            ->assertOk()
            ->assertJsonPath('data.status', 'completed')
            ->assertJsonPath('data.clocked_out_at', '2026-12-07T09:00:00.000000Z')
            ->assertJsonPath('data.departure_status', 'early')
            ->assertJsonPath('data.early_departure_minutes', 55)
            ->assertJsonPath('data.worked_minutes', 360)
            ->assertJsonPath('data.unpaid_break_minutes', 60);
        $this->travel(1)->minutes();
        $this->correct($owner, $worker['tenant'], $record, '2026-12-07T17:00:00+07:00', 'Jam sebelumnya salah')
            ->assertOk()
            ->assertJsonPath('data.departure_status', 'on_time')
            ->assertJsonPath('data.worked_minutes', 420);

        $hr = $this->member($worker['tenant'], 'hr');
        $this->corrections($hr, $worker['tenant'], $record)
            ->assertOk()
            ->assertJsonCount(3, 'data')
            ->assertJsonPath('data.0.event_type', 'marked_missing_clock_out')
            ->assertJsonPath('data.0.actor_user_id', null)
            ->assertJsonPath('data.1.before.status', 'missing_clock_out')
            ->assertJsonPath('data.1.before.clocked_out_at', null)
            ->assertJsonPath('data.1.after.worked_minutes', 360)
            ->assertJsonPath('data.2.actor_user_id', $owner->id)
            ->assertJsonPath('data.2.reason', 'Jam sebelumnya salah')
            ->assertJsonPath('data.2.before.worked_minutes', 360)
            ->assertJsonPath('data.2.after.worked_minutes', 420);
        $this->assertSame($punches, AttendanceEvent::query()->where('event_type', 'clocked_in')->get()->toArray());
        $this->assertSame(0, AttendanceEvent::query()->where('event_type', 'clocked_out')->count());

        Sanctum::actingAs($worker['user']);
        $corrected = $this->withHeaders(['X-Tenant-ID' => $worker['tenant']->id])
            ->getJson('/api/v1/attendance/me/records')->assertOk()->json('data.0.corrected_at');
        $this->assertNotNull($corrected);
    }

    public function test_correction_time_and_reason_are_validated(): void
    {
        $worker = $this->worker();
        $record = $this->forget($worker);
        $owner = $this->member($worker['tenant'], 'owner');
        $tenant = $worker['tenant'];

        foreach (['2026-12-07T09:00:00+07:00', '2026-12-07T19:00:01+07:00', '2027-01-01T09:00:00+07:00'] as $time) {
            $this->correct($owner, $tenant, $record, $time, 'Lupa absen pulang')
                ->assertUnprocessable()->assertJsonPath('code', 'INVALID_CORRECTION_TIME');
        }
        $this->correct($owner, $tenant, $record, '2026-12-07 17:00:00', 'Lupa absen pulang')
            ->assertJsonValidationErrors('clocked_out_at');
        $this->correct($owner, $tenant, $record, '2026-12-07T17:00:00+07:00', '     ')
            ->assertJsonValidationErrors('reason');
        $this->assertSame('missing_clock_out', $record->refresh()->status);
        $this->correct($owner, $tenant, $record, '2026-12-07T19:00:00+07:00', 'Lupa absen pulang')->assertOk();
    }

    public function test_open_and_normally_completed_records_cannot_be_corrected(): void
    {
        $worker = $this->worker();
        $owner = $this->member($worker['tenant'], 'owner');
        $this->clock($worker, 'clock-in', '2026-12-07 09:00')->assertCreated();
        $record = AttendanceRecord::query()->sole();

        $this->at('2026-12-07 17:30');
        $this->correct($owner, $worker['tenant'], $record, '2026-12-07T17:00:00+07:00', 'Lupa absen pulang')
            ->assertConflict()->assertJsonPath('code', 'ATTENDANCE_STILL_OPEN');
        $this->clock($worker, 'clock-out', '2026-12-07 17:30')->assertOk();
        $this->correct($owner, $worker['tenant'], $record, '2026-12-07T17:00:00+07:00', 'Lupa absen pulang')
            ->assertConflict()->assertJsonPath('code', 'ATTENDANCE_NOT_CORRECTABLE');
    }

    public function test_corrections_are_isolated_by_role_and_tenant(): void
    {
        $worker = $this->worker();
        $record = $this->forget($worker);
        $other = Tenant::factory()->create();
        $otherOwner = $this->member($other, 'owner');
        $time = '2026-12-07T17:00:00+07:00';

        $this->correct($otherOwner, $other, $record, $time, 'Lupa absen pulang')->assertNotFound();
        $this->corrections($otherOwner, $other, $record)->assertNotFound();
        $this->correct($otherOwner, $worker['tenant'], $record, $time, 'Lupa absen pulang')->assertNotFound();

        $hr = $this->member($worker['tenant'], 'hr');
        $this->correct($hr, $worker['tenant'], $record, $time, 'Lupa absen pulang')->assertForbidden();
        $this->correct($worker['user'], $worker['tenant'], $record, $time, 'Lupa absen pulang')->assertForbidden();
        $this->corrections($worker['user'], $worker['tenant'], $record)->assertForbidden();

        $this->assertSame('missing_clock_out', $record->refresh()->status);
        $this->assertSame(0, AttendanceEvent::query()->where('event_type', 'clock_out_corrected')->count());
    }

    public function test_one_unreadable_record_does_not_stop_other_tenants_from_closing(): void
    {
        $broken = $this->worker();
        $healthy = $this->worker();
        $this->clock($broken, 'clock-in', '2026-12-07 09:00')->assertCreated();
        $this->clock($healthy, 'clock-in', '2026-12-07 09:00')->assertCreated();
        DB::table('attendance_records')->where('tenant_id', $broken['tenant']->id)->update(['rule_snapshot' => '{}']);

        $this->at('2026-12-08 01:00');
        $this->artisan('attendance:close-overdue')->expectsOutput('Closed: 1; failed: 1.')->assertFailed();
        $this->assertSame('missing_clock_out', AttendanceRecord::query()
            ->where('tenant_id', $healthy['tenant']->id)->sole()->status);
    }

    private function member(Tenant $tenant, string $role): User
    {
        $user = User::factory()->create();
        $user->tenants()->attach($tenant->id, ['role' => $role]);

        return $user;
    }

    /** @param array{tenant: Tenant, user: User, employee: Employee} $worker */
    private function forget(array $worker): AttendanceRecord
    {
        $this->clock($worker, 'clock-in', '2026-12-07 09:00')->assertCreated();
        $this->at('2026-12-08 01:00');
        $this->artisan('attendance:close-overdue')->assertSuccessful();

        return AttendanceRecord::query()->where('tenant_id', $worker['tenant']->id)->sole();
    }

    private function correct(User $actor, Tenant $tenant, AttendanceRecord $record, string $time, string $reason): TestResponse
    {
        Sanctum::actingAs($actor);

        return $this->withHeaders(['X-Tenant-ID' => $tenant->id])
            ->postJson("/api/v1/attendance/records/{$record->id}/corrections", [
                'clocked_out_at' => $time,
                'reason' => $reason,
            ]);
    }

    private function corrections(User $actor, Tenant $tenant, AttendanceRecord $record): TestResponse
    {
        Sanctum::actingAs($actor);

        return $this->withHeaders(['X-Tenant-ID' => $tenant->id])
            ->getJson("/api/v1/attendance/records/{$record->id}/corrections");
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

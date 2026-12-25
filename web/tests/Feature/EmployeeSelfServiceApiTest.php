<?php

namespace Tests\Feature;

use App\Models\AttendanceCorrectionRequest;
use App\Models\AttendanceEvent;
use App\Models\AttendanceLocationSetting;
use App\Models\AttendanceRecord;
use App\Models\AttendanceShift;
use App\Models\AttendanceShiftBreak;
use App\Models\AttendanceWorkSchedule;
use App\Models\CompanyProfile;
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
use Inertia\Testing\AssertableInertia as Assert;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class EmployeeSelfServiceApiTest extends TestCase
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

    public function test_employee_request_is_approved_and_corrects_the_record(): void
    {
        $worker = $this->worker();
        $record = $this->forget($worker);
        $owner = $this->member($worker['tenant'], 'owner');

        CompanyProfile::factory()->forTenant($worker['tenant'])->create(['timezone' => 'Asia/Jakarta']);

        $id = $this->submit($worker, $record, '2026-12-07T17:00:00+07:00')->assertCreated()
            ->assertJsonPath('data.status', 'pending')
            ->assertJsonPath('data.work_date', '2026-12-07')
            ->assertJsonPath('data.proposed_clocked_out_at', '2026-12-07T10:00:00.000000Z')
            ->json('data.id');
        $this->assertSame('missing_clock_out', $record->refresh()->status);
        $this->submit($worker, $record, '2026-12-07T16:00:00+07:00')
            ->assertConflict()->assertJsonPath('code', 'CORRECTION_REQUEST_PENDING');
        $this->assertDatabaseHas('operational_notifications', [
            'recipient_user_id' => $owner->id, 'event_type' => 'attendance_correction_requested', 'subject_id' => $id,
        ]);

        $this->api($owner, $worker['tenant'], 'GET', 'attendance/correction-requests?status=pending')
            ->assertOk()->assertJsonCount(1, 'data');
        $this->decide($owner, $worker['tenant'], $id, 'approve')->assertOk()->assertJsonPath('data.status', 'approved');

        $record->refresh();
        $this->assertSame('completed', $record->status);
        $this->assertSame(420, $record->worked_minutes);
        $event = AttendanceEvent::query()->where('event_type', 'clock_out_corrected')->sole();
        $this->assertSame($owner->id, $event->actor_user_id);
        $this->assertDatabaseHas('operational_notifications', [
            'recipient_user_id' => $worker['user']->id, 'event_type' => 'attendance_correction_decided',
        ]);
        $this->decide($owner, $worker['tenant'], $id, 'approve')
            ->assertConflict()->assertJsonPath('code', 'CORRECTION_REQUEST_CLOSED');
        $this->submit($worker, $record, '2026-12-07T16:00:00+07:00')->assertConflict();
    }

    public function test_rejection_needs_a_reason_and_allows_a_new_request(): void
    {
        $worker = $this->worker();
        $record = $this->forget($worker);
        $owner = $this->member($worker['tenant'], 'owner');
        $id = $this->submit($worker, $record, '2026-12-07T17:00:00+07:00')->json('data.id');

        $this->decide($owner, $worker['tenant'], $id, 'reject')->assertJsonValidationErrors('reason');
        $this->decide($owner, $worker['tenant'], $id, 'reject', 'Jam tidak sesuai')->assertOk()
            ->assertJsonPath('data.decision_reason', 'Jam tidak sesuai');
        $this->assertSame('missing_clock_out', $record->refresh()->status);

        $second = $this->submit($worker, $record, '2026-12-07T16:00:00+07:00')->assertCreated()->json('data.id');
        $this->api($worker['user'], $worker['tenant'], 'POST', "attendance/me/correction-requests/{$second}/cancel")
            ->assertOk()->assertJsonPath('data.status', 'cancelled');
        $this->submit($worker, $record, '2026-12-07T16:30:00+07:00')->assertCreated();
        $this->api($worker['user'], $worker['tenant'], 'GET', 'attendance/me/correction-requests')
            ->assertOk()->assertJsonCount(3, 'data');

        $this->correct($owner, $worker['tenant'], $record, '2026-12-07T17:00:00+07:00', 'Dikoreksi langsung')->assertOk();
        $this->assertSame(1, AttendanceCorrectionRequest::query()->where('status', 'superseded')->count());
    }

    public function test_correction_requests_are_validated_and_isolated(): void
    {
        $worker = $this->worker();
        $record = $this->forget($worker);
        $colleague = $this->worker($worker['tenant']);
        $this->submit($worker, $record, '2026-12-07T08:00:00+07:00')
            ->assertUnprocessable()->assertJsonPath('code', 'INVALID_CORRECTION_TIME');
        $this->submit($colleague, $record, '2026-12-07T17:00:00+07:00')->assertNotFound();

        $id = $this->submit($worker, $record, '2026-12-07T17:00:00+07:00')->assertCreated()->json('data.id');
        $this->api($colleague['user'], $worker['tenant'], 'POST', "attendance/me/correction-requests/{$id}/cancel")->assertNotFound();
        $this->decide($worker['user'], $worker['tenant'], $id, 'approve')->assertForbidden();
        $this->decide($this->member($worker['tenant'], 'hr'), $worker['tenant'], $id, 'approve')->assertForbidden();
        $other = Tenant::factory()->create();
        $this->decide($this->member($other, 'owner'), $other, $id, 'approve')->assertNotFound();
        $this->assertSame('pending', AttendanceCorrectionRequest::query()->sole()->status);

        $this->api($worker['user'], $worker['tenant'], 'GET', "attendance/me/records/{$record->id}")
            ->assertOk()->assertJsonPath('data.id', $record->id);
        $this->api($colleague['user'], $worker['tenant'], 'GET', "attendance/me/records/{$record->id}")->assertNotFound();
    }

    public function test_schedule_lists_shifts_and_days_off(): void
    {
        $worker = $this->worker();
        DB::table('attendance_work_schedule_days')->where('day_of_week', 7)->update(['is_working_day' => false, 'shift_id' => null]);
        $this->at('2026-12-07 08:00');

        // 2026-12-12 is a Saturday, 2026-12-13 a Sunday.
        $this->api($worker['user'], $worker['tenant'], 'GET', 'attendance/me/schedule?from=2026-12-12&to=2026-12-13')
            ->assertOk()->assertJsonCount(2, 'data')
            ->assertJsonPath('data.0.work_date', '2026-12-12')
            ->assertJsonPath('data.0.status', 'working')
            ->assertJsonPath('data.0.shift.start_at', '2026-12-12T02:00:00Z')
            ->assertJsonPath('data.1.status', 'day_off')
            ->assertJsonPath('data.1.shift', null);
        $this->api($worker['user'], $worker['tenant'], 'GET', 'attendance/me/schedule')->assertOk()->assertJsonCount(14, 'data');
        $this->api($worker['user'], $worker['tenant'], 'GET', 'attendance/me/schedule?from=2026-11-30&to=2026-11-30')
            ->assertOk()->assertJsonPath('data.0.status', 'unscheduled');
        foreach (['from=2026-12-02&to=2026-12-01', 'from=2026-12-01&to=2027-01-01'] as $query) {
            $this->api($worker['user'], $worker['tenant'], 'GET', 'attendance/me/schedule?'.$query)->assertUnprocessable();
        }
    }

    public function test_employee_sees_own_contracts_and_only_shared_documents(): void
    {
        $this->at('2026-12-07 08:00');
        $worker = $this->worker();
        $colleague = $this->worker($worker['tenant']);
        $owner = $this->member($worker['tenant'], 'owner');
        $base = 'employees/'.$worker['employee']->id;

        $this->api($owner, $worker['tenant'], 'POST', $base.'/contracts', [
            'contract_number' => 'K-001', 'contract_type' => 'permanent', 'start_date' => '2026-12-01', 'notes' => 'Catatan internal',
        ])->assertCreated();
        $this->api($worker['user'], $worker['tenant'], 'GET', 'me/contracts')->assertOk()
            ->assertJsonPath('data.0.contract_number', 'K-001')->assertJsonMissingPath('data.0.notes');

        $document = $this->api($owner, $worker['tenant'], 'POST', $base.'/documents', [
            'document_type' => 'supporting', 'title' => 'Surat',
            'file' => UploadedFile::fake()->create('surat.pdf', 5, 'application/pdf'),
        ])->assertCreated()->assertJsonPath('data.shared_with_employee', false)->json('data.id');
        $this->api($worker['user'], $worker['tenant'], 'GET', 'me/documents')->assertOk()->assertJsonCount(0, 'data');
        $this->api($worker['user'], $worker['tenant'], 'GET', "me/documents/{$document}/download")->assertNotFound();

        $this->api($worker['user'], $worker['tenant'], 'POST', "{$base}/documents/{$document}/link")->assertForbidden();
        $managed = $this->api($owner, $worker['tenant'], 'POST', "{$base}/documents/{$document}/link")->assertOk()->json('data.url');
        $this->actingAsGuest('web');
        $this->get($managed)->assertOk()->assertDownload('surat.pdf');
        $this->get(str_replace('/'.$owner->id.'/', '/'.$worker['user']->id.'/', $managed))->assertForbidden();
        $owner->tenants()->updateExistingPivot($worker['tenant']->id, ['role' => 'hr']);
        $this->get($managed)->assertNotFound();
        $owner->tenants()->updateExistingPivot($worker['tenant']->id, ['role' => 'owner']);

        $this->api($worker['user'], $worker['tenant'], 'PUT', "{$base}/documents/{$document}/sharing", ['shared_with_employee' => true])->assertForbidden();
        $this->api($owner, $worker['tenant'], 'PUT', "{$base}/documents/{$document}/sharing", ['shared_with_employee' => true])->assertOk();
        $this->api($worker['user'], $worker['tenant'], 'GET', 'me/documents')->assertOk()->assertJsonCount(1, 'data')
            ->assertJsonMissingPath('data.0.storage_path');
        $this->api($worker['user'], $worker['tenant'], 'GET', "me/documents/{$document}/download")->assertOk();
        $this->api($colleague['user'], $worker['tenant'], 'GET', "me/documents/{$document}/download")->assertNotFound();

        $this->api($colleague['user'], $worker['tenant'], 'POST', "me/documents/{$document}/link")->assertNotFound();
        $url = $this->api($worker['user'], $worker['tenant'], 'POST', "me/documents/{$document}/link")->assertOk()->json('data.url');
        $this->actingAsGuest('web');
        $this->get($url)->assertOk()->assertDownload('surat.pdf');
        $this->get(str_replace('/'.$worker['user']->id.'/', '/'.$colleague['user']->id.'/', $url))->assertForbidden();
        $this->api($owner, $worker['tenant'], 'PUT', "{$base}/documents/{$document}/sharing", ['shared_with_employee' => false])->assertOk();
        $this->actingAsGuest('web');
        $this->get($url)->assertNotFound();
        $this->travel(3)->minutes();
        $this->get($url)->assertForbidden();
        $this->api($colleague['user'], $worker['tenant'], 'GET', 'me/contracts')->assertOk()->assertJsonCount(0, 'data');
    }

    public function test_portal_shows_records_and_decides_correction_requests(): void
    {
        $this->withoutVite();
        $worker = $this->worker();
        $record = $this->forget($worker);
        CompanyProfile::factory()->forTenant($worker['tenant'])->create(['timezone' => 'Asia/Jakarta']);
        $owner = $this->member($worker['tenant'], 'owner');
        $id = $this->submit($worker, $record, '2026-12-07T17:00:00+07:00')->json('data.id');
        $this->flushHeaders();

        $this->actingAs($owner, 'web')->get(route('portal.attendance'))->assertOk()
            ->assertInertia(fn (Assert $page) => $page->component('Portal/Attendance', false)
                ->where('to', '2026-12-08')->where('pendingCorrections', 1)
                ->has('records.data', 1)->where('records.data.0.status', 'missing_clock_out'));
        $this->actingAs($owner, 'web')->get(route('portal.attendance', ['from' => '2026-12-08', 'to' => '2026-12-08']))
            ->assertInertia(fn (Assert $page) => $page->has('records.data', 0));
        $url = route('portal.attendance.corrections.decide', [$worker['tenant']->id, $id]);
        $hr = $this->member($worker['tenant'], 'hr');
        $this->actingAs($hr, 'web')->get(route('portal.attendance.corrections'))->assertOk()
            ->assertInertia(fn (Assert $page) => $page->where('requests.data.0.decision_url', null));
        $this->actingAs($hr, 'web')->post($url, ['decision' => 'approve'])->assertForbidden();
        $this->actingAs($owner, 'web')->get(route('portal.attendance.corrections'))
            ->assertInertia(fn (Assert $page) => $page->where('requests.data.0.decision_url', $url));
        $this->actingAs($owner, 'web')->post($url, ['decision' => 'approve'])->assertRedirect()->assertSessionHasNoErrors();
        $this->assertSame('completed', $record->refresh()->status);
        $this->actingAs($owner, 'web')->post($url, ['decision' => 'approve'])->assertSessionHasErrors('decision');
    }

    /** @param array<string, mixed> $data */
    private function api(User $actor, Tenant $tenant, string $method, string $path, array $data = []): TestResponse
    {
        Sanctum::actingAs($actor);

        return $this->withHeaders(['X-Tenant-ID' => $tenant->id, 'Accept' => 'application/json'])
            ->call($method, '/api/v1/'.$path, $data, [], array_filter($data, fn ($value) => $value instanceof UploadedFile), $this->transformHeadersToServerVars(['Accept' => 'application/json', 'X-Tenant-ID' => $tenant->id]));
    }

    /** @param array{tenant: Tenant, user: User, employee: Employee} $worker */
    private function submit(array $worker, AttendanceRecord $record, string $time): TestResponse
    {
        return $this->api($worker['user'], $worker['tenant'], 'POST', "attendance/me/records/{$record->id}/correction-requests", [
            'clocked_out_at' => $time, 'reason' => 'Lupa absen pulang',
        ]);
    }

    private function decide(User $actor, Tenant $tenant, string $id, string $decision, ?string $reason = null): TestResponse
    {
        return $this->api($actor, $tenant, 'POST', "attendance/correction-requests/{$id}/decision", array_filter(['decision' => $decision, 'reason' => $reason]));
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
}

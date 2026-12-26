<?php

namespace Tests\Feature;

use App\Models\CompanyProfile;
use App\Models\Employee;
use App\Models\EmployeeUserLink;
use App\Models\OvertimeRequest;
use App\Models\Tenant;
use App\Models\User;
use App\Services\Overtime\OvertimeService;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Inertia\Testing\AssertableInertia as Assert;
use Tests\TestCase;

class PortalOvertimeTest extends TestCase
{
    use RefreshDatabase;

    private Tenant $tenant;

    private User $owner;

    private User $employeeUser;

    protected function setUp(): void
    {
        parent::setUp();
        $this->withoutVite();
        $this->tenant = Tenant::factory()->create();
        CompanyProfile::factory()->create(['tenant_id' => $this->tenant->id, 'timezone' => 'Asia/Jakarta']);
        $this->owner = $this->member('owner');
        $employee = Employee::factory()->forTenant($this->tenant)->create([
            'first_name' => 'Ayu', 'last_name' => 'Contoh', 'employee_number' => 'EMP-001',
        ]);
        $this->employeeUser = User::factory()->create();
        EmployeeUserLink::factory()->create([
            'tenant_id' => $this->tenant->id,
            'employee_id' => $employee->id,
            'user_id' => $this->employeeUser->id,
        ]);
        app(OvertimeService::class)->replaceWorkflow($this->tenant, $this->owner, [$this->owner->id]);
    }

    public function test_overtime_submitted_through_the_mobile_api_appears_in_the_portal_and_the_decision_returns_to_the_employee(): void
    {
        $id = $this->submitOvertime();

        $this->actingAs($this->owner, 'web')->get(route('portal.overtime'))
            ->assertOk()
            ->assertHeader('Cache-Control', 'no-store, private')
            ->assertInertia(fn (Assert $page) => $page
                ->component('Portal/Overtime', false)
                ->where('timezone', 'Asia/Jakarta')
                ->where('missingSetup', [])
                ->where('counts.pending', 1)
                ->has('requests.data', 1)
                ->where('requests.data.0.id', $id)
                ->where('requests.data.0.employee_name', 'Ayu Contoh')
                ->where('requests.data.0.source', 'employee')
                ->where('requests.data.0.start_at', '2027-01-04T10:00:00+00:00')
                ->where('requests.data.0.end_at', '2027-01-04T12:30:00+00:00')
                ->where('requests.data.0.decision_url', route('portal.overtime.decide', [$this->tenant->id, $id])));

        $this->actingAs($this->owner, 'web')
            ->from(route('portal.overtime'))
            ->post(route('portal.overtime.decide', [$this->tenant->id, $id]), ['decision' => 'reject', 'reason' => 'Tidak mendesak'])
            ->assertRedirect(route('portal.overtime'))
            ->assertSessionHasNoErrors();

        $this->actingAs($this->employeeUser, 'sanctum')
            ->getJson('/api/v1/overtime/me/requests', ['X-Tenant-ID' => $this->tenant->id])
            ->assertOk()
            ->assertJsonPath('data.0.status', 'rejected')
            ->assertJsonPath('data.0.approval_steps.0.decision_reason', 'Tidak mendesak');
    }

    public function test_only_the_current_approver_can_decide_and_only_once(): void
    {
        $id = $this->submitOvertime();
        $url = route('portal.overtime.decide', [$this->tenant->id, $id]);

        $this->actingAs($this->member('owner'), 'web')->post($url, ['decision' => 'approve'])->assertSessionHasErrors('decision');
        $this->actingAs($this->member('hr'), 'web')->post($url, ['decision' => 'approve'])->assertForbidden();
        $this->assertSame('pending', OvertimeRequest::query()->findOrFail($id)->status);

        $this->actingAs($this->owner, 'web')->post($url, ['decision' => 'approve'])->assertSessionHasNoErrors();
        $this->actingAs($this->owner, 'web')->post($url, ['decision' => 'approve'])->assertSessionHasErrors('decision');
        $this->assertSame('approved', OvertimeRequest::query()->findOrFail($id)->status);
    }

    public function test_hr_can_view_but_employees_and_other_companies_cannot(): void
    {
        $id = $this->submitOvertime();
        $otherTenant = Tenant::factory()->create();
        $outsider = $this->member('owner', $otherTenant);

        $this->actingAs($this->member('hr'), 'web')->get(route('portal.overtime', ['search' => 'EMP-001', 'status' => 'pending']))
            ->assertInertia(fn (Assert $page) => $page
                ->component('Portal/Overtime', false)
                ->where('canDecide', false)
                ->has('requests.data', 1)
                ->where('requests.data.0.decision_url', null));
        $this->actingAs($this->employeeUser, 'web')->get(route('portal.overtime'))->assertForbidden();
        $this->actingAs($outsider, 'web')->get(route('portal.overtime', ['tenant' => $this->tenant->id]))->assertNotFound();
        $this->actingAs($outsider, 'web')->get(route('portal.overtime'))
            ->assertInertia(fn (Assert $page) => $page
                ->component('Portal/Overtime', false)
                ->has('requests.data', 0)
                ->where('timezone', 'UTC')
                ->where('missingSetup', ['alur persetujuan lembur']));
        $this->actingAs($outsider, 'web')->post(route('portal.overtime.decide', [$otherTenant->id, $id]), ['decision' => 'approve'])
            ->assertNotFound();
        $this->assertSame('pending', OvertimeRequest::query()->findOrFail($id)->status);
    }

    public function test_an_owner_can_hand_a_pending_request_to_another_owner(): void
    {
        $id = $this->submitOvertime();
        $other = $this->member('owner');
        $url = route('portal.overtime.reassign', [$this->tenant->id, $id, 1]);
        $payload = ['expected_approver_user_id' => $this->owner->id, 'approver_user_id' => $other->id];

        $this->actingAs($other, 'web')->get(route('portal.overtime'))
            ->assertInertia(fn (Assert $page) => $page
                ->component('Portal/Overtime', false)
                ->has('owners', 2)
                ->where('requests.data.0.decision_url', null)
                ->where('requests.data.0.current_approver_id', $this->owner->id)
                ->where('requests.data.0.reassign_url', $url));
        $hr = $this->member('hr');
        $this->actingAs($hr, 'web')->get(route('portal.overtime'))
            ->assertInertia(fn (Assert $page) => $page
                ->component('Portal/Overtime', false)
                ->where('owners', [])->where('requests.data.0.reassign_url', null));
        $this->actingAs($hr, 'web')->post($url, $payload)->assertForbidden();
        $this->actingAs($other, 'web')->post($url, [...$payload, 'approver_user_id' => $hr->id])
            ->assertSessionHasErrors(['approver_user_id' => 'Pilih owner aktif dengan email terverifikasi.']);

        $this->actingAs($other, 'web')->post($url, $payload)->assertSessionHasNoErrors();
        $this->actingAs($other, 'web')->post($url, $payload)->assertSessionHasErrors('approver_user_id');
        $this->actingAs($other, 'web')->post(route('portal.overtime.decide', [$this->tenant->id, $id]), ['decision' => 'approve'])
            ->assertSessionHasNoErrors();
    }

    private function submitOvertime(): string
    {
        return $this->actingAs($this->employeeUser, 'sanctum')
            ->postJson('/api/v1/overtime/me/requests', [
                'planned_start_at' => '2027-01-04T17:00:00+07:00',
                'planned_end_at' => '2027-01-04T19:30:00+07:00',
                'reason' => 'Tutup buku',
            ], ['X-Tenant-ID' => $this->tenant->id])
            ->assertCreated()
            ->json('data.id');
    }

    private function member(string $role, ?Tenant $tenant = null): User
    {
        $user = User::factory()->create();
        $user->tenants()->attach(($tenant ?? $this->tenant)->id, ['role' => $role]);

        return $user;
    }
}

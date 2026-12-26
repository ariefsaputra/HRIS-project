<?php

namespace Tests\Feature;

use App\Models\Employee;
use App\Models\EmployeeUserLink;
use App\Models\LeaveRequest;
use App\Models\LeaveType;
use App\Models\Tenant;
use App\Models\User;
use App\Services\Leave\LeaveWorkflowService;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Inertia\Testing\AssertableInertia as Assert;
use Tests\TestCase;

class PortalLeaveTest extends TestCase
{
    use RefreshDatabase;

    private Tenant $tenant;

    private User $owner;

    private User $employeeUser;

    private Employee $employee;

    private LeaveType $leaveType;

    protected function setUp(): void
    {
        parent::setUp();
        $this->withoutVite();
        $this->tenant = Tenant::factory()->create();
        $this->owner = $this->member('owner');
        $this->employee = Employee::factory()->forTenant($this->tenant)->create([
            'first_name' => 'Ayu', 'last_name' => 'Contoh', 'employee_number' => 'EMP-001',
        ]);
        $this->employeeUser = User::factory()->create();
        EmployeeUserLink::factory()->create([
            'tenant_id' => $this->tenant->id,
            'employee_id' => $this->employee->id,
            'user_id' => $this->employeeUser->id,
        ]);
        $this->leaveType = LeaveType::factory()->forTenant($this->tenant)->create(['name' => 'Cuti Tahunan']);
        app(LeaveWorkflowService::class)->replaceWorkflow($this->tenant, $this->owner, [$this->owner->id]);
    }

    public function test_leave_submitted_through_the_mobile_api_appears_in_the_portal_and_the_decision_returns_to_the_employee(): void
    {
        $id = $this->submitLeave();

        $this->actingAs($this->owner, 'web')->get(route('portal.leave'))
            ->assertOk()
            ->assertHeader('Cache-Control', 'no-store, private')
            ->assertInertia(fn (Assert $page) => $page
                ->component('Portal/Leave', false)
                ->where('selectedTenantId', $this->tenant->id)
                ->where('canDecide', true)
                ->where('missingSetup', [])
                ->where('counts.pending', 1)
                ->has('requests.data', 1)
                ->where('requests.data.0.id', $id)
                ->where('requests.data.0.employee_name', 'Ayu Contoh')
                ->where('requests.data.0.type', 'Cuti Tahunan')
                ->where('requests.data.0.start_date', '2027-01-04')
                ->where('requests.data.0.end_date', '2027-01-06')
                ->where('requests.data.0.days', 3)
                ->where('requests.data.0.reason', 'Acara keluarga')
                ->where('requests.data.0.decision_url', route('portal.leave.decide', [$this->tenant->id, $id])));

        $this->actingAs($this->owner, 'web')
            ->from(route('portal.leave'))
            ->post(route('portal.leave.decide', [$this->tenant->id, $id]), ['decision' => 'approve'])
            ->assertRedirect(route('portal.leave'))
            ->assertSessionHasNoErrors();

        $this->actingAs($this->employeeUser, 'sanctum')
            ->getJson('/api/v1/leave/me/requests', ['X-Tenant-ID' => $this->tenant->id])
            ->assertOk()
            ->assertJsonPath('data.0.id', $id)
            ->assertJsonPath('data.0.status', 'approved');
    }

    public function test_rejection_requires_a_reason_which_the_employee_can_read(): void
    {
        $id = $this->submitLeave();
        $url = route('portal.leave.decide', [$this->tenant->id, $id]);

        $this->actingAs($this->owner, 'web')->post($url, ['decision' => 'reject', 'reason' => '   '])
            ->assertSessionHasErrors('reason');
        $this->assertSame('pending', LeaveRequest::query()->findOrFail($id)->status);

        $this->actingAs($this->owner, 'web')->post($url, ['decision' => 'reject', 'reason' => 'Jadwal penuh'])
            ->assertSessionHasNoErrors();

        $this->actingAs($this->employeeUser, 'sanctum')
            ->getJson('/api/v1/leave/me/requests', ['X-Tenant-ID' => $this->tenant->id])
            ->assertJsonPath('data.0.status', 'rejected')
            ->assertJsonPath('data.0.approval_steps.0.decision_reason', 'Jadwal penuh');
    }

    public function test_only_the_current_approver_can_decide_and_a_second_decision_is_refused(): void
    {
        $id = $this->submitLeave();
        $url = route('portal.leave.decide', [$this->tenant->id, $id]);
        $otherOwner = $this->member('owner');

        $this->actingAs($otherOwner, 'web')->get(route('portal.leave'))
            ->assertInertia(fn (Assert $page) => $page
                ->component('Portal/Leave', false)
                ->where('requests.data.0.decision_url', null));
        $this->actingAs($otherOwner, 'web')->post($url, ['decision' => 'approve'])->assertSessionHasErrors('decision');
        $this->assertSame('pending', LeaveRequest::query()->findOrFail($id)->status);

        $this->actingAs($this->owner, 'web')->post($url, ['decision' => 'approve'])->assertSessionHasNoErrors();
        $this->actingAs($this->owner, 'web')->post($url, ['decision' => 'reject', 'reason' => 'Terlambat'])
            ->assertSessionHasErrors('decision');
        $this->assertSame('approved', LeaveRequest::query()->findOrFail($id)->status);
    }

    public function test_hr_can_view_but_not_decide_and_employees_cannot_open_the_page(): void
    {
        $id = $this->submitLeave();
        $hr = $this->member('hr');

        $this->actingAs($hr, 'web')->get(route('portal.leave'))
            ->assertInertia(fn (Assert $page) => $page
                ->component('Portal/Leave', false)
                ->where('canDecide', false)
                ->has('requests.data', 1)
                ->where('requests.data.0.decision_url', null));
        $this->actingAs($hr, 'web')->post(route('portal.leave.decide', [$this->tenant->id, $id]), ['decision' => 'approve'])
            ->assertForbidden();
        $this->actingAs($this->employeeUser, 'web')->get(route('portal.leave'))->assertForbidden();
        $this->assertSame('pending', LeaveRequest::query()->findOrFail($id)->status);
    }

    public function test_another_company_cannot_view_or_decide_a_request(): void
    {
        $id = $this->submitLeave();
        $otherTenant = Tenant::factory()->create();
        $outsider = $this->member('owner', $otherTenant);

        $this->actingAs($outsider, 'web')->get(route('portal.leave', ['tenant' => $this->tenant->id]))->assertNotFound();
        $this->actingAs($outsider, 'web')->get(route('portal.leave'))
            ->assertInertia(fn (Assert $page) => $page
                ->component('Portal/Leave', false)
                ->has('requests.data', 0)
                ->where('missingSetup', ['jenis cuti', 'alur persetujuan cuti']));
        $this->actingAs($outsider, 'web')->post(route('portal.leave.decide', [$this->tenant->id, $id]), ['decision' => 'approve'])
            ->assertNotFound();
        $this->actingAs($outsider, 'web')->post(route('portal.leave.decide', [$otherTenant->id, $id]), ['decision' => 'approve'])
            ->assertNotFound();
        $this->assertSame('pending', LeaveRequest::query()->findOrFail($id)->status);
    }

    public function test_requests_can_be_filtered_by_status_and_employee(): void
    {
        $this->submitLeave();

        foreach ([
            [['status' => 'pending'], 1],
            [['status' => 'approved'], 0],
            [['search' => 'EMP-001'], 1],
            [['search' => 'Budi'], 0],
        ] as [$query, $expected]) {
            $this->actingAs($this->owner, 'web')->get(route('portal.leave', $query))
                ->assertInertia(fn (Assert $page) => $page
                    ->component('Portal/Leave', false)
                    ->has('requests.data', $expected)
                    ->where('counts.pending', 1));
        }
        $this->actingAs($this->owner, 'web')->get(route('portal.leave', ['status' => 'unknown']))
            ->assertSessionHasErrors('status');
    }

    public function test_an_owner_can_hand_a_pending_request_to_another_owner(): void
    {
        $id = $this->submitLeave();
        $other = $this->member('owner');
        $url = route('portal.leave.reassign', [$this->tenant->id, $id, 1]);
        $payload = ['expected_approver_user_id' => $this->owner->id, 'approver_user_id' => $other->id];

        $this->actingAs($other, 'web')->get(route('portal.leave'))
            ->assertInertia(fn (Assert $page) => $page
                ->component('Portal/Leave', false)
                ->has('owners', 2)
                ->where('requests.data.0.decision_url', null)
                ->where('requests.data.0.current_approver_id', $this->owner->id)
                ->where('requests.data.0.reassign_url', $url));
        $hr = $this->member('hr');
        $this->actingAs($hr, 'web')->get(route('portal.leave'))
            ->assertInertia(fn (Assert $page) => $page
                ->component('Portal/Leave', false)
                ->where('owners', [])->where('requests.data.0.reassign_url', null));
        $this->actingAs($hr, 'web')->post($url, $payload)->assertForbidden();
        $this->actingAs($other, 'web')->post($url, [...$payload, 'approver_user_id' => $hr->id])
            ->assertSessionHasErrors(['approver_user_id' => 'Pilih owner aktif dengan email terverifikasi.']);

        $this->actingAs($other, 'web')->post($url, $payload)->assertSessionHasNoErrors();
        $this->actingAs($other, 'web')->post($url, $payload)->assertSessionHasErrors('approver_user_id');
        $this->actingAs($other, 'web')->post(route('portal.leave.decide', [$this->tenant->id, $id]), ['decision' => 'approve'])
            ->assertSessionHasNoErrors();
    }

    private function submitLeave(): string
    {
        return $this->actingAs($this->employeeUser, 'sanctum')
            ->postJson('/api/v1/leave/me/requests', [
                'leave_type_id' => $this->leaveType->id,
                'start_date' => '2027-01-04',
                'end_date' => '2027-01-06',
                'reason' => 'Acara keluarga',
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

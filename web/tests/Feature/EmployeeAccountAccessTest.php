<?php

namespace Tests\Feature;

use App\Models\Employee;
use App\Models\EmployeeUserLink;
use App\Models\Tenant;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Inertia\Testing\AssertableInertia;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class EmployeeAccountAccessTest extends TestCase
{
    use RefreshDatabase;

    public function test_owner_suspends_and_restores_access_to_this_company_only(): void
    {
        [$tenant, $owner, $user, $employee] = $this->fixture();
        $other = Tenant::factory()->create();
        $user->tenants()->attach($other, ['role' => 'employee']);
        $path = "/api/v1/employees/{$employee->id}/account";

        $this->asUser($user, $tenant)->getJson('/api/v1/attendance/me/profile')->assertOk();
        $this->asUser($owner, $tenant)->getJson($path)->assertOk()->assertJsonPath('data.status', 'active');
        $this->postJson("{$path}/suspend", [])->assertUnprocessable();
        $this->postJson("{$path}/suspend", ['reason' => 'Ponsel hilang'])->assertOk()->assertJsonPath('data.status', 'suspended');
        $this->postJson("{$path}/suspend", ['reason' => 'Ponsel hilang'])->assertConflict()->assertJsonPath('code', 'ACCOUNT_ALREADY_SUSPENDED');
        $this->assertDatabaseHas('employee_invitation_events', [
            'employee_id' => $employee->id, 'event_type' => 'account_suspended', 'actor_user_id' => $owner->id,
        ]);

        $this->asUser($user, $tenant)->getJson('/api/v1/attendance/me/profile')->assertNotFound();
        $this->getJson('/api/v1/tenants')->assertOk()->assertJsonCount(1, 'data')->assertJsonPath('data.0.id', $other->id);

        $this->asUser($owner, $tenant)->postJson("{$path}/restore")->assertOk()->assertJsonPath('data.status', 'active');
        $this->postJson("{$path}/restore")->assertConflict()->assertJsonPath('code', 'ACCOUNT_NOT_SUSPENDED');
        $this->asUser($user, $tenant)->getJson('/api/v1/attendance/me/profile')->assertOk();
    }

    public function test_hr_employees_and_other_companies_cannot_change_access(): void
    {
        [$tenant, , $user, $employee] = $this->fixture();
        [$otherTenant, $otherOwner] = $this->fixture();
        $hr = User::factory()->create();
        $hr->tenants()->attach($tenant, ['role' => 'hr']);
        $path = "/api/v1/employees/{$employee->id}/account";

        foreach ([$hr, $user] as $actor) {
            $this->asUser($actor, $tenant)->postJson("{$path}/suspend", ['reason' => 'Tidak boleh'])->assertForbidden();
        }
        $this->asUser($otherOwner, $otherTenant)->getJson($path)->assertNotFound();
        $this->postJson("{$path}/suspend", ['reason' => 'Tidak boleh'])->assertNotFound();
    }

    public function test_employee_without_an_account_is_reported(): void
    {
        [$tenant, $owner] = $this->fixture();
        $employee = Employee::factory()->forTenant($tenant)->create();
        $path = "/api/v1/employees/{$employee->id}/account";

        $this->asUser($owner, $tenant)->getJson($path)->assertOk()->assertJsonPath('data.status', 'none');
        $this->postJson("{$path}/suspend", ['reason' => 'Belum punya akun'])->assertNotFound()->assertJsonPath('code', 'EMPLOYEE_NOT_LINKED');
    }

    public function test_owner_switches_access_from_the_portal_profile(): void
    {
        $this->withoutVite();
        [$tenant, $owner, , $employee] = $this->fixture();
        $profile = "/portal/karyawan/{$tenant->id}/{$employee->id}/profil";
        $account = "/portal/karyawan/{$tenant->id}/{$employee->id}/akun";

        $this->actingAs($owner)->post("{$account}/nonaktifkan", ['reason' => ''])->assertSessionHasErrors('reason');
        $this->post("{$account}/nonaktifkan", ['reason' => 'Ponsel hilang'])->assertRedirect($profile)->assertSessionHasNoErrors();
        $this->get($profile)->assertInertia(fn (AssertableInertia $page) => $page
            ->where('account.status', 'suspended')->where('account.suspend_url', null)->whereType('account.restore_url', 'string'));
        $this->post("{$account}/nonaktifkan", ['reason' => 'Ponsel hilang'])->assertSessionHasErrors('account');
        $this->post("{$account}/aktifkan")->assertRedirect($profile);
        $this->get($profile)->assertInertia(fn (AssertableInertia $page) => $page->where('account.status', 'active'));
    }

    /** @return array{Tenant, User, User, Employee} */
    private function fixture(): array
    {
        $tenant = Tenant::factory()->create();
        [$owner, $user] = User::factory()->count(2)->create()->all();
        $owner->tenants()->attach($tenant, ['role' => 'owner']);
        $user->tenants()->attach($tenant, ['role' => 'employee']);
        $employee = Employee::factory()->forTenant($tenant)->create();
        EmployeeUserLink::factory()->create([
            'tenant_id' => $tenant->id, 'employee_id' => $employee->id, 'user_id' => $user->id,
            'created_by_user_id' => $owner->id, 'effective_from' => now()->subDay()->toDateString(),
        ]);

        return [$tenant, $owner, $user, $employee];
    }

    private function asUser(User $user, Tenant $tenant): static
    {
        Sanctum::actingAs($user);

        return $this->withHeader('X-Tenant-ID', $tenant->id);
    }
}

<?php

namespace Tests\Feature;

use App\Models\AttendanceWorkSchedule;
use App\Models\Employee;
use App\Models\Tenant;
use App\Models\User;
use App\Models\WorkLocation;
use App\Services\HrCore\CompanySetupService;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Inertia\Testing\AssertableInertia as Assert;
use Tests\TestCase;

class PortalCompanySetupTest extends TestCase
{
    use RefreshDatabase;

    public function test_owner_completes_every_step_from_the_wizard(): void
    {
        [$tenant, $owner] = $this->member('owner');
        $tenant->companyProfile()->create(['company_status' => 'active', 'timezone' => 'UTC']);
        $page = "/portal/kelengkapan?tenant={$tenant->id}";
        $this->actingAs($owner)->from($page);
        $this->assertProgress($tenant, 0);

        $this->put("/portal/organisasi/{$tenant->id}/perusahaan", ['company_name' => 'PT Maju', 'address' => 'Jl. Contoh 1', 'email' => 'kantor@example.test', 'phone' => '021', 'timezone' => 'Asia/Jakarta'])
            ->assertSessionHasNoErrors()->assertRedirect($page);
        $this->assertProgress($tenant, 4);
        $this->post("/portal/organisasi/{$tenant->id}/departemen", ['code' => 'OPS', 'name' => 'Operasional'])->assertSessionHasNoErrors();
        $this->post("/portal/organisasi/{$tenant->id}/jabatan", ['code' => 'STF', 'name' => 'Staf'])->assertSessionHasNoErrors();
        $this->assertProgress($tenant, 6);

        $settings = "/portal/pengaturan/{$tenant->id}";
        $this->post("{$settings}/lokasi-kerja", ['code' => 'HO', 'name' => 'Kantor', 'latitude' => -6.2, 'longitude' => 106.8, 'geofence_radius_meters' => 100, 'timezone' => 'Asia/Jakarta'])
            ->assertSessionHasNoErrors()->assertRedirect($page);
        $this->post("{$settings}/jadwal-kerja", ['name' => 'Kantor', 'working_days' => [1, 2, 3, 4, 5], 'start_time' => '08:00', 'end_time' => '17:00', 'late_grace_minutes' => 0, 'early_departure_grace_minutes' => 0])
            ->assertSessionHasNoErrors()->assertRedirect($page);
        $this->assertProgress($tenant, 8);
        $this->post("{$settings}/absensi-default", ['work_location_id' => WorkLocation::query()->sole()->id, 'work_schedule_id' => AttendanceWorkSchedule::query()->sole()->id])
            ->assertSessionHasNoErrors()->assertRedirect($page);
        $this->assertProgress($tenant, 9);

        $this->post("/portal/cuti/pengaturan/{$tenant->id}/jenis", ['code' => 'CT', 'name' => 'Cuti Tahunan'])->assertSessionHasNoErrors();
        $this->put("/portal/cuti/pengaturan/{$tenant->id}/persetujuan", ['approver_user_ids' => [$owner->id]])->assertSessionHasNoErrors();
        $this->put("/portal/lembur/{$tenant->id}/persetujuan", ['approver_user_ids' => [$owner->id]])->assertSessionHasNoErrors();
        $this->assertProgress($tenant, 12);
        $this->get('/portal/dashboard')->assertInertia(fn (Assert $view) => $view
            ->has('incompleteSetups', 1)->where('incompleteSetups.0.percentage', 92)->where('incompleteSetups.0.missing', 1));

        Employee::factory()->forTenant($tenant)->create(['status' => 'active']);
        $this->get($page)->assertInertia(fn (Assert $view) => $view->component('Portal/CompanySetup')
            ->where('setup.progress.percentage', 100)->where('setup.employeeCount', 1)
            ->where('setup.progress.steps.4.items.1', ['key' => 'payroll_workdays', 'required' => false, 'done' => false]));
        $this->get('/portal/dashboard')->assertInertia(fn (Assert $view) => $view->has('incompleteSetups', 0));
    }

    public function test_unusable_records_and_other_companies_do_not_count(): void
    {
        [$tenant] = $this->member('owner');
        [$other] = $this->member('owner');
        $tenant->departments()->create(['code' => 'A', 'name' => 'A', 'is_active' => false]);
        WorkLocation::factory()->forTenant($tenant)->create(['latitude' => -6.2, 'longitude' => 106.8, 'geofence_radius_meters' => 100]);
        Employee::factory()->forTenant($tenant)->create(['status' => 'resigned']);
        $other->departments()->create(['code' => 'B', 'name' => 'B', 'is_active' => true]);
        Employee::factory()->forTenant($other)->create(['status' => 'active']);

        $this->assertProgress($tenant, 0);
        $this->assertProgress($other, 2);
    }

    public function test_only_owners_can_open_the_wizard(): void
    {
        [$tenant, $owner] = $this->member('owner');
        [$other, $stranger] = $this->member('owner');
        $hr = User::factory()->create();
        $hr->tenants()->attach($tenant, ['role' => 'hr']);
        $page = "/portal/kelengkapan?tenant={$tenant->id}";

        $this->get($page)->assertRedirect('/portal');
        $this->actingAs($hr)->get($page)->assertForbidden();
        $this->get('/portal/dashboard')->assertInertia(fn (Assert $view) => $view->has('incompleteSetups', 0));
        $this->get("/portal/pengaturan?tenant={$tenant->id}")->assertInertia(fn (Assert $view) => $view->where('setupUrl', null)->where('defaultUrl', null));
        $this->actingAs($stranger)->get($page)->assertNotFound();

        $owner->tenants()->attach($other, ['role' => 'hr']);
        $this->actingAs($owner)->get('/portal/kelengkapan')->assertInertia(fn (Assert $view) => $view
            ->has('tenants', 1)->where('tenants.0.id', $tenant->id)->where('selectedTenantId', null)->where('setup', null));
        $this->get("/portal/kelengkapan?tenant={$other->id}")->assertForbidden();
    }

    private function assertProgress(Tenant $tenant, int $completed): void
    {
        $progress = app(CompanySetupService::class)->progress($tenant->fresh());
        $this->assertSame([$completed, 13, intdiv($completed * 100, 13)], [$progress['completed'], $progress['total'], $progress['percentage']]);
    }

    /** @return array{0: Tenant, 1: User} */
    private function member(string $role): array
    {
        $tenant = Tenant::factory()->create();
        $user = User::factory()->create();
        $user->tenants()->attach($tenant, ['role' => $role]);

        return [$tenant, $user];
    }
}

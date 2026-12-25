<?php

namespace Tests\Feature;

use App\Models\AttendanceRecord;
use App\Models\AttendanceWorkSchedule;
use App\Models\CompanyHoliday;
use App\Models\CompanyProfile;
use App\Models\Department;
use App\Models\Employee;
use App\Models\EmployeeDocument;
use App\Models\EmployeeSalary;
use App\Models\EmployeeScheduleAssignment;
use App\Models\Payslip;
use App\Models\Tenant;
use App\Models\User;
use App\Models\WorkLocation;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Inertia\Testing\AssertableInertia as Assert;
use Tests\TestCase;

class PortalAdministrationTest extends TestCase
{
    use RefreshDatabase;

    private Tenant $tenant;

    private User $owner;

    private Employee $employee;

    private AttendanceWorkSchedule $schedule;

    protected function setUp(): void
    {
        parent::setUp();

        $this->travelTo('2026-12-10 05:00:00');
        $this->tenant = Tenant::factory()->create();
        CompanyProfile::factory()->forTenant($this->tenant)->create(['timezone' => 'Asia/Jakarta']);
        $this->owner = $this->member('owner');
        $this->employee = Employee::factory()->forTenant($this->tenant)->create([
            'employee_number' => 'EMP-7', 'display_name' => 'Contoh Karyawan', 'join_date' => '2024-06-01', 'status' => 'active',
        ]);
        $this->schedule = AttendanceWorkSchedule::factory()->forTenant($this->tenant)->create();
        EmployeeScheduleAssignment::factory()->create([
            'tenant_id' => $this->tenant->id, 'employee_id' => $this->employee->id, 'work_schedule_id' => $this->schedule->id,
            'effective_from' => '2024-06-01', 'created_by_user_id' => $this->owner->id,
        ]);
    }

    public function test_owner_prepares_calculates_and_publishes_a_payslip(): void
    {
        $this->actingAs($this->owner);
        $draft = ['employee_id' => $this->employee->id, 'period' => '2026-11', 'allowances' => [], 'deductions' => []];

        $this->post($this->payroll('slip'), $draft)->assertSessionHasErrors(['period' => 'Gaji pokok belum dicatat untuk awal periode ini. Isi di profil karyawan.']);
        $this->post($this->payroll("karyawan/{$this->employee->id}/gaji"), ['effective_date' => '2024-06-01', 'monthly_amount' => '10000000'])->assertSessionHasNoErrors();
        $this->post($this->payroll('slip'), $draft)->assertSessionHasErrors(['period' => 'Hari kerja penggajian untuk jadwal karyawan ini belum diatur. Isi di Pengaturan Penggajian.']);
        $this->post($this->payroll("hari-kerja/{$this->schedule->id}"), [
            'effective_date' => '2024-06-01',
            'days' => array_map(fn (int $day): array => ['day_of_week' => $day, 'is_working_day' => $day <= 5], range(1, 7)),
        ])->assertSessionHasNoErrors();
        $this->post($this->payroll('pengaturan'), [
            'effective_month' => '2026-01', 'overtime_enabled' => true, 'bpjs_enabled' => true, 'income_tax_enabled' => false,
            'jkk_rate' => '0.24', 'pension_wage_cap' => '11086300', 'health_wage_cap' => '12000000', 'health_wage_floor' => null,
        ])->assertSessionHasNoErrors();
        $this->post($this->payroll('slip'), $draft)->assertSessionHasErrors(['employee_id' => 'Isi status pajak dan BPJS di profil karyawan lebih dulu.']);
        $this->put($this->payroll("karyawan/{$this->employee->id}/profil"), [
            'ptkp_status' => 'TK/0', 'bpjs_employment' => true, 'bpjs_pension' => true, 'bpjs_health' => true,
        ])->assertSessionHasNoErrors();

        $this->post($this->payroll('slip'), $draft)->assertSessionHasNoErrors();
        $payslip = Payslip::query()->sole();
        $url = $this->payroll("slip/{$payslip->id}");
        $this->post($this->payroll('slip'), $draft)->assertSessionHasErrors(['form' => 'Karyawan ini sudah memiliki slip untuk periode tersebut.']);
        $this->get($url)->assertOk()->assertHeader('Cache-Control', 'no-store, private')->assertInertia(fn (Assert $page) => $page
            ->component('Portal/Payslip')->where('payslip.net_amount', '9600000.00')->where('pdfUrl', null)->has('publishUrl'));

        $this->put($url, ['expected_version' => 1, 'allowances' => [['name' => 'Makan', 'amount' => '500000', 'is_fixed' => false]], 'deductions' => []])->assertSessionHasNoErrors();
        $this->post("{$url}/terbitkan", ['expected_version' => 1])->assertSessionHasErrors('form');
        $this->post("{$url}/terbitkan", ['expected_version' => 2])->assertSessionHasNoErrors();
        $this->get($url)->assertInertia(fn (Assert $page) => $page
            ->where('payslip.status', 'published')->where('payslip.net_amount', '10100000.00')->where('updateUrl', null)->where('publishUrl', null));
        $this->get("{$url}/pdf")->assertOk()->assertHeader('Content-Type', 'application/pdf');

        $this->get('/portal/penggajian?month=2026-11&search=EMP-7')->assertInertia(fn (Assert $page) => $page
            ->has('payslips.data', 1)->where('payslips.data.0.net_amount', '10100000.00')
            ->where('totals', ['draft' => 0, 'published' => 1, 'published_net' => '10100000.00']));
        $this->get('/portal/penggajian?month=2026-11&status=draft')->assertInertia(fn (Assert $page) => $page->has('payslips.data', 0));
        $this->get('/portal/penggajian?month=2026-10')->assertInertia(fn (Assert $page) => $page->where('payslips.total', 0));
        $this->get('/portal/penggajian/pengaturan')->assertInertia(fn (Assert $page) => $page
            ->component('Portal/PayrollSettings')->where('settings.0.effective_month', '2026-01')
            ->where('schedules.0.versions.0.days', [1, 2, 3, 4, 5]));
    }

    public function test_owner_manages_the_organization(): void
    {
        $this->actingAs($this->owner);
        $base = "/portal/organisasi/{$this->tenant->id}";

        $this->put("{$base}/perusahaan", ['company_name' => 'Nama Baru', 'timezone' => 'Asia/Makassar'])->assertSessionHasNoErrors();
        $this->post("{$base}/departemen", ['code' => 'ops', 'name' => 'Operasional'])->assertSessionHasNoErrors();
        $this->post("{$base}/departemen", ['code' => 'OPS', 'name' => 'Lain'])->assertSessionHasErrors(['code' => 'Kode ini sudah dipakai.']);
        $department = Department::query()->sole();
        $this->patch("{$base}/departemen/{$department->id}", ['parent_id' => $department->id])->assertSessionHasErrors(['parent_id' => 'Departemen tidak bisa menjadi induk dirinya sendiri.']);
        $this->post("{$base}/jabatan", ['code' => 'STAF', 'name' => 'Staf', 'department_id' => $department->id])->assertSessionHasNoErrors();
        $location = WorkLocation::factory()->forTenant($this->tenant)->create(['geofence_radius_meters' => 100]);
        $this->patch("{$base}/lokasi/{$location->id}", ['name' => 'Kantor Pusat', 'geofence_radius_meters' => 150])->assertSessionHasNoErrors();

        $this->get('/portal/organisasi')->assertInertia(fn (Assert $page) => $page
            ->where('organization.company.company_name', 'Nama Baru')
            ->where('organization.company.timezone', 'Asia/Makassar')
            ->where('organization.departments.0.code', 'OPS')
            ->where('organization.positions.0.department_id', $department->id)
            ->where('organization.locations.0.geofence_radius_meters', 150)
            ->has('organization.urls'));
    }

    public function test_owner_manages_contracts_and_documents_from_the_profile(): void
    {
        Storage::fake('hr-private');
        $this->actingAs($this->owner);
        $base = "/portal/karyawan/{$this->tenant->id}/{$this->employee->id}";
        $contract = ['contract_number' => 'K-1', 'contract_type' => 'permanent', 'start_date' => '2024-06-01'];

        $this->post("{$base}/kontrak", $contract)->assertSessionHasNoErrors();
        $this->post("{$base}/kontrak", [...$contract, 'contract_number' => 'K-2'])->assertSessionHasErrors(['start_date' => 'Tanggal kontrak bertumpang tindih dengan kontrak lain.']);
        $contractId = $this->employee->contracts()->sole()->id;
        $this->patch("{$base}/kontrak/{$contractId}", ['status' => 'completed', 'end_date' => '2026-12-31'])->assertSessionHasNoErrors();

        $this->post("{$base}/dokumen", [
            'document_type' => 'identity', 'title' => 'KTP', 'shared_with_employee' => '0',
            'file' => UploadedFile::fake()->create('ktp.pdf', 20, 'application/pdf'),
        ])->assertSessionHasNoErrors();
        $document = EmployeeDocument::query()->sole();
        $this->put("{$base}/dokumen/{$document->id}/bagikan", ['shared_with_employee' => true])->assertSessionHasNoErrors();
        $this->get("{$base}/dokumen/{$document->id}/unduh")->assertOk()->assertDownload('ktp.pdf');
        $this->get("{$base}/profil")->assertInertia(fn (Assert $page) => $page
            ->where('files.contracts.0.status', 'completed')
            ->where('files.documents.0.shared_with_employee', true)
            ->missing('files.documents.0.storage_path')
            ->has('payroll.salary_url'));
        $this->delete("{$base}/dokumen/{$document->id}")->assertSessionHasNoErrors();
        $this->get("{$base}/profil")->assertInertia(fn (Assert $page) => $page->has('files.documents', 0));
    }

    public function test_owner_manages_the_employee_photo_and_hr_only_views_it(): void
    {
        Storage::fake('hr-private');
        $this->actingAs($this->owner);
        $base = "/portal/karyawan/{$this->tenant->id}/{$this->employee->id}";

        $this->get("{$base}/foto")->assertNotFound();
        $this->get("{$base}/profil")->assertInertia(fn (Assert $page) => $page
            ->where('photo.url', null)->has('photo.store_url')->where('photo.delete_url', null));
        $this->post("{$base}/foto", ['file' => UploadedFile::fake()->create('foto.pdf', 20, 'application/pdf')])->assertSessionHasErrors('file');
        $this->post("{$base}/foto", ['file' => UploadedFile::fake()->image('foto.jpg')->size(5121)])->assertSessionHasErrors('file');
        $this->post("{$base}/foto", ['file' => UploadedFile::fake()->image('foto.jpg')])->assertSessionHasNoErrors();
        $first = $this->employee->refresh()->profile_photo_path;
        $this->get("{$base}/foto")->assertOk()
            ->assertHeader('Content-Type', 'image/jpeg')
            ->assertHeader('Cache-Control', 'no-store, private')
            ->assertHeader('X-Content-Type-Options', 'nosniff');

        $this->post("{$base}/foto", ['file' => UploadedFile::fake()->image('baru.png')])->assertSessionHasNoErrors();
        Storage::disk('hr-private')->assertMissing($first);
        $second = $this->employee->refresh()->profile_photo_path;

        $this->actingAs($this->member('hr'));
        $url = null;
        $this->get("{$base}/profil")->assertInertia(function (Assert $page) use (&$url): void {
            $page->where('photo.store_url', null)->where('photo.delete_url', null)->etc();
            $url = $page->toArray()['props']['photo']['url'];
        });
        $this->assertStringNotContainsString(basename($second), $url);
        $this->get("/portal/karyawan?tenant={$this->tenant->id}")->assertInertia(fn (Assert $page) => $page
            ->where('employees.data.0.photo_url', $url)->missing('employees.data.0.profile_photo_path'));
        $this->get($url)->assertOk()->assertHeader('Content-Type', 'image/png');
        $this->post("{$base}/foto")->assertForbidden();
        $this->delete("{$base}/foto")->assertForbidden();

        $other = Tenant::factory()->create();
        $stranger = User::factory()->create();
        $stranger->tenants()->attach($other, ['role' => 'owner']);
        $this->actingAs($stranger);
        foreach ([$this->tenant->id, $other->id] as $tenant) {
            $path = "/portal/karyawan/{$tenant}/{$this->employee->id}/foto";
            $this->get($path)->assertNotFound();
            $this->post($path, ['file' => UploadedFile::fake()->image('foto.jpg')])->assertNotFound();
            $this->delete($path)->assertNotFound();
        }
        Storage::disk('hr-private')->assertExists($second);

        $this->actingAs($this->owner);
        $this->delete("{$base}/foto")->assertSessionHasNoErrors();
        Storage::disk('hr-private')->assertMissing($second);
        $this->get("{$base}/profil")->assertInertia(fn (Assert $page) => $page->where('photo.url', null));
        $this->get("/portal/karyawan?tenant={$this->tenant->id}")->assertInertia(fn (Assert $page) => $page->where('employees.data.0.photo_url', null));
    }

    public function test_hr_can_view_but_not_manage_and_other_companies_are_isolated(): void
    {
        EmployeeSalary::factory()->forEmployee($this->employee, $this->owner)->create(['effective_date' => '2024-06-01']);
        $department = Department::factory()->forTenant($this->tenant)->create();
        $payslip = Payslip::factory()->create([
            'tenant_id' => $this->tenant->id, 'employee_id' => $this->employee->id, 'created_by_user_id' => $this->owner->id,
            'period' => '2026-12-01', 'employee_snapshot' => ['name' => 'Contoh Karyawan', 'employee_number' => 'EMP-7', 'company_name' => 'Contoh'],
        ]);
        $this->actingAs($this->member('hr'));
        $this->get('/portal/penggajian')->assertInertia(fn (Assert $page) => $page
            ->has('payslips.data', 1)->where('payslips.data.0.show_url', null)
            ->where('storeUrl', null)->where('settingsUrl', null)->where('employees', []));
        $this->get('/portal/organisasi')->assertInertia(fn (Assert $page) => $page->where('organization.urls', null)->where('organization.departments.0.update_url', null));
        $this->get("/portal/karyawan/{$this->tenant->id}/{$this->employee->id}/profil")->assertInertia(fn (Assert $page) => $page
            ->where('payroll', null)->where('files.contract_url', null)->where('files.document_url', null));
        $this->get('/portal/lembur')->assertInertia(fn (Assert $page) => $page->where('workflow', null));
        $this->get('/portal/penggajian/pengaturan')->assertForbidden();
        $this->assertDenied(403, $payslip, $department);

        $other = Tenant::factory()->create();
        $stranger = User::factory()->create();
        $stranger->tenants()->attach($other, ['role' => 'owner']);
        $this->actingAs($stranger);
        $this->assertDenied(404, $payslip, $department);
        $this->get("/portal/penggajian/{$other->id}/slip/{$payslip->id}")->assertNotFound();
        $this->patch("/portal/organisasi/{$other->id}/departemen/{$department->id}", ['name' => 'X'])->assertNotFound();
        $this->post("/portal/penggajian/{$other->id}/karyawan/{$this->employee->id}/gaji", ['effective_date' => '2026-01-01', 'monthly_amount' => '1'])->assertNotFound();
        $this->get("/portal/laporan?tenant={$this->tenant->id}")->assertNotFound();
        $this->assertSame(1, EmployeeSalary::query()->count());
    }

    public function test_reports_and_dashboard_use_company_data(): void
    {
        $this->actingAs($this->owner);
        CompanyHoliday::query()->create(['tenant_id' => $this->tenant->id, 'date' => '2026-12-25', 'name' => 'Natal', 'created_by_user_id' => $this->owner->id]);

        $this->get('/portal/laporan')->assertInertia(fn (Assert $page) => $page
            ->where('month', '2026-12')
            ->where('report.active_employees', 1)
            ->where('report.recap.data.0.employee.employee_number', 'EMP-7')
            ->where('report.recap.data.0.present_days', 0));
        $this->get('/portal/laporan?search=tidak-ada')->assertInertia(fn (Assert $page) => $page->has('report.recap.data', 0));
        $this->get('/portal/dashboard')->assertInertia(fn (Assert $page) => $page
            ->where('activity.today', ['on_time' => 0, 'late' => 0, 'not_clocked_in' => 1])
            ->has('activity.trend', 7)
            ->where('activity.trend.6', ['date' => '2026-12-10', 'present' => 0])
            ->where('activity.agenda.0.title', 'Natal'));
        $this->assertSame(0, AttendanceRecord::query()->count());
    }

    public function test_owner_sets_the_overtime_approval_workflow(): void
    {
        $this->actingAs($this->owner);
        $url = "/portal/lembur/{$this->tenant->id}/persetujuan";
        $this->put($url, ['approver_user_ids' => [$this->member('hr')->id]])->assertSessionHasErrors('form');
        $this->put($url, ['approver_user_ids' => [$this->owner->id]])->assertSessionHasNoErrors();
        $this->get('/portal/lembur')->assertInertia(fn (Assert $page) => $page
            ->where('workflow.approvers', [$this->owner->id])->where('missingSetup', []));
    }

    public function test_owner_imports_employees_from_a_spreadsheet_file(): void
    {
        $this->actingAs($this->owner);
        $url = "/portal/karyawan/{$this->tenant->id}/impor";
        $this->get($url.'/template')->assertOk()->assertDownload('template-karyawan.csv');

        $csv = fn (string $rows): array => ['file' => UploadedFile::fake()->createWithContent(
            'karyawan.csv', "employee_number;first_name;last_name;join_date\n".$rows,
        )];
        $this->post($url, $csv("EMP-7;Ayu;Sari;2026-12-01\nEMP-8;;Putra;01/12/2026\n"))->assertSessionHasErrors([
            'line_2' => 'Baris 2: Nomor karyawan sudah dipakai.',
            'line_3' => 'Baris 3: Kolom first_name wajib diisi. Isi kolom join_date tidak valid.',
        ]);
        $this->assertDatabaseMissing('employees', ['employee_number' => 'EMP-8']);
        $this->post($url, $csv("EMP-8;Budi;Putra;2026-12-01\n"))->assertSessionHasNoErrors();
        $this->assertDatabaseHas('employees', ['tenant_id' => $this->tenant->id, 'employee_number' => 'EMP-8']);

        $this->actingAs($this->member('hr'))->post($url, $csv("EMP-9;Citra;Dewi;2026-12-01\n"))->assertForbidden();
    }

    private function assertDenied(int $status, Payslip $payslip, Department $department): void
    {
        $tenant = $this->tenant->id;
        $employee = $this->employee->id;
        foreach ([
            ['get', $this->payroll("slip/{$payslip->id}")],
            ['get', $this->payroll("slip/{$payslip->id}/pdf")],
            ['post', $this->payroll('slip')],
            ['post', $this->payroll("slip/{$payslip->id}/terbitkan")],
            ['post', $this->payroll("karyawan/{$employee}/gaji")],
            ['put', $this->payroll("karyawan/{$employee}/profil")],
            ['post', $this->payroll('pengaturan')],
            ['post', $this->payroll("hari-kerja/{$this->schedule->id}")],
            ['put', "/portal/organisasi/{$tenant}/perusahaan"],
            ['patch', "/portal/organisasi/{$tenant}/departemen/{$department->id}"],
            ['post', "/portal/karyawan/{$tenant}/{$employee}/kontrak"],
            ['post', "/portal/karyawan/{$tenant}/{$employee}/dokumen"],
            ['put', "/portal/lembur/{$tenant}/persetujuan"],
        ] as [$method, $url]) {
            $this->{$method}($url)->assertStatus($status);
        }
    }

    private function payroll(string $path): string
    {
        return "/portal/penggajian/{$this->tenant->id}/{$path}";
    }

    private function member(string $role): User
    {
        $user = User::factory()->create();
        $user->tenants()->attach($this->tenant, ['role' => $role]);

        return $user;
    }
}

<?php

namespace Tests\Feature;

use App\Models\AttendanceWorkSchedule;
use App\Models\CompanyHoliday;
use App\Models\CompanyProfile;
use App\Models\Employee;
use App\Models\EmployeeSalary;
use App\Models\EmployeeScheduleAssignment;
use App\Models\OvertimeRequest;
use App\Models\PayrollWorkdayVersion;
use App\Models\Tenant;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Testing\TestResponse;
use Tests\TestCase;

class StatutoryPayrollTest extends TestCase
{
    use RefreshDatabase;

    private Tenant $tenant;

    private User $owner;

    private Employee $employee;

    protected function setUp(): void
    {
        parent::setUp();

        $this->tenant = Tenant::factory()->create();
        CompanyProfile::factory()->forTenant($this->tenant)->create(['timezone' => 'Asia/Jakarta']);
        $this->owner = $this->member('owner');
        $this->employee = Employee::factory()->forTenant($this->tenant)->create(['join_date' => '2024-06-01', 'status' => 'active']);
        $schedule = AttendanceWorkSchedule::factory()->forTenant($this->tenant)->create();
        EmployeeScheduleAssignment::factory()->create([
            'tenant_id' => $this->tenant->id, 'employee_id' => $this->employee->id, 'work_schedule_id' => $schedule->id,
            'effective_from' => '2024-06-01', 'created_by_user_id' => $this->owner->id,
        ]);
        PayrollWorkdayVersion::factory()->forSchedule($schedule, $this->owner)->create(['effective_date' => '2024-06-01']);
        EmployeeSalary::factory()->forEmployee($this->employee, $this->owner)
            ->create(['effective_date' => '2024-06-01', 'monthly_amount' => '10000000.00']);
    }

    public function test_bpjs_and_monthly_income_tax_are_added_to_the_payslip(): void
    {
        $this->enable();
        $this->draft('2025-03')->assertUnprocessable()->assertJsonValidationErrors('employee_id');
        $this->profile();

        $response = $this->draft('2025-03')->assertCreated()
            ->assertJsonPath('data.gross_amount', '10000000.00')
            ->assertJsonPath('data.tax.gross', '10454000.00')
            ->assertJsonPath('data.tax.category', 'A')
            ->assertJsonPath('data.tax.rate', '2.5')
            ->assertJsonPath('data.deduction_amount', '661350.00')
            ->assertJsonPath('data.net_amount', '9338650.00');
        $this->assertSame(
            ['jht' => '200000.00', 'jp' => '100000.00', 'health' => '100000.00', 'pph21' => '261350.00'],
            array_column($response->json('data.statutory_deductions'), 'amount', 'code'),
        );
        $this->assertSame(
            ['jht' => '370000.00', 'jkk' => '24000.00', 'jkm' => '30000.00', 'jp' => '200000.00', 'health' => '400000.00'],
            array_column($response->json('data.employer_contributions'), 'amount', 'code'),
        );

        $id = $response->json('data.id');
        $this->profile(['ptkp_status' => 'K/3']);
        $this->publish($id)->assertConflict();
        $this->profile();
        $this->publish($id)->assertOk();
        $this->api('GET', "payroll/payslips/{$id}/pdf")->assertOk();
    }

    public function test_contribution_caps_and_fixed_allowances_set_the_contribution_wage(): void
    {
        $this->enable(['income_tax_enabled' => false]);
        $this->profile();

        $response = $this->draft('2025-03', ['allowances' => [
            ['name' => 'Tunjangan jabatan', 'amount' => '5000000.00', 'is_fixed' => true],
            ['name' => 'Bonus', 'amount' => '1000000.00'],
        ]])->assertCreated()->assertJsonPath('data.tax', null);

        $this->assertSame(
            ['jht' => '300000.00', 'jp' => '105470.00', 'health' => '120000.00'],
            array_column($response->json('data.statutory_deductions'), 'amount', 'code'),
        );
    }

    public function test_approved_overtime_uses_workday_rest_day_and_holiday_factors(): void
    {
        $this->enable(['bpjs_enabled' => false, 'income_tax_enabled' => false]);
        CompanyHoliday::query()->create(['tenant_id' => $this->tenant->id, 'date' => '2025-03-31', 'name' => 'Idul Fitri']);
        // Wednesday 18.00-21.00, Saturday 09.00-19.00, and a holiday Monday 09.00-11.00 in Jakarta.
        $this->overtime('2025-03-12T11:00:00Z', '2025-03-12T14:00:00Z');
        $this->overtime('2025-03-15T02:00:00Z', '2025-03-15T12:00:00Z');
        $this->overtime('2025-03-31T02:00:00Z', '2025-03-31T04:00:00Z');
        $this->overtime('2025-03-13T11:00:00Z', '2025-03-13T14:00:00Z', 'pending');
        // Still 31 March in UTC, but 1 April in Jakarta.
        $this->overtime('2025-03-31T18:00:00Z', '2025-03-31T19:00:00Z');

        $response = $this->draft('2025-03')->assertCreated()->assertJsonCount(3, 'data.overtime')
            ->assertJsonPath('data.overtime.0.multiplied_hours', '5.50')
            ->assertJsonPath('data.overtime.0.amount', '317919.00')
            ->assertJsonPath('data.overtime.1.multiplied_hours', '23.00')
            ->assertJsonPath('data.overtime.1.amount', '1329480.00')
            ->assertJsonPath('data.overtime.2.multiplied_hours', '4.00')
            ->assertJsonPath('data.overtime.2.amount', '231214.00')
            ->assertJsonPath('data.overtime_amount', '1878613.00')
            ->assertJsonPath('data.gross_amount', '11878613.00');

        $this->overtime('2025-03-14T11:00:00Z', '2025-03-14T12:00:00Z');
        $this->publish($response->json('data.id'))->assertConflict();
    }

    public function test_december_settles_the_annual_tax_and_returns_excess(): void
    {
        $this->enable();
        $this->profile();
        $this->draft('2025-12')->assertUnprocessable()->assertJsonValidationErrors('tax_opening');

        $opening = ['gross' => '114994000.00', 'pension' => '3300000.00', 'tax' => '2874850.00'];
        $id = $this->draft('2025-12', ['tax_opening' => $opening])->assertCreated()
            ->assertJsonPath('data.tax.method', 'annual')
            ->assertJsonPath('data.tax.occupational_cost', '6000000.00')
            ->assertJsonPath('data.tax.taxable_income', '61848000.00')
            ->assertJsonPath('data.tax.annual_tax', '3277200.00')
            ->assertJsonPath('data.tax.amount', '402350.00')->json('data.id');
        $this->api('PUT', "payroll/payslips/{$id}", [
            'expected_version' => 1, 'allowances' => [], 'deductions' => [],
            'tax_opening' => [...$opening, 'tax' => '4000000.00'],
        ])->assertOk()->assertJsonPath('data.tax.amount', '-722800.00')
            ->assertJsonPath('data.deduction_amount', '-322800.00')->assertJsonPath('data.net_amount', '10322800.00');
        $this->publish($id, 2)->assertOk();
        $this->api('GET', "payroll/payslips/{$id}/pdf")->assertOk();
    }

    public function test_last_month_of_employment_uses_earlier_published_payslips(): void
    {
        $this->enable();
        $this->profile();
        foreach (['2025-01', '2025-02'] as $month) {
            $this->publish($this->draft($month)->assertCreated()->json('data.id'))->assertOk();
        }

        $this->draft('2025-03', ['employment_end_date' => '2025-03-31'])->assertCreated()
            ->assertJsonPath('data.tax.annual_gross', '31362000.00')
            ->assertJsonPath('data.tax.occupational_cost', '1500000.00')
            ->assertJsonPath('data.tax.already_withheld', '522700.00')
            ->assertJsonPath('data.tax.amount', '-522700.00');
    }

    public function test_settings_apply_from_their_month_and_only_the_owner_manages_them(): void
    {
        $this->enable(['effective_month' => '2025-04']);
        $this->draft('2025-03')->assertCreated()->assertJsonPath('data.net_amount', '10000000.00')
            ->assertJsonPath('data.statutory_deductions', []);
        $this->enable(['effective_month' => '2025-04', 'jkk_rate' => '0.54']);
        $this->api('GET', 'payroll/statutory-settings')->assertOk()->assertJsonCount(2, 'data')
            ->assertJsonPath('data.0.revision', 2)->assertJsonPath('data.0.jkk_rate', '0.54');
        $this->api('POST', 'payroll/statutory-settings', $this->settings(['jkk_rate' => '0.99']))
            ->assertJsonValidationErrors('jkk_rate');
        $this->api('GET', "payroll/employees/{$this->employee->id}/profile")->assertOk()->assertJsonPath('data', null);

        $foreign = Employee::factory()->forTenant(Tenant::factory()->create())->create();
        $this->api('GET', "payroll/employees/{$foreign->id}/profile")->assertNotFound();
        $this->owner = $this->member('hr');
        $this->api('GET', 'payroll/statutory-settings')->assertForbidden();
        $this->api('GET', "payroll/employees/{$this->employee->id}/profile")->assertForbidden();
    }

    private function member(string $role): User
    {
        $user = User::factory()->create();
        $user->tenants()->attach($this->tenant->id, ['role' => $role]);

        return $user;
    }

    /** @param array<string, mixed> $changes */
    private function enable(array $changes = []): void
    {
        $this->api('POST', 'payroll/statutory-settings', $this->settings($changes))->assertCreated();
    }

    /**
     * @param  array<string, mixed>  $changes
     * @return array<string, mixed>
     */
    private function settings(array $changes): array
    {
        return [
            'effective_month' => '2025-01', 'overtime_enabled' => true, 'bpjs_enabled' => true, 'income_tax_enabled' => true,
            'jkk_rate' => '0.24', 'pension_wage_cap' => '10547000.00', 'health_wage_cap' => '12000000.00', ...$changes,
        ];
    }

    /** @param array<string, mixed> $changes */
    private function profile(array $changes = []): void
    {
        $this->api('PUT', "payroll/employees/{$this->employee->id}/profile", [
            'ptkp_status' => 'TK/0', 'bpjs_employment' => true, 'bpjs_pension' => true, 'bpjs_health' => true, ...$changes,
        ])->assertOk();
    }

    private function overtime(string $start, string $end, string $status = 'approved'): void
    {
        OvertimeRequest::factory()->forEmployee($this->employee, $this->owner)
            ->create(['planned_start_at' => $start, 'planned_end_at' => $end, 'status' => $status]);
    }

    /** @param array<string, mixed> $changes */
    private function draft(string $period, array $changes = []): TestResponse
    {
        return $this->api('POST', 'payroll/payslips', [
            'employee_id' => $this->employee->id, 'period' => $period, 'allowances' => [], 'deductions' => [], ...$changes,
        ]);
    }

    private function publish(string $id, int $version = 1): TestResponse
    {
        return $this->api('POST', "payroll/payslips/{$id}/publish", ['expected_version' => $version]);
    }

    /** @param array<string, mixed> $data */
    private function api(string $method, string $path, array $data = []): TestResponse
    {
        return $this->actingAs($this->owner)->withHeader('X-Tenant-ID', $this->tenant->id)
            ->json($method, "/api/v1/{$path}", $data);
    }
}

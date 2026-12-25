<?php

namespace App\Http\Controllers;

use App\Http\Controllers\Concerns\RendersPortalPages;
use App\Http\Controllers\Concerns\TranslatesServiceErrors;
use App\Http\Requests\Api\V1\EmployeePayrollProfileRequest;
use App\Http\Requests\Api\V1\EmployeeSalaryRequest;
use App\Http\Requests\Api\V1\PayrollWorkdayVersionRequest;
use App\Http\Requests\Api\V1\PayslipDraftRequest;
use App\Http\Requests\Api\V1\PublishPayslipRequest;
use App\Http\Requests\Api\V1\StatutoryPayrollSettingRequest;
use App\Http\Resources\Api\V1\PayslipResource;
use App\Models\AttendanceWorkSchedule;
use App\Models\Employee;
use App\Models\PayrollWorkdayVersion;
use App\Models\Payslip;
use App\Models\StatutoryPayrollSetting;
use App\Models\User;
use App\Services\Attendance\ScheduleTimeResolver;
use App\Services\Payroll\EmployeeSalaryService;
use App\Services\Payroll\PayrollWorkdayVersionService;
use App\Services\Payroll\PayslipPdfService;
use App\Services\Payroll\PayslipService;
use App\Services\Payroll\StatutoryPayrollSettingService;
use App\Tenancy\TenantContext;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Carbon;
use Symfony\Component\HttpFoundation\Response as HttpResponse;

class PortalPayrollController extends Controller
{
    use RendersPortalPages, TranslatesServiceErrors;

    public function __construct(
        private readonly PayslipService $payslips,
        private readonly TenantContext $tenantContext,
    ) {}

    public function index(Request $request, ScheduleTimeResolver $timeResolver): HttpResponse
    {
        $context = $this->approvalContext($request, 'draft,published', ['month' => ['nullable', 'date_format:Y-m']]);
        $tenant = $context['tenant'];
        $canManage = $context['props']['canDecide'];
        $month = $context['input']['month'] ?? Carbon::now($this->companyTimezone($tenant, $timeResolver))->format('Y-m');
        $payslips = null;
        if ($tenant !== null) {
            $this->tenantContext->set($tenant);
            $payslips = $this->payslips->portalList($context['user'], [
                'month' => $month, 'status' => $context['status'], 'search' => $context['search'],
            ])->through(fn (Payslip $payslip): array => [
                'id' => $payslip->id,
                'employee_name' => $payslip->employee_snapshot['name'],
                'employee_number' => $payslip->employee_snapshot['employee_number'],
                'period' => $payslip->period->format('Y-m'),
                'net_amount' => $payslip->net_amount,
                'status' => $payslip->status,
                'show_url' => $canManage ? route('portal.payroll.show', [$tenant->id, $payslip->id]) : null,
            ]);
        }

        return $this->renderPage($request, 'Payroll', [
            ...$context['props'],
            'month' => $month,
            'payslips' => $payslips,
            'totals' => $tenant === null ? null : $this->payslips->monthTotals($context['user'], $month),
            'employees' => $canManage ? Employee::query()->where('tenant_id', $tenant->id)
                ->orderBy('employee_number')->get()->map(fn (Employee $employee): array => [
                    'id' => $employee->id,
                    ...$this->employeeIdentity($employee),
                    'ended' => in_array($employee->status, ['resigned', 'terminated'], true),
                ]) : [],
            'storeUrl' => $canManage ? route('portal.payroll.store', $tenant->id) : null,
            'settingsUrl' => $canManage ? route('portal.payroll.settings', ['tenant' => $tenant->id]) : null,
        ])->toResponse($request)->header('Cache-Control', 'private, no-store');
    }

    public function show(Request $request, string $tenant, string $payslip): HttpResponse
    {
        $payslip = $this->payslips->ownerShow($this->actor($request), $payslip);
        $draft = $payslip->status === 'draft';

        return $this->renderPage($request, 'Payslip', [
            'companyName' => $this->tenantContext->current()->name,
            'backUrl' => route('portal.payroll', ['tenant' => $tenant, 'month' => $payslip->period->format('Y-m')]),
            'payslip' => (new PayslipResource($payslip))->resolve($request),
            'updateUrl' => $draft ? route('portal.payroll.update', [$tenant, $payslip->id]) : null,
            'publishUrl' => $draft ? route('portal.payroll.publish', [$tenant, $payslip->id]) : null,
            'pdfUrl' => $draft ? null : route('portal.payroll.pdf', [$tenant, $payslip->id]),
        ])->toResponse($request)->header('Cache-Control', 'private, no-store');
    }

    public function store(PayslipDraftRequest $request, string $tenant): RedirectResponse
    {
        $payslip = $this->translated(fn () => $this->payslips->create($this->actor($request), $request->validated()));

        return redirect()->route('portal.payroll.show', [$tenant, $payslip->id]);
    }

    public function update(PayslipDraftRequest $request, string $tenant, string $payslip): RedirectResponse
    {
        $this->translated(fn () => $this->payslips->update($this->actor($request), $payslip, $request->validated()));

        return back();
    }

    public function publish(PublishPayslipRequest $request, string $tenant, string $payslip): RedirectResponse
    {
        $this->translated(fn () => $this->payslips->publish(
            $this->actor($request), $payslip, (int) $request->validated('expected_version'),
        ));

        return back();
    }

    public function pdf(Request $request, string $tenant, string $payslip, PayslipPdfService $pdf): HttpResponse
    {
        $actor = $this->actor($request);

        return $pdf->download($actor, $this->payslips->ownerShow($actor, $payslip));
    }

    public function settings(Request $request, StatutoryPayrollSettingService $settings): HttpResponse
    {
        $context = $this->approvalContext($request);
        $tenant = $context['tenant'];
        abort_if($tenant === null, 404);
        abort_unless($context['props']['canDecide'], 403);
        $this->tenantContext->set($tenant);
        $versions = PayrollWorkdayVersion::query()->where('tenant_id', $tenant->id)
            ->orderByDesc('effective_date')->orderByDesc('revision')->get()->groupBy('work_schedule_id');

        return $this->renderPage($request, 'PayrollSettings', [
            'companyName' => $tenant->name,
            'tenantId' => $tenant->id,
            'jkkRates' => config('statutory_payroll.bpjs.jkk_rates'),
            'settings' => collect($settings->history(12)->items())->map(fn (StatutoryPayrollSetting $setting): array => [
                ...$setting->only([
                    'id', 'overtime_enabled', 'bpjs_enabled', 'income_tax_enabled',
                    'jkk_rate', 'pension_wage_cap', 'health_wage_cap', 'health_wage_floor',
                ]),
                'effective_month' => $setting->effective_date->format('Y-m'),
            ]),
            'settingsUrl' => route('portal.payroll.settings.store', $tenant->id),
            'schedules' => AttendanceWorkSchedule::query()->where('tenant_id', $tenant->id)->orderBy('name')->get()
                ->map(fn (AttendanceWorkSchedule $schedule): array => [
                    'id' => $schedule->id,
                    'name' => $schedule->name,
                    'versions' => $versions->get($schedule->id, collect())->take(5)->values()
                        ->map(fn (PayrollWorkdayVersion $version): array => [
                            'id' => $version->id,
                            'effective_date' => $version->effective_date->toDateString(),
                            'days' => collect($version->days)->where('is_working_day', true)->pluck('day_of_week')->values(),
                        ]),
                    'store_url' => route('portal.payroll.settings.workdays', [$tenant->id, $schedule->id]),
                ]),
        ])->toResponse($request)->header('Cache-Control', 'private, no-store');
    }

    public function storeSettings(StatutoryPayrollSettingRequest $request, string $tenant, StatutoryPayrollSettingService $settings): RedirectResponse
    {
        $settings->create($this->actor($request), $request->validated());

        return back();
    }

    public function storeWorkdays(PayrollWorkdayVersionRequest $request, string $tenant, string $schedule, PayrollWorkdayVersionService $workdays): RedirectResponse
    {
        $workdays->create($this->actor($request), $schedule, $request->validated());

        return back();
    }

    public function storeSalary(EmployeeSalaryRequest $request, string $tenant, string $employee, EmployeeSalaryService $salaries): RedirectResponse
    {
        $salaries->create($this->actor($request), $employee, $request->validated());

        return back();
    }

    public function saveProfile(EmployeePayrollProfileRequest $request, string $tenant, string $employee, StatutoryPayrollSettingService $settings): RedirectResponse
    {
        $settings->saveProfile($this->actor($request), $employee, $request->validated());

        return back();
    }

    private function actor(Request $request): User
    {
        $actor = $request->user();
        abort_unless($actor instanceof User, 403);

        return $actor;
    }
}

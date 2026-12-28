<?php

namespace App\Http\Controllers;

use App\Http\Controllers\Concerns\PresentsAttendanceSetup;
use App\Http\Controllers\Concerns\RendersPortalPages;
use App\Models\LeaveType;
use App\Models\Tenant;
use App\Services\HrCore\CompanySetupService;
use App\Services\Leave\LeaveWorkflowService;
use App\Services\Overtime\OvertimeService;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response as HttpResponse;

class PortalCompanySetupController extends Controller
{
    use PresentsAttendanceSetup, RendersPortalPages;

    public function __construct(
        private readonly CompanySetupService $setup,
        private readonly LeaveWorkflowService $leaveWorkflow,
        private readonly OvertimeService $overtime,
    ) {}

    public function show(Request $request): HttpResponse
    {
        $context = $this->approvalContext($request);
        $tenant = $context['tenant'];
        $owned = $context['props']['tenants']->where('role', 'owner')->values();
        abort_if($owned->isEmpty() || ($tenant !== null && ! $context['props']['canDecide']), 403);

        return $this->renderPage($request, 'CompanySetup', [
            'tenants' => $owned,
            'selectedTenantId' => $tenant?->id,
            'pageUrl' => route('portal.setup'),
            'setup' => $tenant === null ? null : $this->wizard($tenant),
        ])->toResponse($request)->header('Cache-Control', 'private, no-store');
    }

    /**
     * @return array<string, mixed>
     */
    private function wizard(Tenant $tenant): array
    {
        $profile = $tenant->companyProfile;
        $approvers = fn ($steps) => $steps->pluck('approver_user_id')->map(fn (int|string $id): int => (int) $id);

        return [
            'progress' => $this->setup->progress($tenant),
            'company' => [
                'company_name' => $tenant->name,
                'legal_name' => $profile?->legal_name,
                'address' => $profile?->address,
                'email' => $profile?->email,
                'phone' => $profile?->phone,
                'timezone' => $profile?->timezone,
            ],
            'departments' => $tenant->departments()->where('is_active', true)->orderBy('name')->get(['id', 'name']),
            'positions' => $tenant->positions()->where('is_active', true)->orderBy('name')->get(['id', 'name']),
            'attendance' => $this->attendanceSetup($tenant),
            'leaveTypes' => collect($this->leaveWorkflow->activeLeaveTypes($tenant, ['per_page' => 100])->items())
                ->map(fn (LeaveType $type): array => $type->only(['id', 'name'])),
            'owners' => $this->activeOwners($tenant),
            'leaveApprovers' => $approvers($this->leaveWorkflow->workflow($tenant)),
            'overtimeApprovers' => $approvers($this->overtime->workflow($tenant)),
            'employeeCount' => $tenant->employees()->where('status', 'active')->count(),
            'urls' => [
                'company' => route('portal.organization.company', $tenant->id),
                'department' => route('portal.organization.departments.store', $tenant->id),
                'position' => route('portal.organization.positions.store', $tenant->id),
                'leave_type' => route('portal.leave.settings.types.store', $tenant->id),
                'leave_workflow' => route('portal.leave.settings.workflow', $tenant->id),
                'overtime_workflow' => route('portal.overtime.workflow', $tenant->id),
                'employees' => route('portal.employees', ['tenant' => $tenant->id]),
                'payroll_settings' => route('portal.payroll.settings', ['tenant' => $tenant->id]),
            ],
        ];
    }
}

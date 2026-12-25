<?php

namespace App\Http\Controllers;

use App\Exceptions\LeaveManagementException;
use App\Http\Requests\Api\V1\CompanyHolidayRequest;
use App\Http\Requests\Api\V1\LeaveApprovalWorkflowRequest;
use App\Http\Requests\Api\V1\LeaveBalanceRequest;
use App\Http\Requests\Api\V1\LeaveTypeRequest;
use App\Models\User;
use App\Services\HrCore\CompanyHolidayService;
use App\Services\Leave\LeaveBalanceService;
use App\Services\Leave\LeaveWorkflowService;
use App\Tenancy\TenantContext;
use Closure;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\ValidationException;

class PortalLeaveSettingsController extends Controller
{
    public function __construct(
        private readonly LeaveWorkflowService $workflow,
        private readonly LeaveBalanceService $balances,
        private readonly CompanyHolidayService $holidays,
        private readonly TenantContext $tenantContext,
    ) {}

    public function storeType(LeaveTypeRequest $request, string $tenant): RedirectResponse
    {
        return $this->run(fn () => $this->workflow->createLeaveType(
            $this->tenantContext->current(), $this->actor($request), $request->validated(),
        ));
    }

    public function updateType(LeaveTypeRequest $request, string $tenant, string $leaveType): RedirectResponse
    {
        return $this->run(fn () => $this->workflow->updateLeaveType(
            $this->tenantContext->current(), $this->actor($request), $leaveType, $request->validated(),
        ));
    }

    public function updateWorkflow(LeaveApprovalWorkflowRequest $request, string $tenant): RedirectResponse
    {
        return $this->run(fn () => $this->workflow->replaceWorkflow(
            $this->tenantContext->current(), $this->actor($request), $request->validated('approver_user_ids'),
        ));
    }

    public function storeHoliday(CompanyHolidayRequest $request, string $tenant): RedirectResponse
    {
        return $this->run(fn () => $this->holidays->save(
            $this->tenantContext->current(), $this->actor($request), $request->validated('holidays'),
        ));
    }

    public function destroyHoliday(Request $request, string $tenant, string $holiday): RedirectResponse
    {
        return $this->run(fn () => $this->holidays->delete(
            $this->tenantContext->current(), $this->actor($request), $holiday,
        ));
    }

    public function allocate(LeaveBalanceRequest $request, string $tenant, string $employee, string $leaveType, string $year): RedirectResponse
    {
        return $this->run(fn () => $this->balances->allocate(
            $this->tenantContext->current(), $this->actor($request), $employee, $leaveType,
            (int) $request->validated('year'), (int) $request->validated('allocated_days'),
        ));
    }

    private function run(Closure $action): RedirectResponse
    {
        try {
            $action();
        } catch (LeaveManagementException $exception) {
            throw ValidationException::withMessages(['form' => match ($exception->errorCode) {
                'INVALID_APPROVER' => 'Setiap pemberi persetujuan harus owner aktif dengan email terverifikasi.',
                'LEAVE_BALANCE_BELOW_COMMITTED' => 'Jatah tidak boleh kurang dari saldo yang sudah dipakai atau sedang diajukan.',
                'LEAVE_BALANCE_NOT_ENABLED' => 'Jenis cuti ini tidak memakai saldo.',
                default => 'Perubahan tidak dapat disimpan. Periksa kembali akses Anda.',
            }]);
        }

        return back();
    }

    private function actor(Request $request): User
    {
        $actor = $request->user();
        abort_unless($actor instanceof User, 403);

        return $actor;
    }
}

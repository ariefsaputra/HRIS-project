<?php

namespace App\Http\Controllers;

use App\Exceptions\LeaveManagementException;
use App\Http\Requests\Api\V1\LeaveDecisionRequest;
use App\Http\Requests\Api\V1\ReassignLeaveApproverRequest;
use App\Models\User;
use App\Services\Leave\LeaveRequestService;
use App\Tenancy\TenantContext;
use Illuminate\Http\RedirectResponse;
use Illuminate\Validation\ValidationException;

class PortalLeaveController extends Controller
{
    public function decide(
        LeaveDecisionRequest $request,
        string $tenant,
        string $leaveRequest,
        LeaveRequestService $service,
        TenantContext $tenantContext,
    ): RedirectResponse {
        $actor = $request->user();
        abort_unless($actor instanceof User, 403);

        try {
            $service->decide($actor, $tenantContext->current(), $leaveRequest, $request->validated());
        } catch (LeaveManagementException $exception) {
            throw ValidationException::withMessages(['decision' => match ($exception->errorCode) {
                'LEAVE_REQUEST_NOT_PENDING' => 'Pengajuan ini sudah diputuskan atau dibatalkan. Muat ulang daftar.',
                'NOT_CURRENT_APPROVER' => 'Anda bukan pemberi persetujuan untuk tahap ini.',
                default => 'Keputusan tidak dapat disimpan. Periksa kembali akses Anda.',
            }]);
        }

        return back(fallback: route('portal.leave', ['tenant' => $tenant]));
    }

    public function reassign(
        ReassignLeaveApproverRequest $request,
        string $tenant,
        string $leaveRequest,
        int $stepOrder,
        LeaveRequestService $service,
        TenantContext $tenantContext,
    ): RedirectResponse {
        $actor = $request->user();
        abort_unless($actor instanceof User, 403);

        try {
            $service->reassignApprover(
                $actor, $tenantContext->current(), $leaveRequest, $stepOrder,
                (int) $request->validated('expected_approver_user_id'), (int) $request->validated('approver_user_id'),
            );
        } catch (LeaveManagementException $exception) {
            throw ValidationException::withMessages(['approver_user_id' => match ($exception->errorCode) {
                'LEAVE_REQUEST_NOT_PENDING', 'APPROVAL_STEP_NOT_PENDING' => 'Tahap ini sudah diputuskan atau dibatalkan. Muat ulang daftar.',
                'APPROVER_CHANGED' => 'Pemberi persetujuan sudah berubah. Muat ulang daftar.',
                'INVALID_APPROVER' => 'Pilih owner aktif dengan email terverifikasi.',
                default => 'Pengalihan tidak dapat disimpan. Periksa kembali akses Anda.',
            }]);
        }

        return back(fallback: route('portal.leave', ['tenant' => $tenant]));
    }
}

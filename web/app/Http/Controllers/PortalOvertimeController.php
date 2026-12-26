<?php

namespace App\Http\Controllers;

use App\Exceptions\OvertimeException;
use App\Http\Requests\Api\V1\OvertimeDecisionRequest;
use App\Http\Requests\Api\V1\OvertimeWorkflowRequest;
use App\Http\Requests\Api\V1\ReassignLeaveApproverRequest;
use App\Models\User;
use App\Services\Overtime\OvertimeService;
use App\Tenancy\TenantContext;
use Illuminate\Http\RedirectResponse;
use Illuminate\Validation\ValidationException;

class PortalOvertimeController extends Controller
{
    public function decide(
        OvertimeDecisionRequest $request,
        string $tenant,
        string $overtime,
        OvertimeService $service,
        TenantContext $tenantContext,
    ): RedirectResponse {
        $actor = $request->user();
        abort_unless($actor instanceof User, 403);

        try {
            $service->decide($tenantContext->current(), $actor, $overtime, $request->validated());
        } catch (OvertimeException $exception) {
            throw ValidationException::withMessages(['decision' => match ($exception->errorCode) {
                'OVERTIME_NOT_PENDING' => 'Pengajuan ini sudah diputuskan atau dibatalkan. Muat ulang daftar.',
                'NOT_CURRENT_APPROVER' => 'Anda bukan pemberi persetujuan untuk tahap ini.',
                default => 'Keputusan tidak dapat disimpan. Periksa kembali akses Anda.',
            }]);
        }

        return back(fallback: route('portal.overtime', ['tenant' => $tenant]));
    }

    public function reassign(
        ReassignLeaveApproverRequest $request,
        string $tenant,
        string $overtime,
        int $stepOrder,
        OvertimeService $service,
        TenantContext $tenantContext,
    ): RedirectResponse {
        $actor = $request->user();
        abort_unless($actor instanceof User, 403);

        try {
            $service->reassignApprover(
                $tenantContext->current(), $actor, $overtime, $stepOrder,
                (int) $request->validated('expected_approver_user_id'), (int) $request->validated('approver_user_id'),
            );
        } catch (OvertimeException $exception) {
            throw ValidationException::withMessages(['approver_user_id' => match ($exception->errorCode) {
                'OVERTIME_NOT_PENDING', 'APPROVAL_STEP_NOT_PENDING' => 'Tahap ini sudah diputuskan atau dibatalkan. Muat ulang daftar.',
                'APPROVER_CHANGED' => 'Pemberi persetujuan sudah berubah. Muat ulang daftar.',
                'INVALID_APPROVER' => 'Pilih owner aktif dengan email terverifikasi.',
                default => 'Pengalihan tidak dapat disimpan. Periksa kembali akses Anda.',
            }]);
        }

        return back(fallback: route('portal.overtime', ['tenant' => $tenant]));
    }

    public function updateWorkflow(OvertimeWorkflowRequest $request, string $tenant, OvertimeService $service, TenantContext $tenantContext): RedirectResponse
    {
        $actor = $request->user();
        abort_unless($actor instanceof User, 403);

        try {
            $service->replaceWorkflow($tenantContext->current(), $actor, array_map(intval(...), $request->validated('approver_user_ids')));
        } catch (OvertimeException) {
            throw ValidationException::withMessages(['form' => 'Setiap pemberi persetujuan harus owner aktif dengan email terverifikasi.']);
        }

        return back();
    }
}

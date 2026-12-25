<?php

namespace App\Http\Controllers;

use App\Http\Requests\Api\V1\AttendanceCorrectionDecisionRequest;
use App\Models\User;
use App\Services\Attendance\AttendanceCommandException;
use App\Services\Attendance\AttendanceCorrectionRequestService;
use App\Tenancy\TenantContext;
use Illuminate\Http\RedirectResponse;
use Illuminate\Support\Carbon;
use Illuminate\Validation\ValidationException;

class PortalAttendanceCorrectionController extends Controller
{
    public function decide(
        AttendanceCorrectionDecisionRequest $request,
        string $tenant,
        string $correctionRequest,
        AttendanceCorrectionRequestService $service,
        TenantContext $tenantContext,
    ): RedirectResponse {
        $actor = $request->user();
        abort_unless($actor instanceof User, 403);

        try {
            $service->decide(
                $tenantContext->current(),
                $actor,
                $correctionRequest,
                $request->validated('decision') === 'approve',
                $request->validated('reason'),
                Carbon::now('UTC')->toDateTimeImmutable(),
            );
        } catch (AttendanceCommandException $exception) {
            throw ValidationException::withMessages(['decision' => match ($exception->errorCode) {
                'CORRECTION_REQUEST_CLOSED' => 'Pengajuan ini sudah diputuskan atau dibatalkan. Muat ulang daftar.',
                default => 'Koreksi tidak dapat disimpan karena catatan absensinya sudah berubah.',
            }]);
        }

        return back(fallback: route('portal.attendance.corrections', ['tenant' => $tenant]));
    }
}

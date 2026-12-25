<?php

namespace App\Http\Controllers;

use App\Http\Requests\SuspendEmployeeAccountRequest;
use App\Models\EmployeeInvitation;
use App\Models\User;
use App\Services\Authentication\AccountManagementException;
use App\Services\Authentication\EmployeeInvitationException;
use App\Services\Authentication\EmployeeInvitationService;
use App\Services\Authentication\EmployeeUserLinkService;
use App\Tenancy\TenantContext;
use Closure;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\ValidationException;

class PortalEmployeeInvitationController extends Controller
{
    public function __construct(
        private readonly EmployeeInvitationService $invitations,
        private readonly TenantContext $tenantContext,
    ) {}

    public function store(Request $request, string $tenant, string $employee): RedirectResponse
    {
        return $this->run($tenant, $employee, fn () => $this->invitations->create(
            $this->tenantContext->current(),
            $employee,
            $this->actor($request),
        ));
    }

    public function resend(Request $request, string $tenant, string $employee, string $invitation): RedirectResponse
    {
        $this->ensureBelongsToEmployee($employee, $invitation);

        return $this->run($tenant, $employee, fn () => $this->invitations->resend(
            $this->tenantContext->current(),
            $invitation,
            $this->actor($request),
        ));
    }

    public function cancel(Request $request, string $tenant, string $employee, string $invitation): RedirectResponse
    {
        $this->ensureBelongsToEmployee($employee, $invitation);

        return $this->run($tenant, $employee, fn () => $this->invitations->cancel(
            $this->tenantContext->current(),
            $invitation,
            $this->actor($request),
        ));
    }

    public function suspend(SuspendEmployeeAccountRequest $request, EmployeeUserLinkService $links, string $tenant, string $employee): RedirectResponse
    {
        return $this->run($tenant, $employee, fn () => $links->suspend(
            $this->tenantContext->current(), $employee, $this->actor($request), $request->validated('reason'),
        ));
    }

    public function restore(Request $request, EmployeeUserLinkService $links, string $tenant, string $employee): RedirectResponse
    {
        return $this->run($tenant, $employee, fn () => $links->restore(
            $this->tenantContext->current(), $employee, $this->actor($request),
        ));
    }

    /**
     * @param  Closure(): mixed  $action
     */
    private function run(string $tenant, string $employee, Closure $action): RedirectResponse
    {
        try {
            $action();
        } catch (EmployeeInvitationException $exception) {
            abort_if($exception->httpStatus === 404, 404);

            throw ValidationException::withMessages(['invitation' => $this->message($exception)])
                ->redirectTo(route('portal.employees.profile', [$tenant, $employee]));
        } catch (AccountManagementException) {
            throw ValidationException::withMessages(['account' => 'Status akun sudah berubah. Periksa status terbaru di bawah.'])
                ->redirectTo(route('portal.employees.profile', [$tenant, $employee]));
        }

        return redirect()->route('portal.employees.profile', [$tenant, $employee]);
    }

    private function ensureBelongsToEmployee(string $employee, string $invitation): void
    {
        abort_unless(EmployeeInvitation::query()
            ->where('tenant_id', $this->tenantContext->current()->getKey())
            ->where('employee_id', $employee)
            ->whereKey($invitation)
            ->exists(), 404);
    }

    private function actor(Request $request): User
    {
        $actor = $request->user();
        abort_unless($actor instanceof User, 403);

        return $actor;
    }

    private function message(EmployeeInvitationException $exception): string
    {
        return match ($exception->errorCode) {
            'EMPLOYEE_NOT_ACTIVE' => 'Hanya karyawan aktif yang dapat diundang.',
            'EMPLOYEE_EMAIL_REQUIRED' => 'Isi email karyawan yang valid sebelum mengirim undangan.',
            'EMPLOYEE_ACCOUNT_ALREADY_LINKED' => 'Karyawan ini sudah memiliki akun aktif.',
            'INVITATION_INVALID' => 'Email karyawan sudah berubah, jadi undangan lama dibatalkan. Kirim undangan baru.',
            'INVITATION_EXPIRED' => 'Undangan sudah kedaluwarsa. Kirim undangan baru.',
            'INVITATION_RESEND_COOLDOWN' => "Tunggu {$exception->retryAfter} detik sebelum mengirim undangan lagi.",
            'INVITATION_RESEND_LIMIT' => 'Batas 3 kali kirim ulang dalam 24 jam tercapai. Coba lagi dalam '
                .max(1, (int) ceil($exception->retryAfter / 3600)).' jam.',
            default => 'Status undangan sudah berubah. Periksa status terbaru di bawah.',
        };
    }
}

<?php

namespace App\Http\Controllers;

use App\Http\Requests\InviteHrUserRequest;
use App\Models\User;
use App\Services\Authentication\AccountManagementException;
use App\Services\Authentication\HrUserService;
use App\Tenancy\TenantContext;
use Closure;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\ValidationException;

class PortalHrUserController extends Controller
{
    public function __construct(
        private readonly HrUserService $hrUsers,
        private readonly TenantContext $tenantContext,
    ) {}

    public function invite(InviteHrUserRequest $request, string $tenant): RedirectResponse
    {
        return $this->run($tenant, fn () => $this->hrUsers->invite(
            $this->tenantContext->current(), $request->validated('email'), $this->actor($request),
        ));
    }

    public function resend(string $tenant, string $invitation): RedirectResponse
    {
        return $this->run($tenant, fn () => $this->hrUsers->resend($this->tenantContext->current(), $invitation));
    }

    public function cancel(string $tenant, string $invitation): RedirectResponse
    {
        return $this->run($tenant, fn () => $this->hrUsers->cancel($this->tenantContext->current(), $invitation));
    }

    public function revoke(Request $request, string $tenant, string $user): RedirectResponse
    {
        return $this->run($tenant, fn () => $this->hrUsers->revoke(
            $this->tenantContext->current(), (int) $user, $this->actor($request),
        ));
    }

    private function run(string $tenant, Closure $action): RedirectResponse
    {
        $page = route('portal.settings', ['tenant' => $tenant]);

        try {
            $action();
        } catch (AccountManagementException $exception) {
            throw ValidationException::withMessages(['email' => match ($exception->errorCode) {
                'EMAIL_ALREADY_MEMBER' => 'Email ini sudah dipakai akun lain di perusahaan ini.',
                'INVITATION_PENDING' => 'Email ini sudah punya undangan yang masih berlaku.',
                'INVITATION_RESEND_COOLDOWN' => 'Tunggu satu menit sebelum mengirim undangan lagi.',
                default => 'Data sudah berubah. Periksa daftar terbaru di bawah.',
            }])->redirectTo($page);
        }

        return redirect()->to($page);
    }

    private function actor(Request $request): User
    {
        $actor = $request->user();
        abort_unless($actor instanceof User, 403);

        return $actor;
    }
}

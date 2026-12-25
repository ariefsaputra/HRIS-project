<?php

namespace App\Http\Controllers;

use App\Http\Requests\ActivateInvitedEmployeeRequest;
use App\Http\Requests\RegisterInvitedEmployeeRequest;
use App\Services\Authentication\AuthenticationService;
use App\Services\Authentication\EmailVerificationService;
use App\Services\Authentication\EmployeeInvitationException;
use App\Services\Authentication\EmployeeInvitationService;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Response;

class EmployeeActivationController extends Controller
{
    public function show(Request $request, EmployeeInvitationService $invitations, string $invitation): Response
    {
        $token = $this->invitationToken($request);
        $state = $token === null ? 'unavailable' : $invitations->activationState($invitation, $token);

        return response()
            ->view('auth.employee-activation', [
                'state' => $state,
                'registerUrl' => $this->invitationUrl($request, 'employee-activation.register', $invitation),
                'activateUrl' => $this->invitationUrl($request, 'employee-activation.activate', $invitation),
            ], $state === 'unavailable' ? Response::HTTP_GONE : Response::HTTP_OK)
            ->header('Cache-Control', 'private, no-store')
            ->header('Referrer-Policy', 'same-origin');
    }

    public function register(
        RegisterInvitedEmployeeRequest $request,
        EmployeeInvitationService $invitations,
        string $invitation,
    ): RedirectResponse {
        $page = redirect()->to($this->invitationUrl($request, 'employee-activation.show', $invitation));
        $token = $this->invitationToken($request);

        if ($token === null || $invitations->activationState($invitation, $token) !== 'open') {
            return $page;
        }

        $invitations->registerFromInvitation(
            $invitation,
            $token,
            $request->validated('name'),
            $request->validated('password'),
        );

        return $page->with('registered', true);
    }

    public function activate(
        ActivateInvitedEmployeeRequest $request,
        EmployeeInvitationService $invitations,
        AuthenticationService $authentication,
        EmailVerificationService $verification,
        string $invitation,
    ): RedirectResponse {
        $page = redirect()->to($this->invitationUrl($request, 'employee-activation.show', $invitation));
        $token = $this->invitationToken($request);

        if ($token === null || $invitations->activationState($invitation, $token) !== 'open') {
            return $page;
        }

        $email = $request->validated('email');
        $user = $authentication->userForCredentials($email, $request->validated('password'));

        if ($user === null) {
            return $this->activationError($page, $email, 'Email atau kata sandi tidak sesuai.');
        }

        if (! $user->hasVerifiedEmail()) {
            // Satu tautan baru per lima menit, walaupun tombol ditekan berulang kali.
            $verification->requestResend($email, 'employee-activation-'.intdiv(now()->getTimestamp(), 300));

            return $this->activationError(
                $page,
                $email,
                'Email Anda belum diverifikasi. Kami mengirim tautan verifikasi baru. Buka tautan itu, lalu coba lagi di sini.',
            );
        }

        try {
            $invitations->accept($invitation, $token, $user);
        } catch (EmployeeInvitationException $exception) {
            return $this->activationError($page, $email, match ($exception->errorCode) {
                'INVITATION_EMAIL_MISMATCH' => 'Undangan ini dikirim ke alamat email lain. Masuk dengan email yang menerima undangan.',
                'EMPLOYEE_NOT_ACTIVE' => 'Data karyawan Anda belum aktif. Hubungi HR perusahaan Anda.',
                'EMPLOYEE_ACCOUNT_ALREADY_LINKED' => 'Akun atau data karyawan ini sudah terhubung. Hubungi HR perusahaan Anda.',
                default => 'Akun ini tidak bisa memakai undangan tersebut. Hubungi HR perusahaan Anda.',
            });
        }

        return $page;
    }

    private function activationError(RedirectResponse $page, string $email, string $message): RedirectResponse
    {
        return $page->withInput(['email' => $email])->withErrors(['email' => $message], 'activate');
    }

    private function invitationUrl(Request $request, string $route, string $invitation): string
    {
        return route($route, ['invitation' => $invitation, ...$request->query()], false);
    }

    /**
     * @return array{expires: int, token_version: int, signing_key_version: int, signature: string}|null
     */
    private function invitationToken(Request $request): ?array
    {
        $token = [];

        foreach (['expires', 'token_version', 'signing_key_version'] as $field) {
            $value = filter_var($request->query($field), FILTER_VALIDATE_INT, ['options' => ['min_range' => 1]]);

            if ($value === false) {
                return null;
            }

            $token[$field] = $value;
        }

        $signature = $request->query('signature');

        return is_string($signature) ? [...$token, 'signature' => $signature] : null;
    }
}

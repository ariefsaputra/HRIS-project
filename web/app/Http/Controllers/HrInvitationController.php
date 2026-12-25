<?php

namespace App\Http\Controllers;

use App\Http\Requests\AcceptHrInvitationRequest;
use App\Services\Authentication\AccountManagementException;
use App\Services\Authentication\AuthenticationService;
use App\Services\Authentication\HrUserService;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Response;

class HrInvitationController extends Controller
{
    public function __construct(private readonly HrUserService $hrUsers) {}

    public function show(string $invitation, string $token): Response
    {
        $open = $this->hrUsers->findOpen($invitation, $token);

        return response()
            ->view('auth.hr-invitation', [
                'invitation' => $open,
                'hasAccount' => $open !== null && $this->hrUsers->hasAccount($open),
                'acceptUrl' => route('hr-invitation.accept', [$invitation, $token], false),
            ], $open === null && ! session('accepted') ? Response::HTTP_GONE : Response::HTTP_OK)
            ->header('Cache-Control', 'private, no-store')
            ->header('Referrer-Policy', 'same-origin');
    }

    public function accept(
        AcceptHrInvitationRequest $request,
        AuthenticationService $authentication,
        string $invitation,
        string $token,
    ): RedirectResponse {
        $page = redirect()->route('hr-invitation.show', [$invitation, $token]);

        try {
            $accepted = $this->hrUsers->accept(
                $invitation, $token, $request->validated('name'), $request->validated('password'), $authentication,
            );
        } catch (AccountManagementException $exception) {
            return $exception->errorCode === 'EMAIL_ALREADY_MEMBER'
                ? $page->withErrors(['password' => 'Email ini sudah dipakai akun lain di perusahaan yang sama. Hubungi pemilik perusahaan.'])
                : $page;
        }

        return $accepted
            ? $page->with('accepted', true)
            : $page->withErrors(['password' => 'Kata sandi tidak sesuai dengan akun Orvanta Anda.']);
    }
}

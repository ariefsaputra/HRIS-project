<?php

namespace App\Http\Controllers;

use App\Http\Requests\Api\V1\ResendVerificationRequest;
use App\Http\Requests\RegisterCompanyRequest;
use App\Services\Authentication\AuthenticationService;
use App\Services\Authentication\EmailVerificationService;
use App\Services\Captcha\Turnstile;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Inertia\Inertia;
use Inertia\Response;

class PortalRegistrationController extends Controller
{
    private const SESSION_EMAIL = 'registration_email';

    public function create(Request $request, Turnstile $turnstile): Response|RedirectResponse
    {
        if ($request->user() !== null) {
            return redirect()->route('login');
        }

        return Inertia::render('Portal/Register', [
            'registerUrl' => route('registration.store'),
            'loginUrl' => route('login'),
            'timezones' => RegisterCompanyRequest::TIMEZONES,
            'captchaSiteKey' => $turnstile->siteKey(),
        ]);
    }

    public function store(RegisterCompanyRequest $request, AuthenticationService $authentication): RedirectResponse
    {
        $authentication->register($request->safe(['name', 'email', 'password', 'tenant_name', 'timezone']));

        // Hasilnya sama untuk email yang sudah terdaftar, agar keberadaan akun tidak bocor.
        $request->session()->put(self::SESSION_EMAIL, $request->validated('email'));

        return redirect()->route('registration.sent');
    }

    public function sent(Request $request): Response|RedirectResponse
    {
        $email = $request->session()->get(self::SESSION_EMAIL);

        if (! is_string($email)) {
            return redirect()->route('registration.create');
        }

        return Inertia::render('Portal/RegisterSent', [
            'email' => $email,
            'resent' => $request->session()->get('resent') === true,
            'resendUrl' => route('registration.resend'),
            'registerUrl' => route('registration.create'),
            'loginUrl' => route('login'),
            'forgotPasswordUrl' => route('password.request'),
        ]);
    }

    public function resend(ResendVerificationRequest $request, EmailVerificationService $verification): RedirectResponse
    {
        $verification->requestResend($request->validated('email'), null);

        return redirect()->route('registration.sent')->with('resent', true);
    }
}

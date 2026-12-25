<?php

namespace App\Http\Controllers;

use App\Http\Requests\ForgotPasswordRequest;
use App\Http\Requests\ResetPasswordRequest;
use App\Services\Authentication\PasswordService;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Response;
use Illuminate\Support\Facades\Auth;

class PasswordResetController extends Controller
{
    public function __construct(private readonly PasswordService $passwords) {}

    public function request(): Response
    {
        return $this->page('auth.forgot-password');
    }

    public function send(ForgotPasswordRequest $request): RedirectResponse
    {
        $this->passwords->requestReset($request->validated('email'));

        return redirect()->route('password.request')->with('requested', true);
    }

    public function show(Request $request, string $token): Response
    {
        return $this->page('auth.reset-password', [
            'token' => $token,
            'email' => $request->string('email')->toString(),
        ]);
    }

    public function update(ResetPasswordRequest $request): RedirectResponse
    {
        if (! $this->passwords->reset($request->safe(['email', 'token', 'password']))) {
            return back()->withErrors([
                'token' => 'Tautan ini sudah dipakai atau kedaluwarsa. Minta tautan baru.',
            ]);
        }

        // Browser ini mungkin masih menyimpan sesi dengan kata sandi lama.
        Auth::guard('web')->logoutCurrentDevice();
        $request->session()->invalidate();
        $request->session()->regenerateToken();

        return redirect()->route('password.done');
    }

    public function done(): Response
    {
        return $this->page('auth.password-done');
    }

    /**
     * @param  array<string, string>  $data
     */
    private function page(string $view, array $data = []): Response
    {
        return response()->view($view, $data)
            ->header('Cache-Control', 'private, no-store')
            ->header('Referrer-Policy', 'same-origin');
    }
}

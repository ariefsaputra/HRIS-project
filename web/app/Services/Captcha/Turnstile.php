<?php

namespace App\Services\Captcha;

use Illuminate\Http\Client\ConnectionException;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;

/** Checks Cloudflare Turnstile tokens. */
class Turnstile
{
    private const VERIFY_URL = 'https://challenges.cloudflare.com/turnstile/v0/siteverify';

    /** Error codes caused by the visitor's token. Any other code is a problem on our side or Cloudflare's. */
    private const TOKEN_ERRORS = ['missing-input-response', 'invalid-input-response', 'timeout-or-duplicate'];

    public function isEnabled(): bool
    {
        return filled(config('captcha.turnstile.site_key')) && filled(config('captcha.turnstile.secret_key'));
    }

    /** The public key for the widget, or null while the captcha is off. */
    public function siteKey(): ?string
    {
        return $this->isEnabled() ? (string) config('captcha.turnstile.site_key') : null;
    }

    /** A token is valid once, so call this only when the rest of the request is valid. */
    public function verify(string $token): CaptchaResult
    {
        try {
            $response = Http::asForm()->connectTimeout(5)->timeout(10)->post(self::VERIFY_URL, [
                'secret' => (string) config('captcha.turnstile.secret_key'),
                'response' => $token,
            ]);
        } catch (ConnectionException) {
            Log::error('Turnstile could not be reached.');

            return CaptchaResult::Unavailable;
        }

        if ($response->successful() && $response->json('success') === true) {
            return CaptchaResult::Passed;
        }

        $codes = array_filter((array) $response->json('error-codes'), is_string(...));

        if ($codes !== [] && array_diff($codes, self::TOKEN_ERRORS) === []) {
            return CaptchaResult::Rejected;
        }

        Log::error('Turnstile verification failed.', ['status' => $response->status(), 'error_codes' => array_values($codes)]);

        return CaptchaResult::Unavailable;
    }
}

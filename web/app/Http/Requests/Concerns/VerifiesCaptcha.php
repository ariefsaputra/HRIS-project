<?php

namespace App\Http\Requests\Concerns;

use App\Services\Captcha\CaptchaResult;
use App\Services\Captcha\Turnstile;
use Illuminate\Validation\Validator;

/** Requires a valid `captcha_token` while the captcha is on. */
trait VerifiesCaptcha
{
    /**
     * @return array<string, array<int, string>>
     */
    protected function captchaRules(): array
    {
        return app(Turnstile::class)->isEnabled()
            ? ['captcha_token' => ['bail', 'required', 'string', 'max:2048']]
            : [];
    }

    /**
     * @return array<int, callable(Validator): void>
     */
    public function after(Turnstile $turnstile): array
    {
        return [function (Validator $validator) use ($turnstile): void {
            // A token works once, so it is not spent on a request that fails anyway.
            if (! $turnstile->isEnabled() || $validator->errors()->isNotEmpty()) {
                return;
            }

            $result = $turnstile->verify((string) $this->input('captcha_token'));

            if ($result !== CaptchaResult::Passed) {
                $validator->errors()->add('captcha_token', $this->captchaMessage($result));
            }
        }];
    }

    protected function captchaMessage(CaptchaResult $result): string
    {
        return $result === CaptchaResult::Rejected
            ? 'The captcha is invalid or has expired. Please try again.'
            : 'The captcha could not be checked. Please try again later.';
    }
}

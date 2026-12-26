<?php

namespace App\Http\Requests;

use App\Http\Requests\Concerns\VerifiesCaptcha;
use App\Services\Captcha\CaptchaResult;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Support\Str;
use Illuminate\Validation\Rule;
use Illuminate\Validation\Rules\Password;

class RegisterCompanyRequest extends FormRequest
{
    use VerifiesCaptcha;

    public const TIMEZONES = [
        'Asia/Jakarta' => 'WIB (Jakarta)',
        'Asia/Makassar' => 'WITA (Makassar)',
        'Asia/Jayapura' => 'WIT (Jayapura)',
    ];

    public function authorize(): bool
    {
        return true;
    }

    protected function prepareForValidation(): void
    {
        if ($this->has('email')) {
            $this->merge(['email' => Str::lower(trim($this->string('email')->toString()))]);
        }
    }

    /**
     * @return array<string, array<int, mixed>>
     */
    public function rules(): array
    {
        return [
            'tenant_name' => ['required', 'string', 'max:255'],
            'timezone' => ['required', 'string', Rule::in(array_keys(self::TIMEZONES))],
            'name' => ['required', 'string', 'max:255'],
            'email' => ['required', 'string', 'email', 'max:255'],
            'password' => ['required', 'string', 'max:255', Password::min(12), 'confirmed'],
            ...$this->captchaRules(),
        ];
    }

    /**
     * @return array<string, string>
     */
    public function messages(): array
    {
        return [
            'tenant_name.required' => 'Isi nama perusahaan.',
            'tenant_name.max' => 'Nama perusahaan maksimal 255 karakter.',
            'timezone.*' => 'Pilih zona waktu perusahaan.',
            'name.required' => 'Isi nama Anda.',
            'name.max' => 'Nama maksimal 255 karakter.',
            'email.*' => 'Isi alamat email yang valid.',
            'password.required' => 'Isi kata sandi.',
            'password.min' => 'Kata sandi minimal 12 karakter.',
            'password.max' => 'Kata sandi maksimal 255 karakter.',
            'password.confirmed' => 'Ulangi kata sandi yang sama.',
            'captcha_token.*' => 'Selesaikan verifikasi keamanan terlebih dahulu.',
        ];
    }

    protected function captchaMessage(CaptchaResult $result): string
    {
        return $result === CaptchaResult::Rejected
            ? 'Verifikasi keamanan gagal atau kedaluwarsa. Silakan ulangi.'
            : 'Verifikasi keamanan sedang bermasalah. Coba lagi beberapa saat lagi.';
    }
}

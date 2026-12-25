<?php

namespace App\Http\Requests;

use App\Services\Authentication\HrUserService;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rules\Password;

class AcceptHrInvitationRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    /**
     * @return array<string, array<int, mixed>>
     */
    public function rules(HrUserService $hrUsers): array
    {
        $invitation = $hrUsers->findOpen((string) $this->route('invitation'), (string) $this->route('token'));

        if ($invitation !== null && $hrUsers->hasAccount($invitation)) {
            return [
                'name' => ['exclude'],
                'password' => ['required', 'string', 'max:255'],
            ];
        }

        return [
            'name' => ['required', 'string', 'max:255'],
            'password' => ['required', 'string', 'max:255', Password::min(12), 'confirmed'],
        ];
    }

    /**
     * @return array<string, string>
     */
    public function messages(): array
    {
        return [
            'name.*' => 'Isi nama lengkap Anda, maksimal 255 karakter.',
            'password.required' => 'Isi kata sandi.',
            'password.min' => 'Kata sandi minimal 12 karakter.',
            'password.max' => 'Kata sandi maksimal 255 karakter.',
            'password.confirmed' => 'Ulangi kata sandi yang sama.',
        ];
    }
}

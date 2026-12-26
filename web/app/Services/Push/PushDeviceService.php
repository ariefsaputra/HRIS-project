<?php

namespace App\Services\Push;

use App\Models\PushDevice;
use App\Models\User;
use Illuminate\Support\Facades\DB;
use Laravel\Sanctum\PersonalAccessToken;

class PushDeviceService
{
    /** A phone keeps one registration, held by the session that registered it last. */
    public function register(User $user, PersonalAccessToken $session, string $fid): void
    {
        $hash = hash('sha256', $fid);
        $registration = [
            'user_id' => $user->getKey(), 'personal_access_token_id' => $session->getKey(), 'fid_hash' => $hash,
        ];
        if (PushDevice::query()->where($registration)->exists()) {
            return;
        }
        DB::transaction(function () use ($registration, $fid): void {
            PushDevice::query()->where('fid_hash', $registration['fid_hash'])
                ->orWhere('personal_access_token_id', $registration['personal_access_token_id'])->delete();
            PushDevice::query()->create([...$registration, 'fid' => $fid]);
        }, attempts: 3);
    }
}

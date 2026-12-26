<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\RegisterPushDeviceRequest;
use App\Models\User;
use App\Services\Push\PushDeviceService;
use Illuminate\Auth\AuthenticationException;
use Illuminate\Http\Response;
use Laravel\Sanctum\PersonalAccessToken;

class PushDeviceController extends Controller
{
    public function update(RegisterPushDeviceRequest $request, PushDeviceService $devices): Response
    {
        $user = $request->user();
        $session = $user instanceof User ? $user->currentAccessToken() : null;

        if (! $session instanceof PersonalAccessToken) {
            throw new AuthenticationException('A personal access token is required.');
        }

        $devices->register($user, $session, $request->validated('fid'));

        return response()->noContent();
    }
}

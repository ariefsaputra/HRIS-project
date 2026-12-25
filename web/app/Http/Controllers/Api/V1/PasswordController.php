<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\ChangePasswordRequest;
use App\Http\Requests\Api\V1\ForgotPasswordRequest;
use App\Http\Requests\Api\V1\ResetPasswordRequest;
use App\Models\User;
use App\Services\Authentication\PasswordService;
use Illuminate\Auth\AuthenticationException;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Response;
use Laravel\Sanctum\PersonalAccessToken;

class PasswordController extends Controller
{
    public function __construct(private readonly PasswordService $passwords) {}

    public function forgot(ForgotPasswordRequest $request): JsonResponse
    {
        $this->passwords->requestReset($request->validated('email'));

        return response()->json([
            'message' => 'If this email can reset its password, instructions will be sent.',
        ], Response::HTTP_ACCEPTED);
    }

    public function reset(ResetPasswordRequest $request): JsonResponse|Response
    {
        if (! $this->passwords->reset($request->safe(['email', 'token', 'password']))) {
            return response()->json([
                'message' => 'This password reset link is invalid or has expired.',
                'code' => 'RESET_TOKEN_INVALID',
            ], Response::HTTP_UNPROCESSABLE_ENTITY);
        }

        return response()->noContent();
    }

    public function change(ChangePasswordRequest $request): Response
    {
        $user = $request->user();
        if (! $user instanceof User) {
            throw new AuthenticationException;
        }

        $token = $user->currentAccessToken();
        $this->passwords->change(
            $user,
            $request->validated('current_password'),
            $request->validated('password'),
            $token instanceof PersonalAccessToken ? (int) $token->getKey() : null,
        );

        return response()->noContent();
    }
}

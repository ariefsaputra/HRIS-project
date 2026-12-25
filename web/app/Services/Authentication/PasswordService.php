<?php

namespace App\Services\Authentication;

use App\Jobs\SendPasswordChangedEmail;
use App\Jobs\SendPasswordResetEmail;
use App\Models\User;
use App\Notifications\PasswordChangedNotification;
use App\Notifications\ResetPasswordNotification;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Password;
use Illuminate\Support\Str;

class PasswordService
{
    public function __construct(private readonly EmailOutboxQueue $queue) {}

    /**
     * Queue the same job for known and unknown addresses, so that neither the
     * response nor its timing reveals whether an account exists.
     */
    public function requestReset(string $email): void
    {
        $user = User::query()->where('email', $email)->first();

        $this->queue->connection()->push(new SendPasswordResetEmail(
            $user !== null && $this->canReset($user) ? (int) $user->getKey() : null,
        ));
    }

    public function sendResetLink(int $userId): void
    {
        $user = User::query()->find($userId);

        if ($user === null || ! $this->canReset($user)) {
            return;
        }

        $user->notify(new ResetPasswordNotification(
            route('password.reset', ['token' => Password::createToken($user), 'email' => $user->email]),
        ));
    }

    /**
     * @param  array{email: string, token: string, password: string}  $credentials
     */
    public function reset(array $credentials): bool
    {
        return DB::transaction(function () use ($credentials): bool {
            $user = User::query()->where('email', $credentials['email'])->lockForUpdate()->first();

            if ($user === null || ! $this->canReset($user) || ! Password::tokenExists($user, $credentials['token'])) {
                return false;
            }

            $this->store($user, $credentials['password'], null);

            return true;
        });
    }

    /**
     * @throws AccountManagementException
     */
    public function change(User $user, string $currentPassword, string $newPassword, ?int $keepTokenId): void
    {
        DB::transaction(function () use ($user, $currentPassword, $newPassword, $keepTokenId): void {
            $account = User::query()->lockForUpdate()->findOrFail($user->getKey());

            if (! Hash::check($currentPassword, $account->password)) {
                throw new AccountManagementException('CURRENT_PASSWORD_INVALID', 422, 'The current password is incorrect.');
            }

            $this->store($account, $newPassword, $keepTokenId);
        });
    }

    private function canReset(User $user): bool
    {
        return $user->isActive() && $user->hasVerifiedEmail();
    }

    /**
     * A new password ends every other session on every device.
     */
    private function store(User $user, string $password, ?int $keepTokenId): void
    {
        $user->forceFill(['password' => $password, 'remember_token' => Str::random(60)])->save();
        $user->tokens()
            ->when($keepTokenId !== null, fn ($tokens) => $tokens->whereKeyNot($keepTokenId))
            ->delete();
        Password::deleteToken($user);

        if (config('session.driver') === 'database') {
            DB::connection(config('session.connection'))
                ->table((string) config('session.table'))
                ->where('user_id', $user->getKey())
                ->delete();
        }

        $this->queue->connection()->push(new SendPasswordChangedEmail((int) $user->getKey()));
    }

    public function sendChangedNotice(int $userId): void
    {
        User::query()->find($userId)?->notify(new PasswordChangedNotification);
    }
}

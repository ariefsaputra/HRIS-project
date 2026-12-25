<?php

namespace App\Jobs;

use App\Services\Authentication\PasswordService;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Support\Facades\Log;
use RuntimeException;
use Throwable;

/**
 * Carries no reset token: the link is made when the email is sent.
 */
class SendPasswordResetEmail implements ShouldQueue
{
    public int $tries = 5;

    public int $timeout;

    public int $backoff = 60;

    public function __construct(public readonly ?int $userId)
    {
        $this->timeout = (int) config('email_outbox.worker_timeout_seconds');
    }

    public function handle(PasswordService $passwords): void
    {
        if ($this->userId === null) {
            return;
        }

        try {
            $passwords->sendResetLink($this->userId);
        } catch (Throwable) {
            // The provider's message can hold the recipient address.
            throw new RuntimeException('Password reset email delivery failed.');
        }
    }

    public function failed(?Throwable $exception): void
    {
        Log::error('Password reset email failed.', ['user_id' => $this->userId]);
    }
}

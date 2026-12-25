<?php

namespace App\Jobs;

use App\Services\Authentication\PasswordService;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Support\Facades\Log;
use RuntimeException;
use Throwable;

class SendPasswordChangedEmail implements ShouldQueue
{
    public int $tries = 5;

    public int $timeout;

    public int $backoff = 60;

    public function __construct(public readonly int $userId)
    {
        $this->timeout = (int) config('email_outbox.worker_timeout_seconds');
    }

    public function handle(PasswordService $passwords): void
    {
        try {
            $passwords->sendChangedNotice($this->userId);
        } catch (Throwable) {
            // The provider's message can hold the recipient address.
            throw new RuntimeException('Password change email delivery failed.');
        }
    }

    public function failed(?Throwable $exception): void
    {
        Log::error('Password change email failed.', ['user_id' => $this->userId]);
    }
}

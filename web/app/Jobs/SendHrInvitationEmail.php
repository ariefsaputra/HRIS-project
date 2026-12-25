<?php

namespace App\Jobs;

use App\Services\Authentication\HrUserService;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Support\Facades\Log;
use RuntimeException;
use Throwable;

/**
 * Carries no invitation token: the link is made when the email is sent.
 */
class SendHrInvitationEmail implements ShouldQueue
{
    public int $tries = 5;

    public int $timeout;

    public int $backoff = 60;

    public function __construct(public readonly string $invitationId)
    {
        $this->timeout = (int) config('email_outbox.worker_timeout_seconds');
    }

    public function handle(HrUserService $hrUsers): void
    {
        try {
            $hrUsers->deliver($this->invitationId);
        } catch (Throwable) {
            // The provider's message can hold the recipient address.
            throw new RuntimeException('HR invitation email delivery failed.');
        }
    }

    public function failed(?Throwable $exception): void
    {
        Log::error('HR invitation email failed.', ['invitation_id' => $this->invitationId]);
    }
}

<?php

namespace App\Jobs;

use App\Services\OperationalNotificationService;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Support\Facades\Log;
use Throwable;

/** One job per phone, so a retry never repeats a message on the employee's other phones. */
class SendPushNotification implements ShouldQueue
{
    public int $tries = 5;

    public int $timeout;

    /** @var list<int> */
    public array $backoff = [60, 300, 900, 3600];

    public function __construct(public readonly string $notificationId, public readonly string $deviceId)
    {
        $this->timeout = (int) config('email_outbox.worker_timeout_seconds');
    }

    public function handle(OperationalNotificationService $service): void
    {
        $service->deliverPush($this->notificationId, $this->deviceId);
    }

    public function failed(?Throwable $exception): void
    {
        Log::error('Push notification failed.', [
            'notification_id' => $this->notificationId, 'reason' => $exception?->getMessage(),
        ]);
    }
}

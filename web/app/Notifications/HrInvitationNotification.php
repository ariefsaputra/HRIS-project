<?php

namespace App\Notifications;

use Illuminate\Notifications\Messages\MailMessage;
use Illuminate\Notifications\Notification;

class HrInvitationNotification extends Notification
{
    public function __construct(
        private readonly string $company,
        private readonly string $invitationUrl,
        private readonly \DateTimeInterface $expiresAt,
    ) {}

    /**
     * @return array<int, string>
     */
    public function via(object $notifiable): array
    {
        return ['mail'];
    }

    public function toMail(object $notifiable): MailMessage
    {
        return (new MailMessage)
            ->subject('Undangan sebagai pengguna HR di Orvanta')
            ->greeting('Halo,')
            ->line("Anda diundang menjadi pengguna HR untuk {$this->company}.")
            ->action('Terima undangan', $this->invitationUrl)
            ->line('Undangan ini berlaku sampai '.$this->expiresAt->format('d-m-Y H:i').' UTC.')
            ->line('Abaikan email ini jika Anda tidak menunggu undangan.')
            ->salutation('Orvanta');
    }
}

<?php

namespace App\Notifications;

use Illuminate\Notifications\Messages\MailMessage;
use Illuminate\Notifications\Notification;

class EmployeeInvitationNotification extends Notification
{
    public function __construct(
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
            ->subject('Undangan akun karyawan Orvanta')
            ->greeting('Halo,')
            ->line('Perusahaan Anda mengundang Anda memakai aplikasi karyawan Orvanta.')
            ->action('Aktifkan akun', $this->invitationUrl)
            ->line('Undangan ini berlaku sampai '.$this->expiresAt->format('d-m-Y H:i').' UTC.')
            ->line('Abaikan email ini jika Anda tidak menunggu undangan.')
            ->salutation('Orvanta');
    }

    /**
     * @return array<string, never>
     */
    public function toArray(object $notifiable): array
    {
        return [];
    }
}

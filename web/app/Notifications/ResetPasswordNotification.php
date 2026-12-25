<?php

namespace App\Notifications;

use Illuminate\Notifications\Messages\MailMessage;
use Illuminate\Notifications\Notification;

class ResetPasswordNotification extends Notification
{
    public function __construct(private readonly string $resetUrl) {}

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
            ->subject('Atur ulang kata sandi Orvanta')
            ->greeting('Halo,')
            ->line('Kami menerima permintaan untuk mengatur ulang kata sandi akun Orvanta Anda.')
            ->action('Atur ulang kata sandi', $this->resetUrl)
            ->line('Tautan ini berlaku '.config('auth.passwords.users.expire').' menit dan hanya bisa dipakai sekali.')
            ->line('Abaikan email ini jika Anda tidak memintanya. Kata sandi Anda tidak berubah.')
            ->salutation('Orvanta');
    }
}

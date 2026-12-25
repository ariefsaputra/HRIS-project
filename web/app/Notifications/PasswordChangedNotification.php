<?php

namespace App\Notifications;

use Illuminate\Notifications\Messages\MailMessage;
use Illuminate\Notifications\Notification;

class PasswordChangedNotification extends Notification
{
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
            ->subject('Kata sandi Orvanta Anda berubah')
            ->greeting('Halo,')
            ->line('Kata sandi akun Orvanta Anda baru saja diubah. Perangkat lain sudah dikeluarkan dari akun.')
            ->line('Jika ini bukan Anda, segera atur ulang kata sandi.')
            ->action('Atur ulang kata sandi', route('password.request'))
            ->salutation('Orvanta');
    }
}

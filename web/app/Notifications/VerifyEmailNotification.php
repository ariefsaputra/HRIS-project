<?php

namespace App\Notifications;

use App\Models\User;
use App\Services\Authentication\EmailVerificationService;
use Illuminate\Bus\Queueable;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Notifications\Messages\MailMessage;
use Illuminate\Notifications\Notification;
use LogicException;

class VerifyEmailNotification extends Notification implements ShouldQueue
{
    use Queueable;

    public function __construct()
    {
        $this->afterCommit();
    }

    public function via(object $notifiable): array
    {
        return ['mail'];
    }

    public function toMail(object $notifiable): MailMessage
    {
        if (! $notifiable instanceof User) {
            throw new LogicException('Email verification notifications require a user.');
        }

        $url = app(EmailVerificationService::class)->verificationUrl($notifiable);

        return (new MailMessage)
            ->subject('Verifikasi email akun Orvanta')
            ->greeting('Verifikasi email Anda')
            ->line('Pastikan alamat email ini milik Anda agar akun Anda bisa dipakai.')
            ->action('Verifikasi email', $url)
            ->line('Tautan ini berlaku 60 menit dan hanya bisa dipakai sekali.')
            ->salutation('Orvanta');
    }
}

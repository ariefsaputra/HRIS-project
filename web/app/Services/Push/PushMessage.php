<?php

namespace App\Services\Push;

use App\Models\CompanyProfile;
use App\Models\OperationalNotification;
use Carbon\CarbonImmutable;

/** The lock screen text of a notification. Amounts and reasons stay inside the app. */
class PushMessage
{
    /** Events that reach the recipient's phone; the others stay in the app inbox and email. */
    public const EVENTS = [
        'announcement_published', 'announcement_reminder', 'announcement_cancelled',
        'leave_approval_needed', 'leave_decided', 'overtime_approval_needed', 'overtime_decided', 'payslip_published',
    ];

    private const ANNOUNCEMENT_TYPES = [
        'announcement' => 'Pengumuman', 'reminder' => 'Pengingat', 'meeting' => 'Meeting', 'visit' => 'Kunjungan',
        'other' => 'Informasi',
    ];

    private const LIFETIME_SECONDS = 86400;

    /** @return array<string, mixed>|null null when the message should not be sent (anymore) */
    public static function for(OperationalNotification $notification, string $fid): ?array
    {
        if (! in_array($notification->event_type, self::EVENTS, true)) {
            return null;
        }
        $lifetime = self::LIFETIME_SECONDS;
        if ($notification->event_type === 'announcement_reminder') {
            $lifetime = min($lifetime, CarbonImmutable::parse($notification->details['starts_at'])->getTimestamp() - now()->getTimestamp());
            if ($lifetime <= 0) {
                return null;
            }
        }
        [$title, $body] = self::text($notification);

        return [
            'fid' => $fid,
            'notification' => ['title' => $title, 'body' => $body],
            'data' => [
                'notification_id' => $notification->id,
                'tenant_id' => $notification->tenant_id,
                'event_type' => $notification->event_type,
                'subject_id' => $notification->subject_id,
            ],
            // The tag makes a retried delivery replace the first one instead of showing twice.
            'android' => [
                'priority' => 'HIGH', 'ttl' => $lifetime.'s', 'notification' => ['tag' => $notification->id],
            ],
        ];
    }

    /** @return array{string, string} */
    private static function text(OperationalNotification $notification): array
    {
        $details = $notification->details;
        $outcome = ($details['status'] ?? null) === 'approved' ? 'disetujui' : 'ditolak';

        return match ($notification->event_type) {
            'announcement_published' => [
                self::ANNOUNCEMENT_TYPES[$details['type']], $details['title'],
            ],
            'announcement_reminder' => ['Pengingat', $details['title'].', '.self::localStart($notification)],
            'announcement_cancelled' => ['Dibatalkan', $details['title']],
            'leave_approval_needed' => ['Cuti', 'Pengajuan cuti menunggu keputusan Anda.'],
            'overtime_approval_needed' => ['Lembur', 'Pengajuan lembur menunggu keputusan Anda.'],
            'leave_decided' => ['Cuti', "Pengajuan cuti Anda {$outcome}."],
            'overtime_decided' => ['Lembur', "Pengajuan lembur Anda {$outcome}."],
            'payslip_published' => [
                'Slip gaji',
                'Slip gaji '.CarbonImmutable::parse($details['period'].'-01')->locale('id')->translatedFormat('F Y').' sudah terbit.',
            ],
        };
    }

    private static function localStart(OperationalNotification $notification): string
    {
        $timezone = CompanyProfile::query()->where('tenant_id', $notification->tenant_id)->value('timezone');

        return CarbonImmutable::parse($notification->details['starts_at'])->setTimezone($timezone)->format('d/m/Y H.i');
    }
}

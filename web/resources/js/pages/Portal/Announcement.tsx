import { Link, useForm } from '@inertiajs/react';
import { announcementTypes, audienceLabel, schedule, type AnnouncementRow } from '../../PortalAnnouncements';
import { formatDateTime } from '../../PortalApprovals';
import { Errors, Pager, type Paginated } from '../../PortalForm';
import PortalLayout, { panelClass, type PortalPageProps } from '../../PortalLayout';
import { PageHeading, StatusBadge } from '../../PortalPreview';

type Props = PortalPageProps & {
    companyName: string;
    backUrl: string;
    announcement: AnnouncementRow & { body: string; timezone: string; remind_at: string | null; reminded_at: string | null; cancel_url: string | null };
    recipients: Paginated<{ id: string; employee_name: string; employee_number: string; read_at: string | null; has_account: boolean }>;
};

export default function Announcement(props: Props) {
    const { announcement, recipients } = props;
    const cancel = useForm({});
    const { timezone } = announcement;
    const details: [string, string | null][] = [
        ['Waktu', schedule(announcement, timezone)],
        ['Lokasi', announcement.location],
        ['Penerima', audienceLabel(announcement)],
        ['Pengingat', announcement.reminded_at ? `Terkirim ${formatDateTime(announcement.reminded_at, timezone)}` : announcement.remind_at && !announcement.cancelled ? `Dijadwalkan ${formatDateTime(announcement.remind_at, timezone)}` : null],
        ['Dikirim', `${formatDateTime(announcement.created_at, timezone)}${announcement.sender_name ? ` oleh ${announcement.sender_name}` : ''}`],
    ];

    function confirmCancel() {
        if (announcement.cancel_url && window.confirm('Batalkan pesan ini? Semua penerima akan diberi tahu.')) {
            cancel.post(announcement.cancel_url, { preserveScroll: true });
        }
    }

    return <PortalLayout {...props} active="announcements" title="Pengumuman">
        <PageHeading eyebrow={announcementTypes[announcement.type]} title={announcement.title} description={props.companyName} />
        <Link href={props.backUrl} className="mt-3 inline-block text-xs font-semibold text-[#28744d]">← Kembali ke pengumuman</Link>
        <section className={`${panelClass} mt-6`} aria-label="Isi pesan">
            {announcement.cancelled && <div className="mb-4"><StatusBadge tone="red">Dibatalkan</StatusBadge></div>}
            <p className="text-sm leading-6 break-words whitespace-pre-line text-[#34473b]">{announcement.body}</p>
            <dl className="mt-5 grid gap-4 border-t border-[#edf1ed] pt-4 text-xs sm:grid-cols-2">{details.map(([label, value]) => value && <div key={label}><dt className="font-semibold text-[#8a9990]">{label}</dt><dd className="mt-1 break-words text-[#34473b]">{value}</dd></div>)}</dl>
            <Errors errors={cancel.errors} />
            {announcement.cancel_url && <button type="button" onClick={confirmCancel} disabled={cancel.processing} className="mt-5 rounded-xl border border-[#ecd3d1] px-5 py-2.5 text-xs font-semibold text-[#ae514b] disabled:opacity-60">{cancel.processing ? 'Membatalkan...' : 'Batalkan pesan'}</button>}
        </section>
        <section className={`${panelClass} mt-4 !p-0`} aria-labelledby="recipients-title">
            <div className="border-b border-[#edf1ed] p-5"><h2 id="recipients-title" className="font-heading text-base font-bold">Penerima</h2><p className="mt-1 text-xs text-[#9aa79e]">{announcement.read_count} dari {announcement.recipient_count} sudah membaca</p></div>
            <ul className="divide-y divide-[#f0f3ef]">{recipients.data.map((recipient) => <li key={recipient.id} className="flex flex-wrap items-center justify-between gap-3 px-5 py-3 text-xs"><div><p className="font-semibold text-[#34473b]">{recipient.employee_name}</p><p className="mt-1 text-[11px] text-[#9aa79e]">{recipient.employee_number}</p></div>
                {recipient.read_at ? <StatusBadge>Dibaca {formatDateTime(recipient.read_at, timezone)}</StatusBadge> : recipient.has_account ? <StatusBadge tone="amber">Belum dibaca</StatusBadge> : <StatusBadge tone="neutral">Belum punya akun aktif</StatusBadge>}
            </li>)}</ul>
            <Pager page={recipients} />
        </section>
    </PortalLayout>;
}

import { router } from '@inertiajs/react';
import { EnvelopeSimpleIcon } from '@phosphor-icons/react/EnvelopeSimple';
import { useState } from 'react';
import { panelClass } from '../../PortalLayout';
import { StatusBadge } from '../../PortalPreview';

export type EmployeeAccountProps = {
    account: {
        status: 'active' | 'suspended' | 'invited' | 'expired' | 'none';
        expires_at: string | null;
        delivery: 'sent' | 'waiting' | 'failed' | null;
        blocker: string | null;
        invite_url: string | null;
        resend_url: string | null;
        cancel_url: string | null;
        suspend_url: string | null;
        restore_url: string | null;
    };
    email: string | null;
};

const statuses: Record<EmployeeAccountProps['account']['status'], { label: string; tone: 'green' | 'amber' | 'red' | 'neutral' }> = {
    active: { label: 'Akun aktif', tone: 'green' },
    suspended: { label: 'Akses dinonaktifkan', tone: 'red' },
    invited: { label: 'Menunggu aktivasi', tone: 'amber' },
    expired: { label: 'Undangan kedaluwarsa', tone: 'red' },
    none: { label: 'Belum diundang', tone: 'neutral' },
};

const deliveries = {
    sent: 'Email undangan sudah dikirim.',
    waiting: 'Email undangan sedang menunggu dikirim.',
    failed: 'Email undangan gagal dikirim. Periksa alamat email, lalu kirim ulang.',
};

const primaryClass = 'rounded-xl bg-[#174e40] px-5 py-2.5 text-xs font-semibold text-white hover:bg-[#103d32] disabled:opacity-60';

export default function EmployeeAccount({ account, email }: EmployeeAccountProps) {
    const [busy, setBusy] = useState(false);
    const [message, setMessage] = useState('');
    const [error, setError] = useState('');

    function send(method: 'post' | 'delete', url: string, success: string, data: Record<string, string> = {}) {
        setMessage('');
        setError('');
        router.visit(url, {
            method,
            data,
            preserveScroll: true,
            preserveState: true,
            onStart: () => setBusy(true),
            onFinish: () => setBusy(false),
            onSuccess: () => setMessage(success),
            onError: (errors) => setError(Object.values(errors).join(' ')),
        });
    }

    function cancel(url: string) {
        if (!window.confirm('Batalkan undangan ini? Tautan yang sudah dikirim tidak bisa dipakai lagi.')) return;
        send('delete', url, 'Undangan dibatalkan.');
    }

    function suspend(url: string) {
        const reason = window.prompt('Karyawan tidak bisa membuka data perusahaan ini sampai akses diaktifkan lagi. Apa alasannya?');
        if (reason === null) return;
        send('post', url, 'Akses karyawan dinonaktifkan.', { reason });
    }

    const status = statuses[account.status];

    return <section className={`${panelClass} mt-5`} aria-labelledby="account-title">
        <div className="flex flex-wrap items-start justify-between gap-3">
            <div className="flex items-start gap-3"><span className="rounded-xl bg-[#edf6ee] p-2 text-[#28744d]"><EnvelopeSimpleIcon size={20} /></span><div><h2 id="account-title" className="font-heading text-base font-bold">Akun Aplikasi</h2><p className="mt-1 text-xs leading-5 text-[#8a9990]">Karyawan memakai akun ini untuk masuk ke aplikasi mobile.</p></div></div>
            <StatusBadge tone={status.tone}>{status.label}</StatusBadge>
        </div>
        {account.delivery && <p className={`mt-4 text-xs leading-5 ${account.delivery === 'failed' ? 'text-[#a64942]' : 'text-[#52665a]'}`}>{deliveries[account.delivery]}{account.expires_at && ` Undangan berlaku sampai ${new Intl.DateTimeFormat('id-ID', { dateStyle: 'medium', timeStyle: 'short' }).format(new Date(account.expires_at))}.`}</p>}
        {account.invite_url && <p className="mt-4 text-xs leading-5 text-[#52665a]">Undangan akan dikirim ke <strong className="break-all">{email}</strong> dan berlaku 72 jam.</p>}
        {account.status === 'suspended' && <p className="mt-4 text-xs leading-5 text-[#52665a]">Karyawan tidak bisa membuka data perusahaan ini. Data dan riwayatnya tetap tersimpan.</p>}
        {account.status !== 'active' && account.blocker && <p className="mt-4 text-xs leading-5 text-[#8a9990]">{account.blocker}</p>}
        {message && <p role="status" className="mt-4 rounded-xl bg-[#eaf6ed] px-4 py-3 text-xs text-[#3d8056]">{message}</p>}
        {error && <p role="alert" className="mt-4 rounded-xl bg-[#fceceb] px-4 py-3 text-xs text-[#a64942]">{error}</p>}
        {(account.invite_url || account.resend_url || account.cancel_url || account.suspend_url || account.restore_url) && <div className="mt-4 flex flex-wrap items-center gap-3">
            {account.invite_url && <button type="button" disabled={busy} onClick={() => send('post', account.invite_url!, 'Undangan dibuat dan akan segera dikirim.')} className={primaryClass}>{busy ? 'Memproses...' : account.status === 'expired' ? 'Kirim undangan baru' : 'Kirim undangan'}</button>}
            {account.resend_url && <button type="button" disabled={busy} onClick={() => send('post', account.resend_url!, 'Undangan baru akan segera dikirim. Tautan lama tidak berlaku lagi.')} className={primaryClass}>{busy ? 'Memproses...' : 'Kirim ulang'}</button>}
            {account.cancel_url && <button type="button" disabled={busy} onClick={() => cancel(account.cancel_url!)} className="rounded-xl border border-[#ecd3d1] px-5 py-2.5 text-xs font-semibold text-[#ae514b] disabled:opacity-60">Batalkan undangan</button>}
            {account.restore_url && <button type="button" disabled={busy} onClick={() => send('post', account.restore_url!, 'Akses karyawan aktif lagi.')} className={primaryClass}>{busy ? 'Memproses...' : 'Aktifkan akses'}</button>}
            {account.suspend_url && <button type="button" disabled={busy} onClick={() => suspend(account.suspend_url!)} className="rounded-xl border border-[#ecd3d1] px-5 py-2.5 text-xs font-semibold text-[#ae514b] disabled:opacity-60">Nonaktifkan akses</button>}
        </div>}
    </section>;
}

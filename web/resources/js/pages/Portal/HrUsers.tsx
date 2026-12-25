import { router, useForm } from '@inertiajs/react';
import { UsersThreeIcon } from '@phosphor-icons/react/UsersThree';
import { useState, type FormEvent } from 'react';
import { panelClass } from '../../PortalLayout';
import { StatusBadge } from '../../PortalPreview';

export type HrAccess = {
    invite_url: string;
    users: { id: string; name: string; email: string; revoke_url: string }[];
    invitations: { id: string; email: string; expired: boolean; sent: boolean; expires_at: string; resend_url: string; cancel_url: string }[];
};

const quietClass = 'rounded-xl border border-[#dfe8df] px-4 py-2 text-xs font-semibold text-[#28744d] disabled:opacity-60';
const dangerClass = 'rounded-xl border border-[#ecd3d1] px-4 py-2 text-xs font-semibold text-[#ae514b] disabled:opacity-60';

export default function HrUsers({ access }: { access: HrAccess }) {
    const form = useForm({ email: '' });
    const [busy, setBusy] = useState(false);
    const [message, setMessage] = useState('');
    const [error, setError] = useState('');

    function invite(event: FormEvent<HTMLFormElement>) {
        event.preventDefault();
        setMessage('');
        setError('');
        form.post(access.invite_url, {
            preserveScroll: true,
            onSuccess: () => { form.reset(); setMessage('Undangan dibuat dan akan segera dikirim.'); },
        });
    }

    function send(method: 'post' | 'delete', url: string, success: string, question?: string) {
        if (question && !window.confirm(question)) return;
        setMessage('');
        setError('');
        router.visit(url, {
            method,
            preserveScroll: true,
            preserveState: true,
            onStart: () => setBusy(true),
            onFinish: () => setBusy(false),
            onSuccess: () => setMessage(success),
            onError: (errors) => setError(Object.values(errors).join(' ')),
        });
    }

    return <section className={`${panelClass} mt-5`} aria-labelledby="hr-users-title">
        <div className="flex items-start gap-3"><span className="flex h-11 w-11 shrink-0 items-center justify-center rounded-xl bg-[#edf7ed] text-[#40835b]"><UsersThreeIcon size={22} /></span><div><h2 id="hr-users-title" className="font-heading text-base font-bold">Pengguna HR</h2><p className="mt-1 text-xs leading-5 text-[#8a9990]">Pengguna HR bisa melihat dan menambah karyawan di portal. Persetujuan dan penggajian tetap di tangan owner.</p></div></div>
        {message && <p role="status" className="mt-4 rounded-xl bg-[#eaf6ed] px-4 py-3 text-xs text-[#3d8056]">{message}</p>}
        {error && <p role="alert" className="mt-4 rounded-xl bg-[#fceceb] px-4 py-3 text-xs text-[#a64942]">{error}</p>}
        <ul className="mt-4 divide-y divide-[#f0f3ef]">
            {access.users.map((user) => <li key={user.id} className="flex flex-wrap items-center justify-between gap-3 py-3 text-xs">
                <div className="min-w-0"><p className="font-semibold text-[#385a49]">{user.name}</p><p className="mt-1 break-all text-[#8a9990]">{user.email}</p></div>
                <button type="button" disabled={busy} onClick={() => send('delete', user.revoke_url, 'Akses HR dicabut.', `Cabut akses HR ${user.name}?`)} className={dangerClass}>Cabut akses</button>
            </li>)}
            {access.invitations.map((invitation) => <li key={invitation.id} className="flex flex-wrap items-center justify-between gap-3 py-3 text-xs">
                <div className="min-w-0"><p className="break-all font-semibold text-[#385a49]">{invitation.email}</p><p className="mt-1 text-[#8a9990]">{invitation.expired ? 'Kirim ulang agar tautannya berlaku lagi.' : `${invitation.sent ? 'Email sudah dikirim' : 'Email menunggu dikirim'}. Berlaku sampai ${new Intl.DateTimeFormat('id-ID', { dateStyle: 'medium', timeStyle: 'short' }).format(new Date(invitation.expires_at))}.`}</p></div>
                <div className="flex flex-wrap items-center gap-2">
                    <StatusBadge tone={invitation.expired ? 'red' : 'amber'}>{invitation.expired ? 'Kedaluwarsa' : 'Menunggu'}</StatusBadge>
                    <button type="button" disabled={busy} onClick={() => send('post', invitation.resend_url, 'Undangan baru akan segera dikirim. Tautan lama tidak berlaku lagi.')} className={quietClass}>Kirim ulang</button>
                    <button type="button" disabled={busy} onClick={() => send('delete', invitation.cancel_url, 'Undangan dibatalkan.', 'Batalkan undangan ini?')} className={dangerClass}>Batalkan</button>
                </div>
            </li>)}
            {access.users.length + access.invitations.length === 0 && <li className="py-3 text-xs text-[#8a9990]">Belum ada pengguna HR.</li>}
        </ul>
        <form onSubmit={invite} className="mt-3 flex flex-wrap items-end gap-3 border-t border-[#edf1ed] pt-5">
            <label className="min-w-0 flex-1 basis-64 text-xs font-semibold text-[#52665a]">Email pengguna HR baru
                <input type="email" required maxLength={255} value={form.data.email} onChange={(event) => form.setData('email', event.target.value)} aria-invalid={Boolean(form.errors.email)} aria-describedby={form.errors.email ? 'hr-email-error' : undefined} className="mt-1.5 w-full rounded-xl border border-[#dfe8df] bg-white px-3 py-2.5 text-sm text-[#34473b] outline-none focus:border-[#6b9b7c] focus:ring-4 focus:ring-[#edf5ec]" />
            </label>
            <button type="submit" disabled={form.processing} className="rounded-xl bg-[#174e40] px-5 py-2.5 text-xs font-semibold text-white hover:bg-[#103d32] disabled:opacity-60">{form.processing ? 'Mengirim...' : 'Kirim undangan'}</button>
            {form.errors.email && <p id="hr-email-error" role="alert" className="basis-full text-xs text-red-700">{form.errors.email}</p>}
        </form>
    </section>;
}

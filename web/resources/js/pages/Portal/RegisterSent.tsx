import { Head, useForm } from '@inertiajs/react';
import { EnvelopeSimpleIcon } from '@phosphor-icons/react/EnvelopeSimple';
import type { FormEvent } from 'react';
import PortalAuthLayout, { authButtonClass, authLinkClass } from '../../PortalAuthLayout';

type Props = { email: string; resent: boolean; resendUrl: string; registerUrl: string; loginUrl: string; forgotPasswordUrl: string };

export default function RegisterSent({ email, resent, resendUrl, registerUrl, loginUrl, forgotPasswordUrl }: Props) {
    const { post, processing, errors } = useForm({ email });

    function resend(event: FormEvent<HTMLFormElement>) {
        event.preventDefault();
        post(resendUrl);
    }

    return (
        <>
            <Head title="Periksa Email | Orvanta" />
            <PortalAuthLayout eyebrow="Satu langkah lagi" title="Periksa email Anda" icon={<EnvelopeSimpleIcon size={27} weight="duotone" />} description={<>Kami memproses pendaftaran untuk <strong className="break-all text-[#21372e]">{email}</strong>. Buka tautan verifikasi di email itu, lalu masuk ke portal. Tautannya berlaku 60 menit.</>}>
                {resent && <p role="status" className="mt-6 rounded-xl border border-[#b9d3b4] bg-[#edf4eb] px-4 py-3 text-sm text-[#21513c]">Permintaan diterima. Jika akun ini belum terverifikasi, tautan baru segera dikirim.</p>}
                {errors.email && <p role="alert" className="mt-6 text-sm text-red-700">{errors.email}</p>}
                <a href={loginUrl} className={`${authButtonClass} mt-8`}>Masuk ke portal</a>
                <form onSubmit={resend} className="mt-6 text-center text-sm text-[#607267]">
                    Belum menerima email? Periksa folder spam atau <button type="submit" disabled={processing} className={`${authLinkClass} disabled:opacity-60`}>{processing ? 'mengirim...' : 'kirim ulang'}</button>.
                </form>
                <p className="mt-3 text-center text-xs leading-5 text-[#78877d]">Jika email ini sudah punya akun, pendaftaran tidak membuat akun baru. <a href={forgotPasswordUrl} className={authLinkClass}>Lupa kata sandi?</a></p>
                <p className="mt-3 text-center text-xs text-[#78877d]">Salah ketik email? <a href={registerUrl} className={authLinkClass}>Daftar ulang</a></p>
            </PortalAuthLayout>
        </>
    );
}

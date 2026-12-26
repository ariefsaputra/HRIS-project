import { Head, useForm } from '@inertiajs/react';
import { ArrowRightIcon } from '@phosphor-icons/react/ArrowRight';
import { EyeIcon } from '@phosphor-icons/react/Eye';
import { EyeSlashIcon } from '@phosphor-icons/react/EyeSlash';
import { useRef, useState, type FormEvent, type ReactNode } from 'react';
import PortalAuthLayout, { authButtonClass, authInputClass, authLinkClass } from '../../PortalAuthLayout';
import TurnstileWidget, { type TurnstileHandle } from '../../TurnstileWidget';

type Props = { registerUrl: string; loginUrl: string; timezones: Record<string, string>; captchaSiteKey: string | null };

function Field({ id, label, hint, error, children }: { id: string; label: string; hint?: string; error?: string; children: ReactNode }) {
    return <div>
        <label htmlFor={id} className="mb-2 block text-sm font-semibold">{label}</label>
        {children}
        {hint && !error && <p id={`${id}-hint`} className="mt-2 text-xs text-[#78877d]">{hint}</p>}
        {error && <p id={`${id}-error`} role="alert" className="mt-2 text-sm text-red-700">{error}</p>}
    </div>;
}

export default function Register({ registerUrl, loginUrl, timezones, captchaSiteKey }: Props) {
    const [showPassword, setShowPassword] = useState(false);
    const captcha = useRef<TurnstileHandle>(null);
    const { data, setData, post, processing, errors, reset, setError, clearErrors } = useForm({
        tenant_name: '',
        timezone: Object.keys(timezones)[0],
        name: '',
        email: '',
        password: '',
        password_confirmation: '',
        captcha_token: '',
    });

    function submit(event: FormEvent<HTMLFormElement>) {
        event.preventDefault();
        if (captchaSiteKey && !data.captcha_token) {
            setError('captcha_token', 'Selesaikan verifikasi keamanan terlebih dahulu.');
            return;
        }
        post(registerUrl, {
            onError: () => reset('password', 'password_confirmation'),
            // Token hanya berlaku sekali. Bila berhasil, halaman ini sudah ditutup.
            onFinish: () => captcha.current?.reset(),
        });
    }

    function updateCaptcha(token: string) {
        setData((current) => ({ ...current, captcha_token: token }));
        if (token) clearErrors('captcha_token');
    }

    const describe = (id: keyof typeof data, hint = false) => ({
        'aria-invalid': Boolean(errors[id]),
        'aria-describedby': errors[id] ? `${id}-error` : hint ? `${id}-hint` : undefined,
    });
    const passwordType = showPassword ? 'text' : 'password';

    return (
        <>
            <Head title="Daftarkan Perusahaan | Orvanta" />
            <PortalAuthLayout eyebrow="Mulai dengan Orvanta" title="Daftarkan perusahaan" description="Akun Anda akan menjadi owner dan bisa mengundang HR serta karyawan.">
                <form onSubmit={submit} className="mt-9 space-y-5">
                    <Field id="tenant_name" label="Nama perusahaan" error={errors.tenant_name}>
                        <input id="tenant_name" autoComplete="organization" required maxLength={255} value={data.tenant_name} onChange={(event) => setData('tenant_name', event.target.value)} placeholder="PT Contoh Sejahtera" {...describe('tenant_name')} className={authInputClass} />
                    </Field>
                    <Field id="timezone" label="Zona waktu" hint="Dipakai untuk tanggal cuti, laporan, dan penggajian." error={errors.timezone}>
                        <select id="timezone" required value={data.timezone} onChange={(event) => setData('timezone', event.target.value)} {...describe('timezone', true)} className={authInputClass}>
                            {Object.entries(timezones).map(([value, label]) => <option key={value} value={value}>{label}</option>)}
                        </select>
                    </Field>
                    <Field id="name" label="Nama Anda" error={errors.name}>
                        <input id="name" autoComplete="name" required maxLength={255} value={data.name} onChange={(event) => setData('name', event.target.value)} placeholder="Nama lengkap" {...describe('name')} className={authInputClass} />
                    </Field>
                    <Field id="email" label="Email" hint="Tautan verifikasi akan dikirim ke email ini." error={errors.email}>
                        <input id="email" type="email" autoComplete="username" required maxLength={255} value={data.email} onChange={(event) => setData('email', event.target.value)} placeholder="nama@perusahaan.com" {...describe('email', true)} className={authInputClass} />
                    </Field>
                    <Field id="password" label="Kata sandi" hint="Minimal 12 karakter." error={errors.password}>
                        <div className="relative">
                            <input id="password" type={passwordType} autoComplete="new-password" required minLength={12} maxLength={255} value={data.password} onChange={(event) => setData('password', event.target.value)} placeholder="Buat kata sandi" {...describe('password', true)} className={`${authInputClass} pr-12`} />
                            <button type="button" onClick={() => setShowPassword(!showPassword)} aria-label={showPassword ? 'Sembunyikan kata sandi' : 'Tampilkan kata sandi'} aria-pressed={showPassword} className="absolute inset-y-0 right-0 flex w-12 items-center justify-center text-[#87978c] hover:text-[#174e40]">{showPassword ? <EyeSlashIcon size={20} /> : <EyeIcon size={20} />}</button>
                        </div>
                    </Field>
                    <Field id="password_confirmation" label="Ulangi kata sandi" error={errors.password_confirmation}>
                        <input id="password_confirmation" type={passwordType} autoComplete="new-password" required minLength={12} maxLength={255} value={data.password_confirmation} onChange={(event) => setData('password_confirmation', event.target.value)} placeholder="Ketik ulang kata sandi" {...describe('password_confirmation')} className={authInputClass} />
                    </Field>
                    {captchaSiteKey && <div role="group" aria-label="Verifikasi keamanan">
                        <TurnstileWidget ref={captcha} siteKey={captchaSiteKey} onToken={updateCaptcha} />
                        {errors.captcha_token && <p role="alert" className="mt-2 text-sm text-red-700">{errors.captcha_token}</p>}
                    </div>}
                    <button type="submit" disabled={processing} className={authButtonClass}>{processing ? 'Mendaftarkan...' : 'Daftarkan perusahaan'} <ArrowRightIcon size={17} /></button>
                </form>
                <p className="mt-6 text-center text-sm text-[#607267]">Sudah punya akun? <a href={loginUrl} className={authLinkClass}>Masuk ke portal</a></p>
                <p className="mt-3 text-center text-xs leading-5 text-[#78877d]">Karyawan tidak perlu mendaftar di sini. Gunakan tautan dari email undangan perusahaan Anda.</p>
            </PortalAuthLayout>
        </>
    );
}

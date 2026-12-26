import { Head, useForm } from '@inertiajs/react';
import { ArrowRightIcon } from '@phosphor-icons/react/ArrowRight';
import { EyeIcon } from '@phosphor-icons/react/Eye';
import { EyeSlashIcon } from '@phosphor-icons/react/EyeSlash';
import { LockKeyIcon } from '@phosphor-icons/react/LockKey';
import { useState, type FormEvent } from 'react';
import PortalAuthLayout, { authButtonClass, authInputClass, authLinkClass } from '../../PortalAuthLayout';

export default function Login({ loginUrl, forgotPasswordUrl, registerUrl }: { loginUrl: string; forgotPasswordUrl: string; registerUrl: string }) {
    const [showPassword, setShowPassword] = useState(false);
    const { data, setData, post, processing, errors, reset } = useForm({
        email: '',
        password: '',
        remember: false,
    });

    function submit(event: FormEvent<HTMLFormElement>) {
        event.preventDefault();
        post(loginUrl, { onFinish: () => reset('password') });
    }

    return (
        <>
            <Head title="Masuk ke Portal | Orvanta" />
            <PortalAuthLayout eyebrow="Selamat datang kembali" title="Masuk ke portal" description="Masukkan detail akun Anda untuk melanjutkan ke portal administrator.">
                <form onSubmit={submit} className="mt-9 space-y-5">
                    <div>
                        <label htmlFor="email" className="mb-2 block text-sm font-semibold">Email</label>
                        <input id="email" type="email" autoComplete="username" required value={data.email} onChange={(event) => setData('email', event.target.value)} placeholder="nama@perusahaan.com" aria-invalid={Boolean(errors.email)} aria-describedby={errors.email ? 'email-error' : undefined} className={authInputClass} />
                        {errors.email && <p id="email-error" role="alert" className="mt-2 text-sm text-red-700">{errors.email}</p>}
                    </div>
                    <div>
                        <label htmlFor="password" className="mb-2 block text-sm font-semibold">Kata sandi</label>
                        <div className="relative">
                            <input id="password" type={showPassword ? 'text' : 'password'} autoComplete="current-password" required value={data.password} onChange={(event) => setData('password', event.target.value)} placeholder="Masukkan kata sandi" aria-invalid={Boolean(errors.password)} aria-describedby={errors.password ? 'password-error' : undefined} className={`${authInputClass} pr-12`} />
                            <button type="button" onClick={() => setShowPassword(!showPassword)} aria-label={showPassword ? 'Sembunyikan kata sandi' : 'Tampilkan kata sandi'} aria-pressed={showPassword} className="absolute inset-y-0 right-0 flex w-12 items-center justify-center text-[#87978c] hover:text-[#174e40]">{showPassword ? <EyeSlashIcon size={20} /> : <EyeIcon size={20} />}</button>
                        </div>
                        {errors.password && <p id="password-error" role="alert" className="mt-2 text-sm text-red-700">{errors.password}</p>}
                    </div>
                    <div className="flex flex-wrap items-center justify-between gap-3">
                        <label className="flex cursor-pointer items-center gap-3 text-sm text-[#607267]">
                            <input type="checkbox" name="remember" checked={data.remember} onChange={(event) => setData('remember', event.target.checked)} className="h-4 w-4 rounded border-[#bac8be] text-[#174e40] focus:ring-[#174e40]" />
                            Ingat saya
                        </label>
                        <a href={forgotPasswordUrl} className={`text-sm ${authLinkClass}`}>Lupa kata sandi?</a>
                    </div>
                    <button type="submit" disabled={processing} className={authButtonClass}>{processing ? 'Sedang masuk...' : 'Masuk ke portal'} <ArrowRightIcon size={17} /></button>
                </form>
                <p className="mt-6 text-center text-sm text-[#607267]">Belum punya akun? <a href={registerUrl} className={authLinkClass}>Daftarkan perusahaan</a></p>
                <div className="mt-8 flex items-start gap-3 rounded-xl border border-[#e4ebe1] bg-[#f0f5ed] p-4 text-xs leading-5 text-[#6e8272]"><LockKeyIcon size={18} className="mt-0.5 shrink-0 text-[#6c9273]" /><p>Portal ini khusus untuk administrator. Gunakan akun yang telah terverifikasi dan memiliki akses.</p></div>
            </PortalAuthLayout>
        </>
    );
}

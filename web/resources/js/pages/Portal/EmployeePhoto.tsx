import { router } from '@inertiajs/react';
import { CameraIcon } from '@phosphor-icons/react/Camera';
import { useRef, useState, type ChangeEvent } from 'react';

export type EmployeePhotoProps = {
    photo: { url: string | null; store_url: string | null; delete_url: string | null };
    name: string;
};

const maxBytes = 5 * 1024 * 1024;
const invalidFile = 'Foto harus berformat JPG, PNG, atau WebP dan paling besar 5 MB.';

export default function EmployeePhoto({ photo, name }: EmployeePhotoProps) {
    const input = useRef<HTMLInputElement>(null);
    const [brokenUrl, setBrokenUrl] = useState<string | null>(null);
    const [busy, setBusy] = useState(false);
    const [message, setMessage] = useState('');
    const [error, setError] = useState('');
    const initials = name.trim().split(/\s+/).slice(0, 2).map((part) => part[0]).join('').toUpperCase();
    const options = {
        preserveScroll: true,
        preserveState: true,
        onStart: () => { setBusy(true); setMessage(''); setError(''); },
        onFinish: () => setBusy(false),
    };

    function upload(event: ChangeEvent<HTMLInputElement>) {
        const file = event.target.files?.[0];
        event.target.value = '';
        if (!file || !photo.store_url) return;
        if (file.size > maxBytes || !['image/jpeg', 'image/png', 'image/webp'].includes(file.type)) {
            setMessage('');
            setError(invalidFile);
            return;
        }
        router.post(photo.store_url, { file }, { ...options, forceFormData: true, onSuccess: () => setMessage('Foto tersimpan.'), onError: () => setError(invalidFile) });
    }

    function remove(url: string) {
        if (!window.confirm(`Hapus foto ${name}?`)) return;
        router.delete(url, { ...options, onSuccess: () => setMessage('Foto dihapus.'), onError: () => setError('Foto tidak terhapus. Muat ulang halaman.') });
    }

    return <div className="flex w-32 shrink-0 flex-col items-center gap-2">
        <div className="relative">
            <span className={`flex h-24 w-24 items-center justify-center overflow-hidden rounded-3xl bg-[#dceee0] font-heading text-2xl font-bold text-[#246848] ring-4 ring-white shadow-[0_4px_16px_rgba(27,52,40,0.12)] transition-opacity ${busy ? 'opacity-50' : ''}`}>
                {photo.url && photo.url !== brokenUrl ? <img src={photo.url} alt={`Foto ${name}`} onError={() => setBrokenUrl(photo.url)} className="h-full w-full object-cover" /> : <span aria-hidden="true">{initials}</span>}
            </span>
            {photo.store_url && <>
                <input ref={input} type="file" accept="image/jpeg,image/png,image/webp" onChange={upload} className="hidden" />
                <button type="button" disabled={busy} onClick={() => input.current?.click()} aria-label={photo.url ? 'Ganti foto' : 'Unggah foto'} title={photo.url ? 'Ganti foto' : 'Unggah foto'} className="absolute -right-2 -bottom-2 flex h-9 w-9 items-center justify-center rounded-full border-[3px] border-white bg-[#174e40] text-white transition-colors hover:bg-[#103d32] focus-visible:outline-2 focus-visible:outline-[#176748] disabled:opacity-60"><CameraIcon size={16} weight="fill" /></button>
            </>}
        </div>
        {photo.delete_url && <button type="button" disabled={busy} onClick={() => remove(photo.delete_url!)} className="mt-1 text-[11px] font-semibold text-[#ae514b] hover:underline disabled:opacity-60">Hapus foto</button>}
        {message && <p role="status" className="text-[11px] text-[#3d8056]">{message}</p>}
        {error && <p role="alert" className="text-center text-[11px] leading-4 text-[#a64942]">{error}</p>}
    </div>;
}

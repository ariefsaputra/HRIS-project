import { router } from '@inertiajs/react';
import { CameraIcon } from '@phosphor-icons/react/Camera';
import { useRef, useState, type ChangeEvent } from 'react';
import EmployeeAvatar from '../../EmployeeAvatar';

export type EmployeePhotoProps = {
    photo: { url: string | null; store_url: string | null; delete_url: string | null };
    name: string;
};

const maxSide = 800;
const invalidFile = 'Foto tidak bisa dibaca. Gunakan JPG, PNG, atau WebP.';

/** Shrinks the photo before upload. Redrawing also applies the camera rotation and drops metadata such as GPS. */
async function shrink(file: File): Promise<File> {
    const image = await createImageBitmap(file, { imageOrientation: 'from-image' });
    const scale = Math.min(1, maxSide / Math.max(image.width, image.height));
    const canvas = document.createElement('canvas');
    canvas.width = Math.max(1, Math.round(image.width * scale));
    canvas.height = Math.max(1, Math.round(image.height * scale));
    const context = canvas.getContext('2d');
    if (!context) throw new Error('Canvas is not available.');
    context.fillStyle = '#ffffff';
    context.fillRect(0, 0, canvas.width, canvas.height);
    context.imageSmoothingQuality = 'high';
    context.drawImage(image, 0, 0, canvas.width, canvas.height);
    image.close();
    const blob = await new Promise<Blob | null>((resolve) => canvas.toBlob(resolve, 'image/jpeg', 0.88));
    if (!blob) throw new Error('The photo could not be encoded.');

    return new File([blob], 'foto.jpg', { type: 'image/jpeg' });
}

export default function EmployeePhoto({ photo, name }: EmployeePhotoProps) {
    const input = useRef<HTMLInputElement>(null);
    const [busy, setBusy] = useState(false);
    const [message, setMessage] = useState('');
    const [error, setError] = useState('');
    const options = {
        preserveScroll: true,
        preserveState: true,
        onStart: () => { setBusy(true); setMessage(''); setError(''); },
        onFinish: () => setBusy(false),
    };

    async function upload(event: ChangeEvent<HTMLInputElement>) {
        const file = event.target.files?.[0];
        event.target.value = '';
        if (!file || !photo.store_url) return;
        setBusy(true);
        let resized: File;
        try {
            resized = await shrink(file);
        } catch {
            setBusy(false);
            setMessage('');
            setError(invalidFile);
            return;
        }
        router.post(photo.store_url, { file: resized }, { ...options, forceFormData: true, onSuccess: () => setMessage('Foto tersimpan.'), onError: () => setError(invalidFile) });
    }

    function remove(url: string) {
        if (!window.confirm(`Hapus foto ${name}?`)) return;
        router.delete(url, { ...options, onSuccess: () => setMessage('Foto dihapus.'), onError: () => setError('Foto tidak terhapus. Muat ulang halaman.') });
    }

    return <div className="flex w-32 shrink-0 flex-col items-center gap-2">
        <div className="relative">
            <EmployeeAvatar url={photo.url} name={name} className={`h-24 w-24 rounded-3xl font-heading text-2xl ring-4 ring-white shadow-[0_4px_16px_rgba(27,52,40,0.12)] transition-opacity ${busy ? 'opacity-50' : ''}`} />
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

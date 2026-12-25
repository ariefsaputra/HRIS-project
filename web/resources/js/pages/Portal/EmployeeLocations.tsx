import { router, useForm } from '@inertiajs/react';
import { MapPinIcon } from '@phosphor-icons/react/MapPin';
import { useState, type FormEvent } from 'react';
import { panelClass } from '../../PortalLayout';
import { SectionHeading } from '../../PortalPreview';

export type EmployeeLocationsProps = {
    assignments: { id: string; location: string | null; effective_from: string; effective_to: string | null; archived: boolean; archive_url: string | null }[];
    locations: { id: string; name: string; timezone: string }[];
    canAssign: boolean;
    isLocalEnvironment: boolean;
    assignUrl: string | null;
};

const inputClass = 'mt-1.5 w-full rounded-xl border border-[#dfe8df] bg-white px-3 py-2.5 text-sm text-[#34473b] outline-none focus:border-[#6b9b7c] focus:ring-4 focus:ring-[#edf5ec]';

export default function EmployeeLocations({ assignments, locations, canAssign, isLocalEnvironment, assignUrl, employeeStatus }: EmployeeLocationsProps & { employeeStatus: string }) {
    const form = useForm({ work_location_id: '', effective_from: '', effective_to: '' });
    const [message, setMessage] = useState('');
    const [actionError, setActionError] = useState('');
    const [busy, setBusy] = useState(false);

    function submit(event: FormEvent<HTMLFormElement>) {
        event.preventDefault();
        if (!assignUrl) return;
        setMessage('');
        setActionError('');
        form.post(assignUrl, {
            preserveScroll: true,
            onSuccess: () => { form.reset(); setMessage('Lokasi tambahan berhasil dicatat.'); },
        });
    }

    function archive(url: string) {
        if (!window.confirm('Arsipkan penugasan lokasi tambahan ini? Riwayat penugasan tetap tersimpan.')) return;
        setMessage('');
        setActionError('');
        router.delete(url, {
            preserveScroll: true,
            onStart: () => setBusy(true),
            onFinish: () => setBusy(false),
            onSuccess: () => setMessage('Penugasan lokasi berhasil diarsipkan.'),
            onError: (errors) => setActionError(Object.values(errors).join(' ')),
        });
    }

    return <>
        <div role="note" className="mt-5 rounded-xl border border-[#eadfbb] bg-[#fffbef] px-4 py-3 text-xs leading-5 text-[#856d35]"><strong>Pencatatan percobaan.</strong> Lokasi tambahan yang dicatat belum dapat digunakan untuk absensi dan tidak mengubah lokasi utama. Penugasan saat ini atau mendatang juga membatasi perubahan geofence dan zona waktu lokasi.</div>
        {!isLocalEnvironment && <p role="note" className="mt-3 text-xs text-[#856d35]">Penugasan lokasi tambahan hanya tersedia di lingkungan lokal dan pengujian, bukan produksi.</p>}
        {message && <p role="status" className="mt-4 rounded-xl bg-[#eaf6ed] px-4 py-3 text-xs text-[#3d8056]">{message}</p>}
        {actionError && <p role="alert" className="mt-4 rounded-xl bg-[#fceceb] px-4 py-3 text-xs text-[#a64942]">{actionError}</p>}
        <section className={`${panelClass} mt-5`} aria-labelledby="locations-title">
            <SectionHeading id="locations-title" icon={MapPinIcon} title="Lokasi Tambahan" description="Riwayat lokasi tambahan dan masa berlakunya." />
            {canAssign && locations.length > 0 && <form onSubmit={submit} className="mt-5 border-t border-[#edf1ed] pt-5">
                <div className="grid gap-4 md:grid-cols-3">
                    <label className="text-xs font-semibold text-[#52665a]">Lokasi kerja *<select required value={form.data.work_location_id} onChange={(event) => form.setData('work_location_id', event.target.value)} aria-invalid={Boolean(form.errors.work_location_id)} className={inputClass}><option value="">Pilih lokasi</option>{locations.map((location) => <option key={location.id} value={location.id}>{location.name} ({location.timezone})</option>)}</select>{form.errors.work_location_id && <span role="alert" className="mt-1 block text-red-700">{form.errors.work_location_id}</span>}</label>
                    <label className="text-xs font-semibold text-[#52665a]">Mulai berlaku *<input type="date" required value={form.data.effective_from} onChange={(event) => form.setData('effective_from', event.target.value)} aria-invalid={Boolean(form.errors.effective_from)} className={inputClass} />{form.errors.effective_from && <span role="alert" className="mt-1 block text-red-700">{form.errors.effective_from}</span>}</label>
                    <label className="text-xs font-semibold text-[#52665a]">Berakhir pada <span className="font-normal">(opsional)</span><input type="date" value={form.data.effective_to} onChange={(event) => form.setData('effective_to', event.target.value)} aria-invalid={Boolean(form.errors.effective_to)} className={inputClass} />{form.errors.effective_to && <span role="alert" className="mt-1 block text-red-700">{form.errors.effective_to}</span>}</label>
                </div>
                <p className="mt-3 text-xs leading-5 text-[#8a9990]">Tanggal mulai tidak boleh lewat menurut zona waktu lokasi. Kosongkan tanggal akhir jika belum ditentukan.</p>
                {Object.entries(form.errors).filter(([key]) => !['work_location_id', 'effective_from', 'effective_to'].includes(key)).map(([key, error]) => <p role="alert" key={key} className="mt-2 text-xs text-red-700">{error}</p>)}
                <button type="submit" disabled={form.processing || busy} className="mt-4 rounded-xl bg-[#174e40] px-5 py-2.5 text-xs font-semibold text-white hover:bg-[#103d32] disabled:opacity-60">{form.processing ? 'Menyimpan...' : 'Catat lokasi tambahan'}</button>
            </form>}
            {canAssign && locations.length === 0 && <p className="mt-5 text-xs leading-5 text-[#8a9990]">Belum ada lokasi aktif dengan geofence dan zona waktu absensi yang valid. Konfigurasikan lokasi terlebih dahulu.</p>}
            {!canAssign && isLocalEnvironment && <p className="mt-5 text-xs text-[#8a9990]">{employeeStatus !== 'active' ? 'Hanya karyawan aktif yang dapat menerima penugasan baru.' : 'Hanya owner yang dapat mencatat lokasi tambahan.'}</p>}
            <div className="mt-5 overflow-x-auto border-t border-[#edf1ed]">
                <table className="w-full min-w-[560px] text-left text-xs"><thead className="text-[10px] tracking-wider text-[#91a095] uppercase"><tr><th scope="col" className="py-3 pr-4">Lokasi</th><th scope="col" className="py-3 pr-4">Mulai</th><th scope="col" className="py-3 pr-4">Berakhir</th><th scope="col" className="py-3 pr-4">Riwayat</th><th scope="col" className="py-3">Tindakan</th></tr></thead><tbody className="divide-y divide-[#f0f3ef]">
                    {assignments.map((item) => <tr key={item.id}><td className="py-4 pr-4 font-semibold text-[#52665a]">{item.location ?? 'Lokasi tidak tersedia'}</td><td className="py-4 pr-4 text-[#74847a]">{item.effective_from}</td><td className="py-4 pr-4 text-[#74847a]">{item.effective_to ?? 'Tanpa batas'}</td><td className="py-4 pr-4 text-[#74847a]">{item.archived ? 'Diarsipkan' : 'Tercatat'}</td><td className="py-4">{item.archive_url && <button type="button" disabled={busy || form.processing} onClick={() => archive(item.archive_url!)} className="font-semibold text-[#ae514b] disabled:opacity-40">Arsipkan</button>}</td></tr>)}
                </tbody></table>
                {assignments.length === 0 && <p className="py-8 text-center text-xs text-[#8a9990]">Belum ada lokasi tambahan yang dicatat.</p>}
            </div>
        </section>
    </>;
}

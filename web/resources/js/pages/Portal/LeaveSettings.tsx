import { Link, router, useForm } from '@inertiajs/react';
import { useState, type FormEvent } from 'react';
import { formatDate } from '../../PortalApprovals';
import PortalLayout, { panelClass, type PortalPageProps } from '../../PortalLayout';
import { PageHeading, StatusBadge } from '../../PortalPreview';

type LeaveType = {
    id: string;
    code: string;
    name: string;
    is_active: boolean;
    tracks_balance: boolean;
    annual_allocation_days: number | null;
    min_service_months: number;
    max_carryover_days: number;
    update_url: string;
};

type Props = PortalPageProps & {
    companyName: string;
    pageUrl: string;
    tenantId: string;
    types: LeaveType[];
    typeStoreUrl: string;
    owners: { id: number; name: string }[];
    workflow: number[];
    workflowUrl: string;
    year: number;
    holidays: { id: string; date: string; name: string; delete_url: string }[];
    holidayStoreUrl: string;
};

const inputClass = 'mt-1.5 h-10 w-full rounded-xl border border-[#dfe8df] bg-white px-3 text-xs text-[#34473b] outline-none focus:border-[#6b9b7c] focus:ring-4 focus:ring-[#edf5ec]';
const labelClass = 'text-xs font-semibold text-[#52665a]';
const primaryClass = 'h-10 rounded-xl bg-[#174e40] px-5 text-xs font-semibold text-white hover:bg-[#103d32] disabled:opacity-60';
const quietClass = 'rounded-xl border border-[#dfe8df] px-4 py-2 text-xs font-semibold text-[#28744d] disabled:opacity-60';

function Errors({ errors }: { errors: Partial<Record<string, string>> }) {
    const text = Object.values(errors).join(' ');
    return text ? <p role="alert" className="mt-3 rounded-xl bg-[#fceceb] px-4 py-3 text-xs text-[#a64942]">{text}</p> : null;
}

function TypeForm({ type, url, onDone }: { type: LeaveType | null; url: string; onDone: () => void }) {
    const form = useForm({
        code: type?.code ?? '',
        name: type?.name ?? '',
        is_active: type?.is_active ?? true,
        tracks_balance: type?.tracks_balance ?? true,
        annual_allocation_days: type?.annual_allocation_days?.toString() ?? '',
        min_service_months: type?.min_service_months.toString() ?? '12',
        max_carryover_days: type?.max_carryover_days.toString() ?? '0',
    });

    function submit(event: FormEvent<HTMLFormElement>) {
        event.preventDefault();
        form.transform((data) => ({ ...data, annual_allocation_days: data.annual_allocation_days || null }));
        const options = { preserveScroll: true, onSuccess: onDone };
        if (type) form.patch(url, options);
        else form.post(url, options);
    }

    return <form onSubmit={submit} className="mt-4 rounded-xl bg-[#f8faf8] p-4">
        <div className="grid gap-4 sm:grid-cols-2">
            <label className={labelClass}>Kode<input required maxLength={40} pattern="[A-Za-z0-9._\-]+" value={form.data.code} onChange={(event) => form.setData('code', event.target.value)} className={inputClass} /></label>
            <label className={labelClass}>Nama<input required maxLength={120} value={form.data.name} onChange={(event) => form.setData('name', event.target.value)} className={inputClass} /></label>
        </div>
        <div className="mt-4 flex flex-wrap gap-5 text-xs text-[#52665a]">
            <label className="flex items-center gap-2"><input type="checkbox" checked={form.data.is_active} onChange={(event) => form.setData('is_active', event.target.checked)} />Bisa diajukan karyawan</label>
            <label className="flex items-center gap-2"><input type="checkbox" checked={form.data.tracks_balance} onChange={(event) => form.setData('tracks_balance', event.target.checked)} />Memotong saldo</label>
        </div>
        {form.data.tracks_balance && <><div className="mt-4 grid gap-4 sm:grid-cols-3">
            <label className={labelClass}>Jatah otomatis per tahun (hari)<input type="number" min={1} max={366} value={form.data.annual_allocation_days} onChange={(event) => form.setData('annual_allocation_days', event.target.value)} className={inputClass} /></label>
            <label className={labelClass}>Minimal masa kerja (bulan)<input type="number" required min={0} max={120} value={form.data.min_service_months} onChange={(event) => form.setData('min_service_months', event.target.value)} className={inputClass} /></label>
            <label className={labelClass}>Sisa terbawa, paling banyak (hari)<input type="number" required min={0} max={366} value={form.data.max_carryover_days} onChange={(event) => form.setData('max_carryover_days', event.target.value)} className={inputClass} /></label>
        </div><p className="mt-2 text-[11px] leading-5 text-[#8a9990]">Kosongkan jatah otomatis jika saldo diisi manual di profil karyawan. Saldo yang sudah ada tidak diubah.</p></>}
        <Errors errors={form.errors} />
        <div className="mt-4 flex gap-3"><button type="submit" disabled={form.processing} className={primaryClass}>Simpan</button><button type="button" onClick={onDone} className={quietClass}>Batal</button></div>
    </form>;
}

export default function LeaveSettings(props: Props) {
    const [editing, setEditing] = useState<string | null>(null);
    const workflow = useForm({ approver_user_ids: props.workflow });
    const holiday = useForm({ date: '', name: '' });
    const available = props.owners.filter((owner) => !workflow.data.approver_user_ids.includes(owner.id));
    const ownerName = (id: number) => props.owners.find((owner) => owner.id === id)?.name ?? 'Owner tidak aktif';

    function addHoliday(event: FormEvent<HTMLFormElement>) {
        event.preventDefault();
        holiday.transform((data) => ({ holidays: [data] }));
        holiday.post(props.holidayStoreUrl, { preserveScroll: true, onSuccess: () => holiday.reset() });
    }

    return <PortalLayout {...props} active="leave" title="Pengaturan Cuti">
        <PageHeading eyebrow={props.companyName} title="Pengaturan Cuti" description="Atur jenis cuti, pemberi persetujuan, dan hari libur perusahaan." />
        <Link href={`${props.navigation.leave}?tenant=${props.tenantId}`} className="mt-3 inline-block text-xs font-semibold text-[#28744d]">← Kembali ke pengajuan cuti</Link>

        <section className={`${panelClass} mt-6`} aria-labelledby="types-title">
            <div className="flex flex-wrap items-center justify-between gap-3"><h2 id="types-title" className="font-heading text-base font-bold">Jenis Cuti</h2><button type="button" onClick={() => setEditing('new')} className={quietClass}>Tambah jenis</button></div>
            {editing === 'new' && <TypeForm type={null} url={props.typeStoreUrl} onDone={() => setEditing(null)} />}
            <ul className="mt-3 divide-y divide-[#f0f3ef]">{props.types.map((type) => <li key={type.id} className="py-3 text-xs">
                <div className="flex flex-wrap items-center justify-between gap-3"><div><p className="font-semibold text-[#385a49]">{type.name} <span className="font-normal text-[#9aa79e]">{type.code}</span></p><p className="mt-1 text-[#8a9990]">{!type.tracks_balance ? 'Tidak memotong saldo' : type.annual_allocation_days === null ? 'Saldo diisi manual' : `${type.annual_allocation_days} hari per tahun setelah ${type.min_service_months} bulan kerja, sisa terbawa paling banyak ${type.max_carryover_days} hari`}</p></div>
                    <div className="flex items-center gap-2"><StatusBadge tone={type.is_active ? 'green' : 'neutral'}>{type.is_active ? 'Aktif' : 'Nonaktif'}</StatusBadge><button type="button" onClick={() => setEditing(type.id)} className={quietClass}>Ubah</button></div></div>
                {editing === type.id && <TypeForm type={type} url={type.update_url} onDone={() => setEditing(null)} />}
            </li>)}{props.types.length === 0 && <li className="py-3 text-xs text-[#8a9990]">Belum ada jenis cuti.</li>}</ul>
        </section>

        <section className={`${panelClass} mt-4`} aria-labelledby="workflow-title">
            <h2 id="workflow-title" className="font-heading text-base font-bold">Alur Persetujuan</h2>
            <p className="mt-1 text-xs text-[#8a9990]">Pengajuan harus disetujui berurutan. Perubahan hanya berlaku untuk pengajuan baru.</p>
            <ol className="mt-3 divide-y divide-[#f0f3ef]">{workflow.data.approver_user_ids.map((id, index) => <li key={id} className="flex items-center justify-between gap-3 py-3 text-xs text-[#385a49]"><span>Tahap {index + 1}: <strong>{ownerName(id)}</strong></span><button type="button" onClick={() => workflow.setData('approver_user_ids', workflow.data.approver_user_ids.filter((item) => item !== id))} className="font-semibold text-[#ae514b]">Hapus</button></li>)}{workflow.data.approver_user_ids.length === 0 && <li className="py-3 text-xs text-[#8a9990]">Belum ada pemberi persetujuan. Karyawan belum bisa mengajukan cuti.</li>}</ol>
            {available.length > 0 && <label className={`${labelClass} mt-2 block max-w-sm`}>Tambah tahap<select value="" onChange={(event) => workflow.setData('approver_user_ids', [...workflow.data.approver_user_ids, Number(event.target.value)])} className={inputClass}><option value="">Pilih owner</option>{available.map((owner) => <option key={owner.id} value={owner.id}>{owner.name}</option>)}</select></label>}
            <Errors errors={workflow.errors} />
            <button type="button" disabled={workflow.processing || workflow.data.approver_user_ids.length === 0 || !workflow.isDirty} onClick={() => workflow.put(props.workflowUrl, { preserveScroll: true, onSuccess: () => workflow.setDefaults() })} className={`${primaryClass} mt-4`}>Simpan alur</button>
        </section>

        <section className={`${panelClass} mt-4`} aria-labelledby="holidays-title">
            <div className="flex flex-wrap items-center justify-between gap-3"><h2 id="holidays-title" className="font-heading text-base font-bold">Hari Libur {props.year}</h2><div className="flex gap-2">{[props.year - 1, props.year + 1].map((year) => <Link key={year} href={`${props.pageUrl}?tenant=${props.tenantId}&year=${year}`} preserveScroll className={quietClass}>{year}</Link>)}</div></div>
            <p className="mt-1 text-xs text-[#8a9990]">Hari libur tidak memotong saldo cuti dan tidak dihitung sebagai ketidakhadiran. Pengajuan yang sudah dibuat tidak dihitung ulang.</p>
            <ul className="mt-3 divide-y divide-[#f0f3ef]">{props.holidays.map((item) => <li key={item.id} className="flex items-center justify-between gap-3 py-3 text-xs text-[#385a49]"><span><strong>{formatDate(item.date)}</strong> · {item.name}</span><button type="button" onClick={() => { if (window.confirm(`Hapus ${item.name}?`)) router.delete(item.delete_url, { preserveScroll: true }); }} className="font-semibold text-[#ae514b]">Hapus</button></li>)}{props.holidays.length === 0 && <li className="py-3 text-xs text-[#8a9990]">Belum ada hari libur untuk tahun ini.</li>}</ul>
            <form onSubmit={addHoliday} className="mt-3 flex flex-wrap items-end gap-3 border-t border-[#edf1ed] pt-4">
                <label className={labelClass}>Tanggal<input type="date" required value={holiday.data.date} onChange={(event) => holiday.setData('date', event.target.value)} className={inputClass} /></label>
                <label className={`${labelClass} min-w-[200px] flex-1`}>Nama<input required maxLength={120} value={holiday.data.name} onChange={(event) => holiday.setData('name', event.target.value)} className={inputClass} /></label>
                <button type="submit" disabled={holiday.processing} className={primaryClass}>Tambah hari libur</button>
            </form>
            <Errors errors={holiday.errors} />
        </section>
    </PortalLayout>;
}

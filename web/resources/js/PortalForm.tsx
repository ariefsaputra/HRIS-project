import { router, useForm } from '@inertiajs/react';
import { useId, type ReactNode } from 'react';
import { panelClass } from './PortalLayout';

export const inputClass = 'mt-1.5 h-10 w-full rounded-xl border border-[#dfe8df] bg-white px-3 text-xs text-[#34473b] outline-none focus:border-[#6b9b7c] focus:ring-4 focus:ring-[#edf5ec]';
export const labelClass = 'text-xs font-semibold text-[#52665a]';
export const primaryClass = 'inline-flex h-10 items-center rounded-xl bg-[#174e40] px-5 text-xs font-semibold text-white hover:bg-[#103d32] disabled:opacity-60';
export const quietClass = 'rounded-xl border border-[#dfe8df] px-4 py-2 text-xs font-semibold text-[#28744d] disabled:opacity-60';

export type TenantOption = { id: string; name: string; role: string };

export type Paginated<Row> = { data: Row[]; total: number; current_page: number; last_page: number; prev_page_url: string | null; next_page_url: string | null };

export function rupiah(amount: string | number) {
    return new Intl.NumberFormat('id-ID', { style: 'currency', currency: 'IDR', minimumFractionDigits: 0, maximumFractionDigits: 2 }).format(Number(amount));
}

export function monthName(month: string) {
    return new Intl.DateTimeFormat('id-ID', { month: 'long', year: 'numeric', timeZone: 'UTC' }).format(new Date(`${month}-01T00:00:00Z`));
}

export function Errors({ errors }: { errors: Partial<Record<string, string>> }) {
    const text = [...new Set(Object.values(errors))].join(' ');
    return text ? <p role="alert" className="mt-3 rounded-xl bg-[#fceceb] px-4 py-3 text-xs text-[#a64942]">{text}</p> : null;
}

export function TenantPicker({ tenants, selected, url, children }: { tenants: TenantOption[]; selected: string | null; url: string; children?: ReactNode }) {
    return <div className={`${panelClass} mt-6 flex flex-wrap items-end gap-4`}>
        <label className={`${labelClass} min-w-[220px] flex-1`}>Perusahaan<select value={selected ?? ''} onChange={(event) => router.get(url, event.target.value ? { tenant: event.target.value } : {})} className={inputClass}><option value="">Pilih perusahaan</option>{tenants.map((tenant) => <option key={tenant.id} value={tenant.id}>{tenant.name} ({tenant.role === 'owner' ? 'Owner' : 'HR'})</option>)}</select></label>
        {children}
    </div>;
}

export function WorkflowEditor({ title = 'Alur Persetujuan', owners, approvers, url, emptyText }: { title?: string; owners: { id: number; name: string }[]; approvers: number[]; url: string; emptyText: string }) {
    const workflow = useForm({ approver_user_ids: approvers });
    const titleId = useId();
    const ids = workflow.data.approver_user_ids;
    const available = owners.filter((owner) => !ids.includes(owner.id));
    const ownerName = (id: number) => owners.find((owner) => owner.id === id)?.name ?? 'Owner tidak aktif';

    return <section className={`${panelClass} mt-4`} aria-labelledby={titleId}>
        <h2 id={titleId} className="font-heading text-base font-bold">{title}</h2>
        <p className="mt-1 text-xs text-[#8a9990]">Pengajuan harus disetujui berurutan. Perubahan hanya berlaku untuk pengajuan baru.</p>
        <ol className="mt-3 divide-y divide-[#f0f3ef]">{ids.map((id, index) => <li key={id} className="flex items-center justify-between gap-3 py-3 text-xs text-[#385a49]"><span>Tahap {index + 1}: <strong>{ownerName(id)}</strong></span><button type="button" onClick={() => workflow.setData('approver_user_ids', ids.filter((item) => item !== id))} className="font-semibold text-[#ae514b]">Hapus</button></li>)}{ids.length === 0 && <li className="py-3 text-xs text-[#8a9990]">{emptyText}</li>}</ol>
        {available.length > 0 && <label className={`${labelClass} mt-2 block max-w-sm`}>Tambah tahap<select value="" onChange={(event) => workflow.setData('approver_user_ids', [...ids, Number(event.target.value)])} className={inputClass}><option value="">Pilih owner</option>{available.map((owner) => <option key={owner.id} value={owner.id}>{owner.name}</option>)}</select></label>}
        <Errors errors={workflow.errors} />
        <button type="button" disabled={workflow.processing || ids.length === 0 || !workflow.isDirty} onClick={() => workflow.put(url, { preserveScroll: true, onSuccess: () => workflow.setDefaults() })} className={`${primaryClass} mt-4`}>Simpan alur</button>
    </section>;
}

export function Pager({ page }: { page: Paginated<unknown> }) {
    if (!page.prev_page_url && !page.next_page_url) return null;
    return <nav aria-label="Halaman" className="flex items-center justify-end gap-3 border-t border-[#edf1ed] px-5 py-4 text-xs">
        <span className="text-[#8a9990]">Halaman {page.current_page} dari {page.last_page}</span>
        {page.prev_page_url && <button type="button" onClick={() => router.get(page.prev_page_url!)} className="font-semibold text-[#28744d]">Sebelumnya</button>}
        {page.next_page_url && <button type="button" onClick={() => router.get(page.next_page_url!)} className="font-semibold text-[#28744d]">Berikutnya</button>}
    </nav>;
}

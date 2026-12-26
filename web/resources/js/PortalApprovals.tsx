import { Link, router, useForm } from '@inertiajs/react';
import { CheckCircleIcon } from '@phosphor-icons/react/CheckCircle';
import { ClockIcon } from '@phosphor-icons/react/Clock';
import { FilesIcon } from '@phosphor-icons/react/Files';
import { XCircleIcon } from '@phosphor-icons/react/XCircle';
import { useState, type FormEvent, type ReactNode } from 'react';
import { Errors, primaryClass } from './PortalForm';
import { panelClass, type PortalPageProps } from './PortalLayout';
import { PreviewStats, SearchField, StatusBadge } from './PortalPreview';

type RequestStatus = 'pending' | 'approved' | 'rejected' | 'cancelled' | 'superseded';

export type ApprovalRow = {
    id: string;
    employee_name: string;
    employee_number: string;
    reason: string;
    status: RequestStatus;
    current_step: number | null;
    step_count: number;
    decision_reason: string | null;
    decision_url: string | null;
    current_approver_id?: number | null;
    reassign_url?: string | null;
};

type Owner = { id: number; name: string };

export type ApprovalPageProps<Row extends ApprovalRow> = PortalPageProps & {
    tenants: { id: string; name: string; role: string }[];
    selectedTenantId: string | null;
    canDecide: boolean;
    status: RequestStatus | '';
    search: string;
    requests: { data: Row[]; total: number; current_page: number; last_page: number; prev_page_url: string | null; next_page_url: string | null } | null;
    counts: Partial<Record<RequestStatus, number>> | null;
    missingSetup: string[];
    owners?: Owner[];
};

const statuses: Record<RequestStatus, { label: string; tone: 'green' | 'amber' | 'red' | 'neutral' }> = {
    pending: { label: 'Menunggu', tone: 'amber' },
    approved: { label: 'Disetujui', tone: 'green' },
    rejected: { label: 'Ditolak', tone: 'red' },
    cancelled: { label: 'Dibatalkan', tone: 'neutral' },
    superseded: { label: 'Dikoreksi langsung', tone: 'neutral' },
};

const inputClass = 'mt-1.5 w-full rounded-xl border border-[#dfe8df] bg-white px-3 py-2.5 text-sm text-[#34473b] outline-none focus:border-[#6b9b7c] focus:ring-4 focus:ring-[#edf5ec]';

export function formatDateTime(value: string, timeZone: string) {
    return new Intl.DateTimeFormat('id-ID', { day: 'numeric', month: 'short', hour: '2-digit', minute: '2-digit', timeZone, timeZoneName: 'short' }).format(new Date(value));
}

export function formatDate(date: string) {
    return new Intl.DateTimeFormat('id-ID', { day: 'numeric', month: 'short', year: 'numeric', timeZone: 'UTC' }).format(new Date(`${date}T00:00:00Z`));
}

function approverName(row: ApprovalRow, owners: Owner[]) {
    return owners.find((owner) => owner.id === row.current_approver_id)?.name ?? 'Owner tidak aktif';
}

function DecisionForm({ row, summary, onClose, onStart, onError, onSaved }: { row: ApprovalRow & { decision_url: string }; summary: string; onClose: () => void; onStart: () => void; onError: (message: string) => void; onSaved: (message: string) => void }) {
    const [rejecting, setRejecting] = useState(false);
    const form = useForm<{ decision: 'approve' | 'reject'; reason: string }>({ decision: 'approve', reason: '' });

    function decide(decision: 'approve' | 'reject') {
        form.transform((data) => decision === 'reject' ? { decision, reason: data.reason } : { decision });
        form.post(row.decision_url, {
            preserveScroll: true,
            preserveState: true,
            onStart,
            onError: (errors) => onError(Object.values(errors).join(' ')),
            onSuccess: () => onSaved(decision === 'approve' ? `Persetujuan untuk ${row.employee_name} tersimpan.` : `Pengajuan ${row.employee_name} ditolak.`),
        });
    }

    function reject(event: FormEvent<HTMLFormElement>) {
        event.preventDefault();
        decide('reject');
    }

    return <section className={`${panelClass} mt-4`} aria-labelledby="decision-title">
        <div className="flex flex-wrap items-start justify-between gap-3"><div><h2 id="decision-title" className="font-heading text-base font-bold">Tinjau pengajuan {row.employee_name}</h2><p className="mt-1 text-xs text-[#8a9990]">{summary}{row.step_count > 1 && ` · Tahap ${row.current_step} dari ${row.step_count}`}</p></div><button type="button" onClick={onClose} disabled={form.processing} className="text-xs font-semibold text-[#60766a] hover:text-[#174e40]">Tutup</button></div>
        <p className="mt-4 text-xs font-semibold text-[#52665a]">Alasan pengajuan</p>
        <p className="mt-1 text-sm break-words whitespace-pre-line text-[#34473b]">{row.reason}</p>
        {rejecting ? <form onSubmit={reject} className="mt-4">
            <label className="text-xs font-semibold text-[#52665a]">Alasan penolakan *<textarea rows={3} required maxLength={2000} value={form.data.reason} onChange={(event) => form.setData('reason', event.target.value)} className={inputClass} /></label>
            <p className="mt-1 text-[11px] text-[#8a9990]">Alasan ini dapat dibaca karyawan.</p>
            <div className="mt-4 flex items-center gap-3"><button type="submit" disabled={form.processing || form.data.reason.trim() === ''} className="rounded-xl bg-[#ae514b] px-5 py-2.5 text-xs font-semibold text-white hover:bg-[#96423d] disabled:opacity-60">{form.processing ? 'Menyimpan...' : 'Tolak pengajuan'}</button><button type="button" disabled={form.processing} onClick={() => setRejecting(false)} className="rounded-xl border border-[#dfe8df] px-5 py-2.5 text-xs font-semibold text-[#60766a]">Kembali</button></div>
        </form> : <div className="mt-5 flex items-center gap-3"><button type="button" disabled={form.processing} onClick={() => decide('approve')} className="rounded-xl bg-[#174e40] px-5 py-2.5 text-xs font-semibold text-white hover:bg-[#103d32] disabled:opacity-60">{form.processing ? 'Menyimpan...' : 'Setujui'}</button><button type="button" disabled={form.processing} onClick={() => setRejecting(true)} className="rounded-xl border border-[#ecd3d1] px-5 py-2.5 text-xs font-semibold text-[#ae514b]">Tolak</button></div>}
    </section>;
}

function ReassignForm({ row, owners, summary, onClose, onSaved }: { row: ApprovalRow & { reassign_url: string }; owners: Owner[]; summary: string; onClose: () => void; onSaved: (message: string) => void }) {
    const form = useForm({ expected_approver_user_id: row.current_approver_id, approver_user_id: '' });
    const choices = owners.filter((owner) => owner.id !== row.current_approver_id);
    const chosen = choices.find((owner) => String(owner.id) === form.data.approver_user_id);

    function submit(event: FormEvent<HTMLFormElement>) {
        event.preventDefault();
        form.post(row.reassign_url, {
            preserveScroll: true,
            preserveState: true,
            onSuccess: () => onSaved(`Pengajuan ${row.employee_name} dialihkan ke ${chosen?.name}.`),
        });
    }

    return <section className={`${panelClass} mt-4`} aria-labelledby="reassign-title">
        <div className="flex flex-wrap items-start justify-between gap-3"><div><h2 id="reassign-title" className="font-heading text-base font-bold">Alihkan persetujuan {row.employee_name}</h2><p className="mt-1 text-xs text-[#8a9990]">{summary}{row.step_count > 1 && ` · Tahap ${row.current_step} dari ${row.step_count}`}</p></div><button type="button" onClick={onClose} disabled={form.processing} className="text-xs font-semibold text-[#60766a] hover:text-[#174e40]">Tutup</button></div>
        <p className="mt-4 text-xs text-[#52665a]">Saat ini menunggu: <strong>{approverName(row, owners)}</strong></p>
        <form onSubmit={submit} className="mt-3">
            <label className="block max-w-sm text-xs font-semibold text-[#52665a]">Alihkan ke *<select required value={form.data.approver_user_id} onChange={(event) => form.setData('approver_user_id', event.target.value)} className={inputClass}><option value="">Pilih owner</option>{choices.map((owner) => <option key={owner.id} value={owner.id}>{owner.name}</option>)}</select></label>
            <p className="mt-1 text-[11px] text-[#8a9990]">Owner yang dipilih akan diberi tahu. Alur persetujuan untuk pengajuan lain tidak berubah.</p>
            <Errors errors={form.errors} />
            <button type="submit" disabled={form.processing || !chosen} className={`${primaryClass} mt-4`}>{form.processing ? 'Menyimpan...' : 'Alihkan'}</button>
        </form>
    </section>;
}

export default function PortalApprovals<Row extends ApprovalRow>({ page, url, title, noun, columns, cells, summary }: {
    page: ApprovalPageProps<Row>;
    url: string;
    title: string;
    noun: string;
    columns: string[];
    cells: (row: Row) => ReactNode[];
    summary: (row: Row) => string;
}) {
    const { tenants, selectedTenantId, canDecide, requests, counts, missingSetup, status, owners = [] } = page;
    const [search, setSearch] = useState(page.search);
    const [reviewingId, setReviewingId] = useState<string | null>(null);
    const [reassigningId, setReassigningId] = useState<string | null>(null);
    const [message, setMessage] = useState('');
    const [actionError, setActionError] = useState('');
    const reviewing = requests?.data.find((row) => row.id === reviewingId);
    const reassigning = requests?.data.find((row) => row.id === reassigningId);
    const headings = ['Karyawan', ...columns, 'Alasan', 'Status', ...(canDecide ? ['Tindakan'] : [])];

    function changeTenant(tenant: string) {
        setSearch('');
        setReviewingId(null);
        setReassigningId(null);
        setMessage('');
        setActionError('');
        router.get(url, tenant ? { tenant } : {});
    }

    function filter(nextStatus: string) {
        setReviewingId(null);
        setReassigningId(null);
        setMessage('');
        setActionError('');
        router.get(url, { tenant: selectedTenantId, status: nextStatus || undefined, search: search.trim() || undefined }, { preserveState: true });
    }

    return <>
        <div className={`${panelClass} mt-6 flex flex-wrap items-end gap-4`}><label className="min-w-[220px] flex-1 text-xs font-semibold text-[#52665a]">Perusahaan<select value={selectedTenantId ?? ''} onChange={(event) => changeTenant(event.target.value)} className={inputClass}><option value="">Pilih perusahaan</option>{tenants.map((tenant) => <option key={tenant.id} value={tenant.id}>{tenant.name} ({tenant.role === 'owner' ? 'Owner' : 'HR'})</option>)}</select></label><p className="pb-2 text-xs text-[#8a9990]">{selectedTenantId ? canDecide ? 'Anda dapat memutuskan pengajuan yang menunggu persetujuan Anda.' : 'HR dapat melihat pengajuan. Keputusan hanya untuk owner.' : `Pilih perusahaan untuk melihat pengajuan ${noun}.`}</p></div>
        {missingSetup.length > 0 && <p role="note" className="mt-4 rounded-xl border border-[#eadfbb] bg-[#fffbef] px-4 py-3 text-xs leading-5 text-[#856d35]">Karyawan belum dapat mengajukan {noun} karena {missingSetup.join(' dan ')} belum diatur.</p>}
        {message && <p role="status" className="mt-4 rounded-xl bg-[#eaf6ed] px-4 py-3 text-xs text-[#3d8056]">{message}</p>}
        {actionError && <p role="alert" className="mt-4 rounded-xl bg-[#fceceb] px-4 py-3 text-xs text-[#a64942]">{actionError}</p>}
        {counts && <PreviewStats items={[
            { label: 'Total Pengajuan', value: Object.values(counts).reduce((total, count) => total + count, 0), detail: 'Semua status', icon: FilesIcon },
            { label: 'Menunggu', value: counts.pending ?? 0, detail: 'Belum selesai diputuskan', icon: ClockIcon },
            { label: 'Disetujui', value: counts.approved ?? 0, detail: 'Seluruh tahap disetujui', icon: CheckCircleIcon },
            { label: 'Ditolak', value: counts.rejected ?? 0, detail: 'Pengajuan tidak disetujui', icon: XCircleIcon },
        ]} />}
        {reviewing?.decision_url && <DecisionForm key={reviewing.id} row={{ ...reviewing, decision_url: reviewing.decision_url }} summary={summary(reviewing)} onClose={() => { setReviewingId(null); setActionError(''); }} onStart={() => setActionError('')} onError={setActionError} onSaved={(text) => { setReviewingId(null); setMessage(text); }} />}
        {reassigning?.reassign_url && <ReassignForm key={reassigning.id} row={{ ...reassigning, reassign_url: reassigning.reassign_url }} owners={owners} summary={summary(reassigning)} onClose={() => setReassigningId(null)} onSaved={(text) => { setReassigningId(null); setMessage(text); }} />}
        {requests && <section className={`${panelClass} mt-4 !p-0`}>
            <div className="flex flex-wrap items-end justify-between gap-4 border-b border-[#edf1ed] p-5"><div><h2 className="font-heading text-base font-bold tracking-[-0.03em]">{title}</h2><p className="mt-1 text-xs text-[#9aa79e]">{requests.total} pengajuan · Halaman {requests.current_page} dari {requests.last_page}</p></div>
                <form onSubmit={(event) => { event.preventDefault(); filter(status); }} className="flex w-full flex-wrap items-end gap-2 sm:w-auto"><select aria-label="Status pengajuan" value={status} onChange={(event) => filter(event.target.value)} className="h-10 rounded-xl border border-[#e4eae4] bg-white px-3 text-xs text-[#52665a]"><option value="">Semua status</option>{Object.entries(statuses).filter(([value]) => value !== 'superseded').map(([value, { label }]) => <option key={value} value={value}>{label}</option>)}</select><SearchField value={search} onChange={setSearch} label="Cari nama atau nomor karyawan" /><button type="submit" className="h-10 rounded-xl border border-[#dfe8df] px-4 text-xs font-semibold text-[#52665a] hover:bg-[#f5f8f4]">Cari</button></form></div>
            <div className="overflow-x-auto"><table className="w-full min-w-[800px] text-left text-xs"><thead className="bg-[#f8faf8] text-[10px] font-semibold tracking-wider text-[#91a095] uppercase"><tr>{headings.map((heading) => <th key={heading} scope="col" className="px-5 py-3">{heading}</th>)}</tr></thead><tbody className="divide-y divide-[#f0f3ef]">{requests.data.map((row) => <tr key={row.id} className="align-top text-[#74847a] hover:bg-[#fafcf9]">
                <td className="px-5 py-4"><p className="font-semibold text-[#34473b]">{row.employee_name}</p><p className="mt-1 text-[11px] text-[#9aa79e]">{row.employee_number}</p></td>
                {cells(row).map((cell, index) => <td key={columns[index]} className="px-5 py-4">{cell}</td>)}
                <td className="max-w-[260px] px-5 py-4 break-words"><p className="line-clamp-3">{row.reason}</p>{row.decision_reason && <p className="mt-1.5 text-[#ba655e]">Ditolak: {row.decision_reason}</p>}</td>
                <td className="px-5 py-4"><StatusBadge tone={statuses[row.status].tone}>{statuses[row.status].label}</StatusBadge>{row.current_step !== null && row.step_count > 1 && <p className="mt-1.5 text-[11px] whitespace-nowrap text-[#9aa79e]">Tahap {row.current_step} dari {row.step_count}</p>}</td>
                {canDecide && <td className="px-5 py-4">{row.decision_url ? <button type="button" onClick={() => { setReviewingId(row.id); setReassigningId(null); setMessage(''); setActionError(''); }} className="font-semibold text-[#28744d]">Tinjau</button> : row.status === 'pending' ? `Menunggu ${approverName(row, owners)}` : '—'}{row.reassign_url && owners.some((owner) => owner.id !== row.current_approver_id) && <button type="button" onClick={() => { setReassigningId(row.id); setReviewingId(null); setMessage(''); setActionError(''); }} className="mt-1.5 block font-semibold text-[#60766a] hover:text-[#174e40]">Alihkan</button>}</td>}
            </tr>)}</tbody></table></div>
            {requests.data.length === 0 && <p className="px-5 py-10 text-center text-sm text-[#8a9990]">{status || page.search ? 'Tidak ada pengajuan yang cocok.' : `Belum ada pengajuan ${noun}.`}</p>}
            {(requests.prev_page_url || requests.next_page_url) && <div className="flex justify-end gap-3 border-t border-[#edf1ed] px-5 py-4 text-xs">{requests.prev_page_url && <Link href={requests.prev_page_url} className="font-semibold text-[#28744d]">Sebelumnya</Link>}{requests.next_page_url && <Link href={requests.next_page_url} className="font-semibold text-[#28744d]">Berikutnya</Link>}</div>}
        </section>}
    </>;
}

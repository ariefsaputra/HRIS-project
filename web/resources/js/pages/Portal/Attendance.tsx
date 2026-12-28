import { Link, router, usePage } from '@inertiajs/react';
import { useState, type FormEvent } from 'react';
import { formatDate, formatDateTime } from '../../PortalApprovals';
import PortalLayout, { panelClass, type PortalPageProps } from '../../PortalLayout';
import { PageHeading, SearchField, StatusBadge } from '../../PortalPreview';

type RecordStatus = 'clocked_in' | 'completed' | 'missing_clock_out';

type AttendanceRow = {
    id: string;
    employee_name: string;
    employee_number: string;
    work_date: string;
    timezone: string;
    shift: string | null;
    location: string | null;
    clock_out_location: string | null;
    clocked_in_at: string | null;
    clocked_out_at: string | null;
    status: RecordStatus;
    late_minutes: number;
    outside_window_reason: string | null;
    early_departure_minutes: number;
    early_departure_reason: string | null;
    worked_minutes: number;
    corrected: boolean;
};

type Props = PortalPageProps & {
    tenants: { id: string; name: string; role: string }[];
    selectedTenantId: string | null;
    status: RecordStatus | '';
    search: string;
    from: string;
    to: string;
    records: { data: AttendanceRow[]; total: number; current_page: number; last_page: number; prev_page_url: string | null; next_page_url: string | null } | null;
    correctionsUrl: string;
    pendingCorrections: number;
};

const statuses: Record<RecordStatus, { label: string; tone: 'green' | 'amber' | 'red' }> = {
    clocked_in: { label: 'Sedang bekerja', tone: 'amber' },
    completed: { label: 'Selesai', tone: 'green' },
    missing_clock_out: { label: 'Lupa absen pulang', tone: 'red' },
};

const inputClass = 'mt-1.5 h-10 w-full rounded-xl border border-[#dfe8df] bg-white px-3 text-xs text-[#34473b] outline-none focus:border-[#6b9b7c] focus:ring-4 focus:ring-[#edf5ec]';

function duration(minutes: number) {
    return `${Math.floor(minutes / 60)} jam ${minutes % 60} menit`;
}

export default function Attendance(props: Props) {
    const { tenants, selectedTenantId, records, navigation } = props;
    const errors = usePage().props.errors as Record<string, string>;
    const [filters, setFilters] = useState({ from: props.from, to: props.to, status: props.status, search: props.search });

    function submit(event: FormEvent<HTMLFormElement>) {
        event.preventDefault();
        router.get(navigation.attendance, {
            tenant: selectedTenantId,
            from: filters.from,
            to: filters.to,
            status: filters.status || undefined,
            search: filters.search.trim() || undefined,
        }, { preserveState: true });
    }

    return <PortalLayout {...props} active="attendance" title="Absensi">
        <PageHeading eyebrow="Kehadiran tim" title="Absensi" description="Lihat catatan absensi karyawan dan putuskan pengajuan koreksi." />
        <div className={`${panelClass} mt-6 flex flex-wrap items-end justify-between gap-4`}>
            <label className="min-w-[220px] flex-1 text-xs font-semibold text-[#52665a]">Perusahaan<select value={selectedTenantId ?? ''} onChange={(event) => router.get(navigation.attendance, event.target.value ? { tenant: event.target.value } : {})} className={inputClass}><option value="">Pilih perusahaan</option>{tenants.map((tenant) => <option key={tenant.id} value={tenant.id}>{tenant.name} ({tenant.role === 'owner' ? 'Owner' : 'HR'})</option>)}</select></label>
            {selectedTenantId && <Link href={props.correctionsUrl} className="flex h-10 items-center rounded-xl border border-[#dfe8df] px-4 text-xs font-semibold text-[#28744d] hover:bg-[#f5f8f4]">Pengajuan koreksi{props.pendingCorrections > 0 && ` (${props.pendingCorrections} menunggu)`}</Link>}
        </div>
        {records && <section className={`${panelClass} mt-4 !p-0`}>
            <div className="border-b border-[#edf1ed] p-5">
                <h2 className="font-heading text-base font-bold tracking-[-0.03em]">Catatan Kehadiran</h2>
                <p className="mt-1 text-xs text-[#9aa79e]">{records.total} catatan · Halaman {records.current_page} dari {records.last_page}</p>
                <form onSubmit={submit} className="mt-4 flex flex-wrap items-end gap-3">
                    <label className="text-xs font-semibold text-[#52665a]">Dari<input type="date" required value={filters.from} onChange={(event) => setFilters({ ...filters, from: event.target.value })} className={inputClass} /></label>
                    <label className="text-xs font-semibold text-[#52665a]">Sampai<input type="date" required min={filters.from} value={filters.to} onChange={(event) => setFilters({ ...filters, to: event.target.value })} className={inputClass} /></label>
                    <label className="text-xs font-semibold text-[#52665a]">Status<select value={filters.status} onChange={(event) => setFilters({ ...filters, status: event.target.value as RecordStatus | '' })} className={inputClass}><option value="">Semua status</option>{Object.entries(statuses).map(([value, { label }]) => <option key={value} value={value}>{label}</option>)}</select></label>
                    <SearchField value={filters.search} onChange={(search) => setFilters({ ...filters, search })} label="Cari nama atau nomor karyawan" />
                    <button type="submit" className="h-10 rounded-xl bg-[#174e40] px-5 text-xs font-semibold text-white hover:bg-[#103d32]">Tampilkan</button>
                </form>
                {(errors.from || errors.to) && <p role="alert" className="mt-3 text-xs text-[#a64942]">{errors.to || errors.from}</p>}
            </div>
            <div className="overflow-x-auto"><table className="w-full min-w-[820px] text-left text-xs"><thead className="bg-[#f8faf8] text-[10px] font-semibold tracking-wider text-[#91a095] uppercase"><tr>{['Karyawan', 'Tanggal kerja', 'Shift', 'Masuk', 'Pulang', 'Jam kerja', 'Status'].map((heading) => <th key={heading} scope="col" className="px-5 py-3">{heading}</th>)}</tr></thead><tbody className="divide-y divide-[#f0f3ef]">{records.data.map((row) => <tr key={row.id} className="align-top text-[#74847a] hover:bg-[#fafcf9]">
                <td className="px-5 py-4"><p className="font-semibold text-[#34473b]">{row.employee_name}</p><p className="mt-1 text-[11px] text-[#9aa79e]">{row.employee_number}</p></td>
                <td className="px-5 py-4">{formatDate(row.work_date)}</td>
                <td className="px-5 py-4">{row.shift ?? '—'}<p className="mt-1 text-[11px] text-[#9aa79e]">{row.location}</p>{row.clock_out_location && row.clock_out_location !== row.location && <p className="mt-1 text-[11px] text-[#9aa79e]">Pulang di {row.clock_out_location}</p>}</td>
                <td className="px-5 py-4">{row.clocked_in_at ? formatDateTime(row.clocked_in_at, row.timezone) : '—'}{row.late_minutes > 0 && <p className="mt-1 text-[11px] text-[#ba655e]">Terlambat {row.late_minutes} menit</p>}{row.outside_window_reason && <p className="mt-1 max-w-[220px] text-[11px] break-words whitespace-pre-line text-[#74847a]">Di luar jam absen masuk. Alasan: {row.outside_window_reason}</p>}</td>
                <td className="px-5 py-4">{row.clocked_out_at ? formatDateTime(row.clocked_out_at, row.timezone) : '—'}{row.early_departure_minutes > 0 && <p className="mt-1 text-[11px] text-[#ba655e]">Pulang {row.early_departure_minutes} menit lebih awal</p>}{row.early_departure_reason && <p className="mt-1 max-w-[220px] text-[11px] break-words whitespace-pre-line text-[#74847a]">Alasan: {row.early_departure_reason}</p>}{row.corrected && <p className="mt-1 text-[11px] text-[#9aa79e]">Dikoreksi</p>}</td>
                <td className="px-5 py-4">{row.status === 'completed' ? duration(row.worked_minutes) : '—'}</td>
                <td className="px-5 py-4"><StatusBadge tone={statuses[row.status].tone}>{statuses[row.status].label}</StatusBadge></td>
            </tr>)}</tbody></table></div>
            {records.data.length === 0 && <p className="px-5 py-10 text-center text-sm text-[#8a9990]">Tidak ada catatan absensi pada rentang ini.</p>}
            {(records.prev_page_url || records.next_page_url) && <div className="flex justify-end gap-3 border-t border-[#edf1ed] px-5 py-4 text-xs">{records.prev_page_url && <Link href={records.prev_page_url} className="font-semibold text-[#28744d]">Sebelumnya</Link>}{records.next_page_url && <Link href={records.next_page_url} className="font-semibold text-[#28744d]">Berikutnya</Link>}</div>}
        </section>}
    </PortalLayout>;
}

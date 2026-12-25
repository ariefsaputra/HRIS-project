import { router } from '@inertiajs/react';
import { AirplaneTiltIcon } from '@phosphor-icons/react/AirplaneTilt';
import { CalendarCheckIcon } from '@phosphor-icons/react/CalendarCheck';
import { UsersThreeIcon } from '@phosphor-icons/react/UsersThree';
import { WalletIcon } from '@phosphor-icons/react/Wallet';
import { useState } from 'react';
import { inputClass, labelClass, monthName, Pager, quietClass, TenantPicker, type Paginated, type TenantOption } from '../../PortalForm';
import PortalLayout, { panelClass, type PortalPageProps } from '../../PortalLayout';
import { PageHeading, PreviewStats, SearchField } from '../../PortalPreview';

type RecapRow = {
    employee: { id: string; employee_number: string; display_name: string };
    scheduled_days: number;
    present_days: number;
    late_days: number;
    leave_days: number;
    absent_days: number;
    missing_clock_out_days: number;
    worked_minutes: number;
};

type Props = PortalPageProps & {
    tenants: TenantOption[];
    selectedTenantId: string | null;
    search: string;
    month: string;
    report: {
        active_employees: number;
        attendance: { records: number; late: number; worked_minutes: number };
        leave: { total: number; counts: Record<'pending' | 'approved' | 'rejected' | 'cancelled', number> };
        payslips: number;
        recap: Paginated<RecapRow>;
    } | null;
};

export default function Reports(props: Props) {
    const { report, month } = props;
    const [search, setSearch] = useState(props.search);
    const filter = (nextMonth: string) => router.get(props.navigation.reports, { tenant: props.selectedTenantId, month: nextMonth, search: search.trim() || undefined }, { preserveState: true, preserveScroll: true });

    return <PortalLayout {...props} active="reports" title="Laporan">
        <PageHeading eyebrow="Analisis & ringkasan" title="Laporan" description="Ringkasan kehadiran, cuti, dan penggajian per bulan." />
        <TenantPicker tenants={props.tenants} selected={props.selectedTenantId} url={props.navigation.reports}>
            {report && <label className={labelClass}>Bulan<input type="month" required value={month} onChange={(event) => event.target.value && filter(event.target.value)} className={inputClass} /></label>}
        </TenantPicker>
        {!report && <p className="mt-4 text-xs text-[#8a9990]">Pilih perusahaan untuk melihat laporan.</p>}
        {report && <>
            <PreviewStats items={[
                { label: 'Karyawan Aktif', value: report.active_employees, detail: 'Saat ini', icon: UsersThreeIcon },
                { label: 'Absensi Masuk', value: report.attendance.records, detail: `${report.attendance.late} terlambat`, icon: CalendarCheckIcon },
                { label: 'Pengajuan Cuti', value: report.leave.total, detail: `${report.leave.counts.approved} disetujui, ${report.leave.counts.pending} menunggu`, icon: AirplaneTiltIcon },
                { label: 'Slip Diterbitkan', value: report.payslips, detail: monthName(month), icon: WalletIcon },
            ]} />
            <section className={`${panelClass} mt-4 !p-0`} aria-labelledby="recap-title">
                <div className="flex flex-wrap items-end justify-between gap-4 border-b border-[#edf1ed] p-5"><div><h2 id="recap-title" className="font-heading text-base font-bold">Rekap Kehadiran {monthName(month)}</h2><p className="mt-1 text-xs text-[#9aa79e]">Tidak hadir dihitung untuk hari kerja yang sudah lewat tanpa absensi atau cuti.</p></div>
                    <form onSubmit={(event) => { event.preventDefault(); filter(month); }} className="flex w-full items-end gap-2 sm:w-auto"><SearchField value={search} onChange={setSearch} label="Cari nama atau nomor karyawan" /><button type="submit" className={`${quietClass} h-10`}>Cari</button></form></div>
                <div className="overflow-x-auto"><table className="w-full min-w-[860px] text-left text-xs"><thead className="bg-[#f8faf8] text-[10px] font-semibold tracking-wider text-[#91a095] uppercase"><tr>{['Karyawan', 'Hari kerja', 'Hadir', 'Terlambat', 'Cuti', 'Tidak hadir', 'Lupa absen pulang', 'Jam kerja'].map((heading) => <th key={heading} scope="col" className="px-5 py-3">{heading}</th>)}</tr></thead><tbody className="divide-y divide-[#f0f3ef]">{report.recap.data.map((row) => <tr key={row.employee.id} className="text-[#74847a] hover:bg-[#fafcf9]">
                    <td className="px-5 py-4"><p className="font-semibold text-[#34473b]">{row.employee.display_name}</p><p className="mt-1 text-[11px] text-[#9aa79e]">{row.employee.employee_number}</p></td>
                    <td className="px-5 py-4">{row.scheduled_days}</td><td className="px-5 py-4">{row.present_days}</td><td className="px-5 py-4">{row.late_days}</td><td className="px-5 py-4">{row.leave_days}</td>
                    <td className={`px-5 py-4 ${row.absent_days > 0 ? 'font-semibold text-[#ba655e]' : ''}`}>{row.absent_days}</td><td className="px-5 py-4">{row.missing_clock_out_days}</td>
                    <td className="px-5 py-4 whitespace-nowrap">{Math.floor(row.worked_minutes / 60)} jam {row.worked_minutes % 60} menit</td>
                </tr>)}</tbody></table></div>
                {report.recap.data.length === 0 && <p className="px-5 py-10 text-center text-sm text-[#8a9990]">{props.search ? 'Tidak ada karyawan yang cocok.' : 'Belum ada karyawan aktif.'}</p>}
                <Pager page={report.recap} />
            </section>
        </>}
    </PortalLayout>;
}

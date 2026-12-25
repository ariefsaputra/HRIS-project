import { Link, router, useForm } from '@inertiajs/react';
import { CalendarCheckIcon } from '@phosphor-icons/react/CalendarCheck';
import { CheckCircleIcon } from '@phosphor-icons/react/CheckCircle';
import { ClockIcon } from '@phosphor-icons/react/Clock';
import { WalletIcon } from '@phosphor-icons/react/Wallet';
import { useState, type FormEvent } from 'react';
import { Errors, inputClass, labelClass, monthName, Pager, primaryClass, quietClass, rupiah, TenantPicker, type Paginated, type TenantOption } from '../../PortalForm';
import PortalLayout, { panelClass, type PortalPageProps } from '../../PortalLayout';
import { PageHeading, PreviewStats, SearchField, StatusBadge } from '../../PortalPreview';
import PayslipFields, { emptyPayslip, payslipPayload } from './PayslipFields';

type PayslipRow = { id: string; employee_name: string; employee_number: string; period: string; net_amount: string; status: 'draft' | 'published'; show_url: string | null };

type Props = PortalPageProps & {
    tenants: TenantOption[];
    selectedTenantId: string | null;
    canDecide: boolean;
    status: string;
    search: string;
    month: string;
    payslips: Paginated<PayslipRow> | null;
    totals: { draft: number; published: number; published_net: string } | null;
    employees: { id: string; employee_name: string; employee_number: string; ended: boolean }[];
    storeUrl: string | null;
    settingsUrl: string | null;
};

function NewPayslip({ url, month, employees, onClose }: { url: string; month: string; employees: Props['employees']; onClose: () => void }) {
    const form = useForm({ employee_id: '', period: month, ...emptyPayslip });
    const ended = employees.find((employee) => employee.id === form.data.employee_id)?.ended ?? false;

    function submit(event: FormEvent<HTMLFormElement>) {
        event.preventDefault();
        form.transform((data) => ({ employee_id: data.employee_id, period: data.period, ...payslipPayload(data) }));
        form.post(url, { preserveScroll: true });
    }

    return <form onSubmit={submit} className={`${panelClass} mt-4`} aria-labelledby="new-payslip-title">
        <h2 id="new-payslip-title" className="font-heading text-base font-bold">Buat Draf Slip</h2>
        <p className="mt-1 text-xs text-[#8a9990]">Gaji pokok, lembur, BPJS, dan pajak dihitung dari data karyawan dan pengaturan penggajian. Karyawan baru melihat slip setelah diterbitkan.</p>
        <div className="mt-4 grid gap-4 sm:grid-cols-2">
            <label className={labelClass}>Karyawan *<select required value={form.data.employee_id} onChange={(event) => form.setData('employee_id', event.target.value)} className={inputClass}><option value="">Pilih karyawan</option>{employees.map((employee) => <option key={employee.id} value={employee.id}>{employee.employee_name} ({employee.employee_number})</option>)}</select></label>
            <label className={labelClass}>Periode *<input type="month" required value={form.data.period} onChange={(event) => form.setData('period', event.target.value)} className={inputClass} /></label>
        </div>
        <PayslipFields data={form.data} onChange={(changes) => form.setData((data) => ({ ...data, ...changes }))} endDateRequired={ended} />
        <Errors errors={form.errors} />
        <div className="mt-5 flex gap-3"><button type="submit" disabled={form.processing} className={primaryClass}>{form.processing ? 'Menghitung...' : 'Hitung dan simpan draf'}</button><button type="button" onClick={onClose} className={quietClass}>Batal</button></div>
    </form>;
}

export default function Payroll(props: Props) {
    const { payslips, totals, month } = props;
    const [creating, setCreating] = useState(false);
    const [search, setSearch] = useState(props.search);
    const url = props.navigation.payroll;

    function filter(changes: { month?: string; status?: string }) {
        router.get(url, { tenant: props.selectedTenantId, month: changes.month ?? month, status: (changes.status ?? props.status) || undefined, search: search.trim() || undefined }, { preserveState: true, preserveScroll: true });
    }

    return <PortalLayout {...props} active="payroll" title="Penggajian">
        <PageHeading eyebrow="Administrasi payroll" title="Penggajian" description="Hitung, periksa, dan terbitkan slip gaji karyawan." />
        <TenantPicker tenants={props.tenants} selected={props.selectedTenantId} url={url}>
            {payslips && <label className={labelClass}>Periode<input type="month" required value={month} onChange={(event) => event.target.value && filter({ month: event.target.value })} className={inputClass} /></label>}
            {props.settingsUrl && <Link href={props.settingsUrl} className={`${quietClass} mb-0.5`}>Pengaturan penggajian</Link>}
            {props.storeUrl && <button type="button" onClick={() => setCreating(true)} className={primaryClass}>Buat slip</button>}
        </TenantPicker>
        {!props.selectedTenantId && <p className="mt-4 text-xs text-[#8a9990]">Pilih perusahaan untuk melihat slip gaji.</p>}
        {props.selectedTenantId && !props.canDecide && <p className="mt-4 text-xs text-[#8a9990]">HR dapat melihat daftar slip. Hanya owner yang dapat membuat dan menerbitkannya.</p>}
        {totals && <PreviewStats items={[
            { label: 'Total Slip', value: totals.draft + totals.published, detail: monthName(month), icon: WalletIcon },
            { label: 'Diterbitkan', value: totals.published, detail: 'Dapat dilihat karyawan', icon: CheckCircleIcon },
            { label: 'Draf', value: totals.draft, detail: 'Belum diterbitkan', icon: ClockIcon },
        ]} />}
        {totals && <p className="mt-4 flex items-center gap-2 text-xs text-[#52665a]"><CalendarCheckIcon size={16} /> Total gaji bersih yang diterbitkan untuk {monthName(month)}: <strong>{rupiah(totals.published_net)}</strong></p>}
        {creating && props.storeUrl && <NewPayslip key={props.selectedTenantId} url={props.storeUrl} month={month} employees={props.employees} onClose={() => setCreating(false)} />}
        {payslips && <section className={`${panelClass} mt-4 !p-0`} aria-labelledby="payslips-title">
            <div className="flex flex-wrap items-end justify-between gap-4 border-b border-[#edf1ed] p-5"><div><h2 id="payslips-title" className="font-heading text-base font-bold">Daftar Slip Gaji</h2><p className="mt-1 text-xs text-[#9aa79e]">{payslips.total} slip</p></div>
                <form onSubmit={(event) => { event.preventDefault(); filter({}); }} className="flex w-full flex-wrap items-end gap-2 sm:w-auto"><select aria-label="Status slip" value={props.status} onChange={(event) => router.get(url, { tenant: props.selectedTenantId, month, status: event.target.value || undefined, search: search.trim() || undefined }, { preserveState: true, preserveScroll: true })} className="h-10 rounded-xl border border-[#e4eae4] bg-white px-3 text-xs text-[#52665a]"><option value="">Semua status</option><option value="draft">Draf</option><option value="published">Diterbitkan</option></select><SearchField value={search} onChange={setSearch} label="Cari nama atau nomor karyawan" /><button type="submit" className={`${quietClass} h-10`}>Cari</button></form></div>
            <div className="overflow-x-auto"><table className="w-full min-w-[620px] text-left text-xs"><thead className="bg-[#f8faf8] text-[10px] font-semibold tracking-wider text-[#91a095] uppercase"><tr>{['Karyawan', 'Periode', 'Gaji bersih', 'Status', ...(props.canDecide ? ['Tindakan'] : [])].map((heading) => <th key={heading} scope="col" className="px-5 py-3">{heading}</th>)}</tr></thead><tbody className="divide-y divide-[#f0f3ef]">{payslips.data.map((row) => <tr key={row.id} className="text-[#74847a] hover:bg-[#fafcf9]">
                <td className="px-5 py-4"><p className="font-semibold text-[#34473b]">{row.employee_name}</p><p className="mt-1 text-[11px] text-[#9aa79e]">{row.employee_number}</p></td>
                <td className="px-5 py-4">{monthName(row.period)}</td>
                <td className="px-5 py-4 font-semibold text-[#34473b]">{rupiah(row.net_amount)}</td>
                <td className="px-5 py-4"><StatusBadge tone={row.status === 'published' ? 'green' : 'neutral'}>{row.status === 'published' ? 'Diterbitkan' : 'Draf'}</StatusBadge></td>
                {row.show_url && <td className="px-5 py-4"><Link href={row.show_url} className="font-semibold text-[#28744d]">{row.status === 'draft' ? 'Periksa' : 'Lihat'}</Link></td>}
            </tr>)}</tbody></table></div>
            {payslips.data.length === 0 && <p className="px-5 py-10 text-center text-sm text-[#8a9990]">{props.search || props.status ? 'Tidak ada slip yang cocok.' : `Belum ada slip untuk ${monthName(month)}.`}</p>}
            <Pager page={payslips} />
        </section>}
    </PortalLayout>;
}

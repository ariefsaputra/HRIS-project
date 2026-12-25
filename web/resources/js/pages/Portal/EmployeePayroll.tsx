import { useForm } from '@inertiajs/react';
import { WalletIcon } from '@phosphor-icons/react/Wallet';
import type { FormEvent } from 'react';
import { formatDate } from '../../PortalApprovals';
import { Errors, inputClass, labelClass, primaryClass, rupiah } from '../../PortalForm';
import { panelClass } from '../../PortalLayout';
import { SectionHeading } from '../../PortalPreview';

type PayrollProfile = { ptkp_status: string; bpjs_employment: boolean; bpjs_pension: boolean; bpjs_health: boolean };

export type EmployeePayrollProps = {
    payroll: {
        salaries: { id: string; effective_date: string; monthly_amount: string }[];
        salary_url: string;
        profile: PayrollProfile | null;
        profile_url: string;
        ptkp_statuses: string[];
    };
};

export default function EmployeePayroll({ payroll }: EmployeePayrollProps) {
    const salary = useForm({ effective_date: '', monthly_amount: '' });
    const profile = useForm<PayrollProfile>(payroll.profile ?? { ptkp_status: 'TK/0', bpjs_employment: true, bpjs_pension: true, bpjs_health: true });

    function saveSalary(event: FormEvent<HTMLFormElement>) {
        event.preventDefault();
        salary.post(payroll.salary_url, { preserveScroll: true, onSuccess: () => salary.reset() });
    }

    function saveProfile(event: FormEvent<HTMLFormElement>) {
        event.preventDefault();
        profile.put(payroll.profile_url, { preserveScroll: true, onSuccess: () => profile.setDefaults() });
    }

    return <section className={`${panelClass} mt-5`} aria-labelledby="payroll-title">
        <SectionHeading id="payroll-title" icon={WalletIcon} title="Gaji, Pajak, dan BPJS" description="Hanya owner yang dapat melihat bagian ini." />
        <div className="mt-5 grid gap-6 lg:grid-cols-2">
            <div><h3 className={labelClass}>Gaji pokok per bulan</h3>
                <ul className="mt-2 divide-y divide-[#f0f3ef] text-xs">{payroll.salaries.map((item) => <li key={item.id} className="flex justify-between gap-3 py-2.5"><span className="text-[#74847a]">Mulai {formatDate(item.effective_date)}</span><strong className="text-[#34473b]">{rupiah(item.monthly_amount)}</strong></li>)}{payroll.salaries.length === 0 && <li className="py-2.5 text-[#8a9990]">Belum ada gaji pokok. Slip belum bisa dihitung.</li>}</ul>
                <form onSubmit={saveSalary} className="mt-3 flex flex-wrap items-end gap-3">
                    <label className={`${labelClass} min-w-[130px] flex-1`}>Berlaku mulai<input type="date" required value={salary.data.effective_date} onChange={(event) => salary.setData('effective_date', event.target.value)} className={inputClass} /></label>
                    <label className={`${labelClass} min-w-[130px] flex-1`}>Nominal (Rp)<input required inputMode="decimal" pattern="[1-9][0-9]{0,15}(\.[0-9]{1,2})?" title="Angka tanpa pemisah ribuan, misalnya 5000000" value={salary.data.monthly_amount} onChange={(event) => salary.setData('monthly_amount', event.target.value)} className={inputClass} /></label>
                    <button type="submit" disabled={salary.processing} className={primaryClass}>Catat gaji</button>
                </form>
                <Errors errors={salary.errors} />
            </div>
            <form onSubmit={saveProfile}><h3 className={labelClass}>Status pajak dan kepesertaan</h3>
                {!payroll.profile && <p className="mt-2 text-xs text-[#a2782b]">Belum disimpan. Diperlukan jika BPJS atau PPh 21 aktif.</p>}
                <label className={`${labelClass} mt-3 block max-w-[200px]`}>Status PTKP<select value={profile.data.ptkp_status} onChange={(event) => profile.setData('ptkp_status', event.target.value)} className={inputClass}>{payroll.ptkp_statuses.map((status) => <option key={status} value={status}>{status}</option>)}</select></label>
                <div className="mt-3 flex flex-wrap gap-4 text-xs text-[#52665a]">{([['bpjs_employment', 'BPJS Ketenagakerjaan'], ['bpjs_pension', 'Jaminan Pensiun'], ['bpjs_health', 'BPJS Kesehatan']] as const).map(([key, label]) => <label key={key} className="flex items-center gap-2"><input type="checkbox" checked={profile.data[key]} onChange={(event) => profile.setData(key, event.target.checked)} />{label}</label>)}</div>
                <Errors errors={profile.errors} />
                <button type="submit" disabled={profile.processing || (payroll.profile !== null && !profile.isDirty)} className={`${primaryClass} mt-4`}>Simpan status</button>
            </form>
        </div>
    </section>;
}

import { useForm } from '@inertiajs/react';
import { AirplaneTiltIcon } from '@phosphor-icons/react/AirplaneTilt';
import { useState, type FormEvent } from 'react';
import { panelClass } from '../../PortalLayout';
import { SectionHeading } from '../../PortalPreview';

export type EmployeeLeaveProps = {
    leave: {
        balances: { id: string; type: string | null; year: number; allocated_days: number; carried_over_days: number; reserved_days: number; used_days: number; available_days: number }[];
        types: { id: string; name: string }[];
        allocateUrl: string | null;
    };
};

const inputClass = 'mt-1.5 h-10 w-full rounded-xl border border-[#dfe8df] bg-white px-3 text-xs text-[#34473b] outline-none focus:border-[#6b9b7c] focus:ring-4 focus:ring-[#edf5ec]';

export default function EmployeeLeave({ leave }: EmployeeLeaveProps) {
    const form = useForm({ type: leave.types[0]?.id ?? '', year: String(new Date().getFullYear()), allocated_days: '' });
    const [message, setMessage] = useState('');
    const errors = Object.values(form.errors).join(' ');

    function submit(event: FormEvent<HTMLFormElement>) {
        event.preventDefault();
        if (!leave.allocateUrl) return;
        setMessage('');
        form.transform((data) => ({ allocated_days: data.allocated_days }));
        form.put(leave.allocateUrl.replace(/[^/]+\/0$/, `${form.data.type}/${form.data.year}`), {
            preserveScroll: true,
            onSuccess: () => { form.reset('allocated_days'); setMessage('Jatah cuti tersimpan.'); },
        });
    }

    return <section className={`${panelClass} mt-5`} aria-labelledby="leave-title">
        <SectionHeading id="leave-title" icon={AirplaneTiltIcon} title="Saldo Cuti" description="Jatah, pemakaian, dan sisa cuti per tahun." />
        {message && <p role="status" className="mt-4 rounded-xl bg-[#eaf6ed] px-4 py-3 text-xs text-[#3d8056]">{message}</p>}
        {errors && <p role="alert" className="mt-4 rounded-xl bg-[#fceceb] px-4 py-3 text-xs text-[#a64942]">{errors}</p>}
        {leave.balances.length === 0 ? <p className="mt-3 text-xs text-[#8a9990]">Belum ada saldo cuti.</p> : <div className="mt-4 overflow-x-auto"><table className="w-full min-w-[520px] text-left text-xs"><thead className="text-[10px] font-semibold tracking-wider text-[#91a095] uppercase"><tr>{['Tahun', 'Jenis', 'Jatah', 'Terpakai', 'Diajukan', 'Sisa'].map((heading) => <th key={heading} scope="col" className="py-2 pr-4">{heading}</th>)}</tr></thead><tbody className="divide-y divide-[#f0f3ef] text-[#74847a]">{leave.balances.map((balance) => <tr key={balance.id}>
            <td className="py-3 pr-4">{balance.year}</td><td className="py-3 pr-4">{balance.type}</td>
            <td className="py-3 pr-4">{balance.allocated_days}{balance.carried_over_days > 0 && ` (${balance.carried_over_days} dari tahun lalu)`}</td>
            <td className="py-3 pr-4">{balance.used_days}</td><td className="py-3 pr-4">{balance.reserved_days}</td><td className="py-3 pr-4 font-semibold text-[#34473b]">{balance.available_days}</td>
        </tr>)}</tbody></table></div>}
        {leave.allocateUrl && leave.types.length > 0 && <form onSubmit={submit} className="mt-4 flex flex-wrap items-end gap-3 border-t border-[#edf1ed] pt-4">
            <label className="min-w-[180px] flex-1 text-xs font-semibold text-[#52665a]">Jenis cuti<select value={form.data.type} onChange={(event) => form.setData('type', event.target.value)} className={inputClass}>{leave.types.map((type) => <option key={type.id} value={type.id}>{type.name}</option>)}</select></label>
            <label className="w-28 text-xs font-semibold text-[#52665a]">Tahun<input type="number" required min={2000} max={2100} value={form.data.year} onChange={(event) => form.setData('year', event.target.value)} className={inputClass} /></label>
            <label className="w-36 text-xs font-semibold text-[#52665a]">Total jatah (hari)<input type="number" required min={0} max={366} value={form.data.allocated_days} onChange={(event) => form.setData('allocated_days', event.target.value)} className={inputClass} /></label>
            <button type="submit" disabled={form.processing} className="h-10 rounded-xl bg-[#174e40] px-5 text-xs font-semibold text-white hover:bg-[#103d32] disabled:opacity-60">Simpan jatah</button>
        </form>}
    </section>;
}

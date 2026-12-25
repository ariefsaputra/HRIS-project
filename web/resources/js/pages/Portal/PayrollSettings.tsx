import { Link, useForm } from '@inertiajs/react';
import { useState, type FormEvent } from 'react';
import { formatDate } from '../../PortalApprovals';
import { Errors, inputClass, labelClass, monthName, primaryClass, quietClass, rupiah } from '../../PortalForm';
import PortalLayout, { panelClass, type PortalPageProps } from '../../PortalLayout';
import { PageHeading } from '../../PortalPreview';

type Setting = {
    id: string;
    effective_month: string;
    overtime_enabled: boolean;
    bpjs_enabled: boolean;
    income_tax_enabled: boolean;
    jkk_rate: string;
    pension_wage_cap: string;
    health_wage_cap: string;
    health_wage_floor: string | null;
};

type Schedule = { id: string; name: string; versions: { id: string; effective_date: string; days: number[] }[]; store_url: string };

type Props = PortalPageProps & {
    companyName: string;
    tenantId: string;
    jkkRates: string[];
    settings: Setting[];
    settingsUrl: string;
    schedules: Schedule[];
};

const dayNames = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];
const amountProps = { inputMode: 'decimal', pattern: '[1-9][0-9]{0,15}(\\.[0-9]{1,2})?', title: 'Angka tanpa pemisah ribuan, misalnya 12000000' } as const;
const plain = (amount: string) => amount.replace(/\.00$/, '');

function Workdays({ schedule }: { schedule: Schedule }) {
    const [editing, setEditing] = useState(false);
    const form = useForm({ effective_date: '', days: schedule.versions[0]?.days ?? [1, 2, 3, 4, 5] });

    function submit(event: FormEvent<HTMLFormElement>) {
        event.preventDefault();
        form.transform((data) => ({ effective_date: data.effective_date, days: dayNames.map((_, index) => ({ day_of_week: index + 1, is_working_day: data.days.includes(index + 1) })) }));
        form.post(schedule.store_url, { preserveScroll: true, onSuccess: () => { form.reset('effective_date'); setEditing(false); } });
    }

    return <li className="py-3 text-xs">
        <div className="flex flex-wrap items-center justify-between gap-3"><div><p className="font-semibold text-[#385a49]">{schedule.name}</p>{schedule.versions.map((version) => <p key={version.id} className="mt-1 text-[#8a9990]">Mulai {formatDate(version.effective_date)}: {version.days.map((day) => dayNames[day - 1]).join(', ') || 'tidak ada hari kerja'}</p>)}{schedule.versions.length === 0 && <p className="mt-1 text-[#a2782b]">Belum diatur. Slip karyawan dengan jadwal ini belum bisa dihitung.</p>}</div>{!editing && <button type="button" onClick={() => setEditing(true)} className={quietClass}>Atur hari kerja</button>}</div>
        {editing && <form onSubmit={submit} className="mt-3 rounded-xl bg-[#f8faf8] p-4">
            <label className={`${labelClass} block max-w-xs`}>Berlaku mulai<input type="date" required value={form.data.effective_date} onChange={(event) => form.setData('effective_date', event.target.value)} className={inputClass} /></label>
            <div className="mt-3 flex flex-wrap gap-4">{dayNames.map((name, index) => <label key={name} className="flex items-center gap-2 text-[#52665a]"><input type="checkbox" checked={form.data.days.includes(index + 1)} onChange={(event) => form.setData('days', event.target.checked ? [...form.data.days, index + 1].sort() : form.data.days.filter((day) => day !== index + 1))} />{name}</label>)}</div>
            <Errors errors={form.errors} />
            <div className="mt-4 flex gap-3"><button type="submit" disabled={form.processing} className={primaryClass}>Simpan</button><button type="button" onClick={() => setEditing(false)} className={quietClass}>Batal</button></div>
        </form>}
    </li>;
}

export default function PayrollSettings(props: Props) {
    const latest = props.settings[0];
    const form = useForm({
        effective_month: '',
        overtime_enabled: latest?.overtime_enabled ?? true,
        bpjs_enabled: latest?.bpjs_enabled ?? true,
        income_tax_enabled: latest?.income_tax_enabled ?? true,
        jkk_rate: latest?.jkk_rate ?? props.jkkRates[0],
        pension_wage_cap: latest ? plain(latest.pension_wage_cap) : '',
        health_wage_cap: latest ? plain(latest.health_wage_cap) : '',
        health_wage_floor: latest?.health_wage_floor ? plain(latest.health_wage_floor) : '',
    });

    function submit(event: FormEvent<HTMLFormElement>) {
        event.preventDefault();
        form.transform((data) => ({ ...data, health_wage_floor: data.health_wage_floor || null }));
        form.post(props.settingsUrl, { preserveScroll: true, onSuccess: () => form.reset('effective_month') });
    }

    return <PortalLayout {...props} active="payroll" title="Pengaturan Penggajian">
        <PageHeading eyebrow={props.companyName} title="Pengaturan Penggajian" description="Atur hari kerja penggajian, upah lembur, BPJS, dan PPh 21." />
        <Link href={`${props.navigation.payroll}?tenant=${props.tenantId}`} className="mt-3 inline-block text-xs font-semibold text-[#28744d]">← Kembali ke penggajian</Link>

        <section className={`${panelClass} mt-6`} aria-labelledby="workdays-title">
            <h2 id="workdays-title" className="font-heading text-base font-bold">Hari Kerja Penggajian</h2>
            <p className="mt-1 text-xs text-[#8a9990]">Dasar perhitungan gaji untuk karyawan yang masuk atau berhenti di tengah bulan.</p>
            <ul className="mt-3 divide-y divide-[#f0f3ef]">{props.schedules.map((schedule) => <Workdays key={schedule.id} schedule={schedule} />)}{props.schedules.length === 0 && <li className="py-3 text-xs text-[#8a9990]">Belum ada jadwal kerja.</li>}</ul>
        </section>

        <section className={`${panelClass} mt-4`} aria-labelledby="statutory-title">
            <h2 id="statutory-title" className="font-heading text-base font-bold">Lembur, BPJS, dan PPh 21</h2>
            <p className="mt-1 text-xs leading-5 text-[#8a9990]">Pengaturan berlaku mulai bulan yang dipilih. Slip yang sudah terbit tidak berubah. Batas upah JP biasanya berubah setiap Maret, jadi periksa angka resmi BPJS sebelum menyimpan.</p>
            <ul className="mt-3 divide-y divide-[#f0f3ef]">{props.settings.map((setting) => <li key={setting.id} className="py-3 text-xs text-[#74847a]"><p className="font-semibold text-[#385a49]">Mulai {monthName(setting.effective_month)}</p><p className="mt-1 leading-5">{[setting.overtime_enabled && 'Upah lembur', setting.bpjs_enabled && `BPJS (JKK ${setting.jkk_rate.replace('.', ',')}%, batas upah JP ${rupiah(setting.pension_wage_cap)}, Kesehatan ${rupiah(setting.health_wage_cap)})`, setting.income_tax_enabled && 'PPh 21'].filter(Boolean).join(' · ') || 'Semua nonaktif'}</p></li>)}{props.settings.length === 0 && <li className="py-3 text-xs text-[#8a9990]">Belum diatur. Slip hanya memuat gaji pokok, tunjangan, dan potongan yang Anda isi.</li>}</ul>
            <form onSubmit={submit} className="mt-3 border-t border-[#edf1ed] pt-4">
                <div className="flex flex-wrap gap-5 text-xs text-[#52665a]">{([['overtime_enabled', 'Hitung upah lembur'], ['bpjs_enabled', 'Potong BPJS'], ['income_tax_enabled', 'Potong PPh 21']] as const).map(([key, label]) => <label key={key} className="flex items-center gap-2"><input type="checkbox" checked={form.data[key]} onChange={(event) => form.setData(key, event.target.checked)} />{label}</label>)}</div>
                <div className="mt-4 grid gap-4 sm:grid-cols-2 lg:grid-cols-3">
                    <label className={labelClass}>Berlaku mulai bulan<input type="month" required min="2024-01" value={form.data.effective_month} onChange={(event) => form.setData('effective_month', event.target.value)} className={inputClass} /></label>
                    <label className={labelClass}>Tarif JKK<select value={form.data.jkk_rate} onChange={(event) => form.setData('jkk_rate', event.target.value)} className={inputClass}>{props.jkkRates.map((rate) => <option key={rate} value={rate}>{rate.replace('.', ',')}%</option>)}</select></label>
                    <label className={labelClass}>Batas upah JP (Rp)<input required {...amountProps} value={form.data.pension_wage_cap} onChange={(event) => form.setData('pension_wage_cap', event.target.value)} className={inputClass} /></label>
                    <label className={labelClass}>Batas upah BPJS Kesehatan (Rp)<input required {...amountProps} value={form.data.health_wage_cap} onChange={(event) => form.setData('health_wage_cap', event.target.value)} className={inputClass} /></label>
                    <label className={labelClass}>Upah minimum untuk BPJS Kesehatan (Rp)<input {...amountProps} value={form.data.health_wage_floor} onChange={(event) => form.setData('health_wage_floor', event.target.value)} className={inputClass} /></label>
                </div>
                <Errors errors={form.errors} />
                <button type="submit" disabled={form.processing} className={`${primaryClass} mt-4`}>Simpan pengaturan</button>
            </form>
        </section>
    </PortalLayout>;
}

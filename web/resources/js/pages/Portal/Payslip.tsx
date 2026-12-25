import { Link, router, useForm } from '@inertiajs/react';
import { useState, type FormEvent } from 'react';
import { formatDate } from '../../PortalApprovals';
import { Errors, monthName, primaryClass, quietClass, rupiah } from '../../PortalForm';
import PortalLayout, { panelClass, type PortalPageProps } from '../../PortalLayout';
import { PageHeading, StatusBadge } from '../../PortalPreview';
import PayslipFields, { payslipPayload } from './PayslipFields';

type Line = { name: string; amount: string };

type Props = PortalPageProps & {
    companyName: string;
    backUrl: string;
    payslip: {
        id: string;
        period: string;
        status: 'draft' | 'published';
        version: number;
        employee: { name: string; employee_number: string };
        employment_end_date: string | null;
        total_workdays: number;
        paid_workdays: number;
        base_amount: string;
        allowances: (Line & { is_fixed?: boolean })[];
        overtime_amount: string;
        gross_amount: string;
        deductions: Line[];
        statutory_deductions: Line[];
        employer_contributions: Line[];
        tax: { opening: { gross: string; pension: string; tax: string } | null } | null;
        deduction_amount: string;
        net_amount: string;
    };
    updateUrl: string | null;
    publishUrl: string | null;
    pdfUrl: string | null;
};

function Lines({ title, lines, total }: { title: string; lines: Line[]; total?: Line }) {
    return <section className={panelClass}><h2 className="font-heading text-base font-bold">{title}</h2><dl className="mt-3 divide-y divide-[#f0f3ef] text-xs">
        {lines.map((line, index) => <div key={index} className="flex justify-between gap-4 py-2.5"><dt className="text-[#74847a]">{line.name}</dt><dd className="font-semibold whitespace-nowrap text-[#34473b]">{rupiah(line.amount)}</dd></div>)}
        {lines.length === 0 && <div className="py-2.5 text-[#8a9990]">Tidak ada.</div>}
        {total && <div className="flex justify-between gap-4 py-2.5 font-bold text-[#174e40]"><dt>{total.name}</dt><dd className="whitespace-nowrap">{rupiah(total.amount)}</dd></div>}
    </dl></section>;
}

function EditDraft({ payslip, url, onClose }: { payslip: Props['payslip']; url: string; onClose: () => void }) {
    const opening = payslip.tax?.opening ?? null;
    const form = useForm({
        employment_end_date: payslip.employment_end_date ?? '',
        allowances: payslip.allowances.map((line) => ({ name: line.name, amount: line.amount, is_fixed: line.is_fixed ?? false })),
        deductions: payslip.deductions,
        has_opening: opening !== null,
        opening: opening ?? { gross: '0', pension: '0', tax: '0' },
    });

    function submit(event: FormEvent<HTMLFormElement>) {
        event.preventDefault();
        form.transform((data) => ({ expected_version: payslip.version, ...payslipPayload(data) }));
        form.put(url, { preserveScroll: true, onSuccess: onClose });
    }

    return <form onSubmit={submit} className={`${panelClass} mt-4`} aria-labelledby="edit-title">
        <h2 id="edit-title" className="font-heading text-base font-bold">Ubah Draf</h2>
        <PayslipFields data={form.data} onChange={(changes) => form.setData((data) => ({ ...data, ...changes }))} endDateRequired={false} />
        <Errors errors={form.errors} />
        <div className="mt-5 flex gap-3"><button type="submit" disabled={form.processing} className={primaryClass}>Hitung ulang dan simpan</button><button type="button" onClick={onClose} className={quietClass}>Batal</button></div>
    </form>;
}

export default function Payslip(props: Props) {
    const { payslip } = props;
    const [editing, setEditing] = useState(false);
    const [errors, setErrors] = useState<Record<string, string>>({});
    const [busy, setBusy] = useState(false);

    function publish() {
        if (!props.publishUrl || !window.confirm(`Terbitkan slip ${payslip.employee.name} untuk ${monthName(payslip.period)}? Slip yang sudah terbit tidak bisa diubah dan karyawan akan diberi tahu.`)) return;
        router.post(props.publishUrl, { expected_version: payslip.version }, {
            preserveScroll: true, onStart: () => { setBusy(true); setErrors({}); }, onFinish: () => setBusy(false), onError: setErrors,
        });
    }

    return <PortalLayout {...props} active="payroll" title="Slip Gaji">
        <PageHeading eyebrow={props.companyName} title={payslip.employee.name} description={`${payslip.employee.employee_number} · ${monthName(payslip.period)}`} />
        <Link href={props.backUrl} className="mt-3 inline-block text-xs font-semibold text-[#28744d]">← Kembali ke penggajian</Link>
        <section className={`${panelClass} mt-6 flex flex-wrap items-center justify-between gap-4`}>
            <div><p className="text-xs text-[#8a9990]">Gaji bersih</p><p className="mt-1 font-heading text-2xl font-bold text-[#174e40]">{rupiah(payslip.net_amount)}</p><p className="mt-1 text-xs text-[#8a9990]">{payslip.paid_workdays} dari {payslip.total_workdays} hari kerja dibayar{payslip.employment_end_date && ` · berakhir kerja ${formatDate(payslip.employment_end_date)}`}</p></div>
            <div className="flex flex-wrap items-center gap-3"><StatusBadge tone={payslip.status === 'published' ? 'green' : 'neutral'}>{payslip.status === 'published' ? 'Diterbitkan' : 'Draf'}</StatusBadge>
                {props.updateUrl && <button type="button" disabled={busy || editing} onClick={() => { setErrors({}); setEditing(true); }} className={quietClass}>Ubah draf</button>}
                {props.publishUrl && <button type="button" disabled={busy || editing} onClick={publish} className={primaryClass}>{busy ? 'Menerbitkan...' : 'Terbitkan'}</button>}
                {props.pdfUrl && <a href={props.pdfUrl} className={primaryClass}>Unduh PDF</a>}</div>
        </section>
        <Errors errors={errors} />
        {editing && props.updateUrl && <EditDraft payslip={payslip} url={props.updateUrl} onClose={() => setEditing(false)} />}
        <div className="mt-4 grid gap-4 xl:grid-cols-2">
            <Lines title="Pendapatan" lines={[{ name: 'Gaji pokok', amount: payslip.base_amount }, ...payslip.allowances, ...(Number(payslip.overtime_amount) > 0 ? [{ name: 'Upah lembur', amount: payslip.overtime_amount }] : [])]} total={{ name: 'Gaji kotor', amount: payslip.gross_amount }} />
            <Lines title="Potongan" lines={[...payslip.statutory_deductions, ...payslip.deductions]} total={{ name: 'Total potongan', amount: payslip.deduction_amount }} />
            {payslip.employer_contributions.length > 0 && <Lines title="Dibayar Perusahaan" lines={payslip.employer_contributions} />}
        </div>
    </PortalLayout>;
}

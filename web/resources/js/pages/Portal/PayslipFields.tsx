import { inputClass, labelClass, quietClass } from '../../PortalForm';

type Allowance = { name: string; amount: string; is_fixed: boolean };
type Deduction = { name: string; amount: string };

export type PayslipForm = {
    employment_end_date: string;
    allowances: Allowance[];
    deductions: Deduction[];
    has_opening: boolean;
    opening: { gross: string; pension: string; tax: string };
};

export const emptyPayslip: PayslipForm = {
    employment_end_date: '', allowances: [], deductions: [], has_opening: false, opening: { gross: '0', pension: '0', tax: '0' },
};

export function payslipPayload(data: PayslipForm) {
    return {
        employment_end_date: data.employment_end_date || null,
        allowances: data.allowances,
        deductions: data.deductions,
        tax_opening: data.has_opening ? data.opening : null,
    };
}

const amountProps = { inputMode: 'decimal', pattern: '(0|[1-9][0-9]{0,15})(\\.[0-9]{1,2})?', title: 'Angka tanpa pemisah ribuan, misalnya 500000' } as const;

export default function PayslipFields({ data, onChange, endDateRequired }: { data: PayslipForm; onChange: (changes: Partial<PayslipForm>) => void; endDateRequired: boolean }) {
    const replace = <Line,>(lines: Line[], index: number, changes: Partial<Line>) => lines.map((line, position) => position === index ? { ...line, ...changes } : line);
    const remove = <Line,>(lines: Line[], index: number) => lines.filter((_, position) => position !== index);

    return <>
        <fieldset className="mt-5 border-t border-[#edf1ed] pt-4"><legend className="sr-only">Tunjangan</legend>
            <div className="flex items-center justify-between gap-3"><p className={labelClass}>Tunjangan dan tambahan</p><button type="button" onClick={() => onChange({ allowances: [...data.allowances, { name: '', amount: '', is_fixed: false }] })} className={quietClass}>Tambah</button></div>
            {data.allowances.map((line, index) => <div key={index} className="mt-3 flex flex-wrap items-end gap-3">
                <label className={`${labelClass} min-w-[160px] flex-1`}>Nama<input required maxLength={200} value={line.name} onChange={(event) => onChange({ allowances: replace(data.allowances, index, { name: event.target.value }) })} className={inputClass} /></label>
                <label className={`${labelClass} w-40`}>Nominal (Rp)<input required {...amountProps} value={line.amount} onChange={(event) => onChange({ allowances: replace(data.allowances, index, { amount: event.target.value }) })} className={inputClass} /></label>
                <label className="flex h-10 items-center gap-2 text-xs text-[#52665a]"><input type="checkbox" checked={line.is_fixed} onChange={(event) => onChange({ allowances: replace(data.allowances, index, { is_fixed: event.target.checked }) })} />Tunjangan tetap</label>
                <button type="button" aria-label={`Hapus tunjangan ${line.name || index + 1}`} onClick={() => onChange({ allowances: remove(data.allowances, index) })} className="h-10 text-xs font-semibold text-[#ae514b]">Hapus</button>
            </div>)}
            <p className="mt-2 text-[11px] leading-5 text-[#8a9990]">Tunjangan tetap ikut menjadi dasar BPJS dan upah lembur.</p>
        </fieldset>
        <fieldset className="mt-4 border-t border-[#edf1ed] pt-4"><legend className="sr-only">Potongan</legend>
            <div className="flex items-center justify-between gap-3"><p className={labelClass}>Potongan lain</p><button type="button" onClick={() => onChange({ deductions: [...data.deductions, { name: '', amount: '' }] })} className={quietClass}>Tambah</button></div>
            {data.deductions.map((line, index) => <div key={index} className="mt-3 flex flex-wrap items-end gap-3">
                <label className={`${labelClass} min-w-[160px] flex-1`}>Nama<input required maxLength={200} value={line.name} onChange={(event) => onChange({ deductions: replace(data.deductions, index, { name: event.target.value }) })} className={inputClass} /></label>
                <label className={`${labelClass} w-40`}>Nominal (Rp)<input required {...amountProps} value={line.amount} onChange={(event) => onChange({ deductions: replace(data.deductions, index, { amount: event.target.value }) })} className={inputClass} /></label>
                <button type="button" aria-label={`Hapus potongan ${line.name || index + 1}`} onClick={() => onChange({ deductions: remove(data.deductions, index) })} className="h-10 text-xs font-semibold text-[#ae514b]">Hapus</button>
            </div>)}
        </fieldset>
        <div className="mt-4 border-t border-[#edf1ed] pt-4">
            <label className={`${labelClass} block max-w-xs`}>Tanggal berakhir kerja {endDateRequired ? '*' : '(jika berhenti)'}<input type="date" required={endDateRequired} value={data.employment_end_date} onChange={(event) => onChange({ employment_end_date: event.target.value })} className={inputClass} /></label>
            <label className="mt-4 flex items-start gap-2 text-xs leading-5 text-[#52665a]"><input type="checkbox" className="mt-1" checked={data.has_opening} onChange={(event) => onChange({ has_opening: event.target.checked })} />Isi penghasilan tahun ini dari bulan yang slipnya tidak ada di aplikasi (untuk pajak Desember atau bulan terakhir kerja)</label>
            {data.has_opening && <div className="mt-3 grid gap-4 sm:grid-cols-3">{([['gross', 'Penghasilan kotor'], ['pension', 'Iuran JHT dan JP'], ['tax', 'PPh 21 yang sudah dipotong']] as const).map(([key, label]) => <label key={key} className={labelClass}>{label} (Rp)<input required {...amountProps} value={data.opening[key]} onChange={(event) => onChange({ opening: { ...data.opening, [key]: event.target.value } })} className={inputClass} /></label>)}</div>}
        </div>
    </>;
}

import { useForm } from '@inertiajs/react';
import type { FormEvent } from 'react';

const days = ['Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Minggu'];
const inputClass = 'mt-1.5 w-full rounded-xl border border-[#dfe8df] bg-white px-3 py-2.5 text-sm text-[#34473b] outline-none focus:border-[#6b9b7c] focus:ring-4 focus:ring-[#edf5ec]';

type Field = 'name' | 'start_time' | 'end_time' | 'late_grace_minutes' | 'early_departure_grace_minutes' | 'break_start_time' | 'break_end_time';

export default function WorkScheduleForm({ url, onClose, onSaved }: { url: string; onClose: () => void; onSaved: () => void }) {
    const form = useForm({
        name: '', working_days: [1, 2, 3, 4, 5], start_time: '', end_time: '',
        late_grace_minutes: '0', early_departure_grace_minutes: '0', break_start_time: '', break_end_time: '',
    });
    const overnight = form.data.start_time !== '' && form.data.end_time !== '' && form.data.end_time < form.data.start_time;
    const dayError = Object.entries(form.errors).find(([key]) => key.startsWith('working_days'))?.[1];

    function submit(event: FormEvent<HTMLFormElement>) {
        event.preventDefault();
        form.post(url, { preserveScroll: true, onSuccess: onSaved });
    }

    function field(name: Field, label: string, type: string, required = true) {
        return <label className="block text-xs font-semibold text-[#52665a]">{label}{required ? ' *' : ''}
            <input type={type} required={required} min={type === 'number' ? 0 : undefined} max={type === 'number' ? 240 : undefined} maxLength={type === 'text' ? 255 : undefined}
                value={form.data[name]} onChange={(event) => form.setData(name, event.target.value)} aria-invalid={Boolean(form.errors[name])} className={inputClass} />
            {form.errors[name] && <span role="alert" className="mt-1 block text-red-700">{form.errors[name]}</span>}
        </label>;
    }

    return <form onSubmit={submit} aria-label="Tambah jadwal kerja" className="mt-3 rounded-xl border border-[#dfe8df] p-4">
        <h3 className="text-sm font-bold text-[#385a49]">Tambah jadwal kerja</h3>
        <div className="mt-3 grid gap-4 md:grid-cols-3">
            {field('name', 'Nama jadwal', 'text')}
            {field('start_time', 'Jam masuk', 'time')}
            {field('end_time', 'Jam pulang', 'time')}
            {field('late_grace_minutes', 'Toleransi terlambat (menit)', 'number')}
            {field('early_departure_grace_minutes', 'Toleransi pulang awal (menit)', 'number')}
            <div className="hidden md:block" />
            {field('break_start_time', 'Mulai istirahat (opsional)', 'time', false)}
            {field('break_end_time', 'Selesai istirahat (opsional)', 'time', false)}
        </div>
        <fieldset className="mt-4"><legend className="text-xs font-semibold text-[#52665a]">Hari kerja *</legend>
            <div className="mt-2 flex flex-wrap gap-x-4 gap-y-2">{days.map((day, index) => <label key={day} className="flex items-center gap-2 text-xs">
                <input type="checkbox" checked={form.data.working_days.includes(index + 1)} onChange={(event) => form.setData('working_days', event.target.checked
                    ? [...form.data.working_days, index + 1].sort()
                    : form.data.working_days.filter((item) => item !== index + 1))} />{day}
            </label>)}</div>
            {dayError && <span role="alert" className="mt-1 block text-red-700">{dayError}</span>}
        </fieldset>
        <p className="mt-3 text-[#8a9990]">{overnight && 'Jam pulang jatuh pada hari berikutnya. '}Waktu istirahat tidak dihitung sebagai jam kerja. Setelah dipakai sebagai default, jadwal tidak dapat diubah, jadi periksa jamnya.</p>
        <div className="mt-4 flex gap-2">
            <button type="submit" disabled={form.processing} className="rounded-xl bg-[#174e40] px-5 py-2.5 text-xs font-semibold text-white hover:bg-[#103d32] disabled:opacity-60">{form.processing ? 'Menyimpan...' : 'Simpan jadwal'}</button>
            <button type="button" disabled={form.processing} onClick={onClose} className="rounded-xl border border-[#dfe8df] bg-white px-4 py-2.5 text-xs font-semibold text-[#52665a]">Batal</button>
        </div>
    </form>;
}

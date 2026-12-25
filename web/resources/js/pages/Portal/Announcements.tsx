import { Link, router, useForm } from '@inertiajs/react';
import { useState, type FormEvent } from 'react';
import { announcementTypes, audienceLabel, schedule, type AnnouncementRow, type AnnouncementType } from '../../PortalAnnouncements';
import { formatDateTime } from '../../PortalApprovals';
import { Errors, inputClass, labelClass, Pager, primaryClass, quietClass, TenantPicker, type Paginated, type TenantOption } from '../../PortalForm';
import PortalLayout, { panelClass, type PortalPageProps } from '../../PortalLayout';
import { PageHeading, SearchField, StatusBadge } from '../../PortalPreview';

type EmployeeOption = { id: string; employee_name: string; employee_number: string; has_account: boolean };

type Props = PortalPageProps & {
    tenants: TenantOption[];
    selectedTenantId: string | null;
    type: AnnouncementType | '';
    search: string;
    timezone: string;
    reminderMinutes: number[];
    storeUrl: string | null;
    employees: EmployeeOption[];
    announcements: Paginated<AnnouncementRow> | null;
};

const textAreaClass = inputClass.replace('h-10', 'min-h-28 py-2.5');

function reminderLabel(minutes: number) {
    return minutes >= 1440 ? `${minutes / 1440} hari sebelumnya` : minutes >= 60 ? `${minutes / 60} jam sebelumnya` : `${minutes} menit sebelumnya`;
}

function RecipientPicker({ employees, selected, onChange }: { employees: EmployeeOption[]; selected: string[]; onChange: (ids: string[]) => void }) {
    const [search, setSearch] = useState('');
    const term = search.trim().toLowerCase();
    const shown = employees.filter((employee) => `${employee.employee_name} ${employee.employee_number}`.toLowerCase().includes(term));
    const chosen = new Set(selected);

    return <div className="mt-3 rounded-xl border border-[#e4eae4] p-3">
        <div className="flex flex-wrap items-center justify-between gap-3"><SearchField value={search} onChange={setSearch} label="Cari nama atau nomor karyawan" /><p aria-live="polite" className="text-xs font-semibold text-[#28744d]">{selected.length} dipilih</p></div>
        <ul className="mt-3 grid max-h-64 gap-1 overflow-y-auto sm:grid-cols-2">{shown.map((employee) => <li key={employee.id}><label className="flex cursor-pointer items-center gap-3 rounded-lg px-2 py-2 text-xs hover:bg-[#f5f8f4]">
            <input type="checkbox" checked={chosen.has(employee.id)} onChange={(event) => onChange(event.target.checked ? [...selected, employee.id] : selected.filter((id) => id !== employee.id))} className="accent-[#174e40]" />
            <span className="min-w-0"><span className="block truncate font-semibold text-[#34473b]">{employee.employee_name}</span><span className="text-[11px] text-[#8a9990]">{employee.employee_number}{!employee.has_account && ' · belum punya akun aktif'}</span></span>
        </label></li>)}</ul>
        {shown.length === 0 && <p className="py-3 text-center text-xs text-[#8a9990]">Tidak ada karyawan yang cocok.</p>}
    </div>;
}

function AnnouncementForm({ url, employees, timezone, reminderMinutes, onClose, onSent }: { url: string; employees: EmployeeOption[]; timezone: string; reminderMinutes: number[]; onClose: () => void; onSent: () => void }) {
    const form = useForm<{ type: AnnouncementType; title: string; body: string; location: string; starts_at: string; ends_at: string; remind_minutes_before: string; audience: 'all' | 'selected'; employee_ids: string[] }>({
        type: 'announcement', title: '', body: '', location: '', starts_at: '', ends_at: '', remind_minutes_before: '', audience: 'all', employee_ids: [],
    });
    const { data } = form;
    const needsTime = data.type === 'meeting' || data.type === 'visit';
    const recipients = data.audience === 'all' ? employees : employees.filter((employee) => data.employee_ids.includes(employee.id));
    const unreachable = recipients.filter((employee) => !employee.has_account).length;

    function submit(event: FormEvent<HTMLFormElement>) {
        event.preventDefault();
        if (!window.confirm(`Kirim pesan ini ke ${data.audience === 'all' ? `semua karyawan (${recipients.length})` : `${recipients.length} karyawan`}?`)) return;
        form.transform((values) => ({
            ...values,
            ends_at: values.starts_at ? values.ends_at : '',
            remind_minutes_before: values.starts_at ? values.remind_minutes_before : '',
            employee_ids: values.audience === 'all' ? [] : values.employee_ids,
        }));
        form.post(url, { preserveScroll: true, onSuccess: onSent });
    }

    return <form onSubmit={submit} className={`${panelClass} mt-4`} aria-labelledby="compose-title">
        <h2 id="compose-title" className="font-heading text-base font-bold">Buat Pesan</h2>
        <div className="mt-4 grid gap-4 sm:grid-cols-[200px_1fr]">
            <label className={labelClass}>Jenis<select value={data.type} onChange={(event) => form.setData('type', event.target.value as AnnouncementType)} className={inputClass}>{Object.entries(announcementTypes).map(([value, label]) => <option key={value} value={value}>{label}</option>)}</select></label>
            <label className={labelClass}>Judul *<input required maxLength={150} value={data.title} onChange={(event) => form.setData('title', event.target.value)} className={inputClass} /></label>
        </div>
        <label className={`${labelClass} mt-4 block`}>Isi pesan *<textarea required maxLength={5000} value={data.body} onChange={(event) => form.setData('body', event.target.value)} className={textAreaClass} /></label>
        <div className="mt-4 grid gap-4 sm:grid-cols-2 xl:grid-cols-4">
            <label className={labelClass}>Mulai{needsTime && ' *'}<input type="datetime-local" required={needsTime} value={data.starts_at} onChange={(event) => form.setData('starts_at', event.target.value)} className={inputClass} /></label>
            <label className={labelClass}>Selesai<input type="datetime-local" disabled={!data.starts_at} min={data.starts_at} value={data.ends_at} onChange={(event) => form.setData('ends_at', event.target.value)} className={`${inputClass} disabled:opacity-50`} /></label>
            <label className={labelClass}>Ingatkan lagi<select disabled={!data.starts_at} value={data.remind_minutes_before} onChange={(event) => form.setData('remind_minutes_before', event.target.value)} className={`${inputClass} disabled:opacity-50`}><option value="">Tidak perlu</option>{reminderMinutes.map((minutes) => <option key={minutes} value={minutes}>{reminderLabel(minutes)}</option>)}</select></label>
            <label className={labelClass}>Lokasi atau tautan rapat<input maxLength={255} value={data.location} onChange={(event) => form.setData('location', event.target.value)} className={inputClass} /></label>
        </div>
        <p className="mt-2 text-[11px] leading-5 text-[#8a9990]">Jam memakai zona waktu perusahaan, {timezone}. Pesan yang punya waktu mulai otomatis masuk ke Google Calendar karyawan saat mereka membuka aplikasi di ponsel Android.</p>
        <fieldset className="mt-4"><legend className={labelClass}>Penerima</legend>
            <div className="mt-2 flex flex-wrap gap-5 text-xs text-[#52665a]">
                <label className="flex items-center gap-2"><input type="radio" name="audience" checked={data.audience === 'all'} onChange={() => form.setData('audience', 'all')} className="accent-[#174e40]" />Semua karyawan aktif ({employees.length})</label>
                <label className="flex items-center gap-2"><input type="radio" name="audience" checked={data.audience === 'selected'} onChange={() => form.setData('audience', 'selected')} className="accent-[#174e40]" />Pilih karyawan</label>
            </div>
            {data.audience === 'selected' && <RecipientPicker employees={employees} selected={data.employee_ids} onChange={(ids) => form.setData('employee_ids', ids)} />}
        </fieldset>
        {unreachable > 0 && <p role="note" className="mt-3 rounded-xl border border-[#eadfbb] bg-[#fffbef] px-4 py-3 text-xs leading-5 text-[#856d35]">{unreachable} penerima belum punya akun aktif, jadi tidak mendapat pemberitahuan. Pesan tetap tampil di aplikasi setelah akunnya aktif.</p>}
        <Errors errors={form.errors} />
        <div className="mt-4 flex gap-3"><button type="submit" disabled={form.processing || recipients.length === 0} className={primaryClass}>{form.processing ? 'Mengirim...' : 'Kirim pesan'}</button><button type="button" onClick={onClose} disabled={form.processing} className={quietClass}>Batal</button></div>
    </form>;
}

export default function Announcements(props: Props) {
    const { announcements, selectedTenantId, storeUrl, timezone, type } = props;
    const url = props.navigation.announcements;
    const [composing, setComposing] = useState(false);
    const [message, setMessage] = useState('');
    const [search, setSearch] = useState(props.search);

    function filter(nextType: string) {
        setMessage('');
        router.get(url, { tenant: selectedTenantId, type: nextType || undefined, search: search.trim() || undefined }, { preserveState: true });
    }

    return <PortalLayout {...props} active="announcements" title="Pengumuman">
        <PageHeading eyebrow="Komunikasi" title="Pengumuman & Pengingat" description="Kirim pengumuman, undangan meeting, atau jadwal kunjungan ke semua atau beberapa karyawan." />
        <TenantPicker tenants={props.tenants} selected={selectedTenantId} url={url}>
            {storeUrl && !composing && <button type="button" onClick={() => { setComposing(true); setMessage(''); }} className={primaryClass}>Buat pesan</button>}
        </TenantPicker>
        {message && <p role="status" className="mt-4 rounded-xl bg-[#eaf6ed] px-4 py-3 text-xs text-[#3d8056]">{message}</p>}
        {storeUrl && composing && <AnnouncementForm key={storeUrl} url={storeUrl} employees={props.employees} timezone={timezone} reminderMinutes={props.reminderMinutes} onClose={() => setComposing(false)} onSent={() => { setComposing(false); setMessage('Pesan terkirim.'); }} />}
        {announcements && <section className={`${panelClass} mt-4 !p-0`} aria-labelledby="sent-title">
            <div className="flex flex-wrap items-end justify-between gap-4 border-b border-[#edf1ed] p-5"><div><h2 id="sent-title" className="font-heading text-base font-bold tracking-[-0.03em]">Pesan Terkirim</h2><p className="mt-1 text-xs text-[#9aa79e]">{announcements.total} pesan</p></div>
                <form onSubmit={(event) => { event.preventDefault(); filter(type); }} className="flex w-full flex-wrap items-center gap-2 sm:w-auto sm:flex-nowrap"><select aria-label="Jenis pesan" value={type} onChange={(event) => filter(event.target.value)} className="h-10 rounded-xl border border-[#e4eae4] bg-white px-3 text-xs text-[#52665a]"><option value="">Semua jenis</option>{Object.entries(announcementTypes).map(([value, label]) => <option key={value} value={value}>{label}</option>)}</select><SearchField value={search} onChange={setSearch} label="Cari judul" /><button type="submit" className={quietClass}>Cari</button></form></div>
            <div className="overflow-x-auto"><table className="w-full min-w-[820px] text-left text-xs"><thead className="bg-[#f8faf8] text-[10px] font-semibold tracking-wider text-[#91a095] uppercase"><tr>{['Pesan', 'Waktu acara', 'Penerima', 'Dibaca', 'Dikirim', 'Tindakan'].map((heading) => <th key={heading} scope="col" className="px-5 py-3">{heading}</th>)}</tr></thead>
                <tbody className="divide-y divide-[#f0f3ef]">{announcements.data.map((row) => <tr key={row.id} className="align-top text-[#74847a] hover:bg-[#fafcf9]">
                    <td className="max-w-[300px] px-5 py-4"><p className="font-semibold break-words text-[#34473b]">{row.title}</p><p className="mt-1.5 flex flex-wrap gap-1.5"><StatusBadge tone={row.type === 'reminder' ? 'amber' : 'green'}>{announcementTypes[row.type]}</StatusBadge>{row.cancelled && <StatusBadge tone="red">Dibatalkan</StatusBadge>}</p></td>
                    <td className="px-5 py-4">{schedule(row, timezone) ?? '—'}{row.location && <p className="mt-1 max-w-[220px] text-[11px] break-words text-[#9aa79e]">{row.location}</p>}</td>
                    <td className="px-5 py-4">{audienceLabel(row)}</td>
                    <td className="px-5 py-4 whitespace-nowrap">{row.read_count} dari {row.recipient_count}</td>
                    <td className="px-5 py-4">{formatDateTime(row.created_at, timezone)}{row.sender_name && <p className="mt-1 text-[11px] text-[#9aa79e]">{row.sender_name}</p>}</td>
                    <td className="px-5 py-4"><Link href={row.show_url} className="font-semibold text-[#28744d]">Lihat</Link></td>
                </tr>)}</tbody></table></div>
            {announcements.data.length === 0 && <p className="px-5 py-10 text-center text-sm text-[#8a9990]">{type || props.search ? 'Tidak ada pesan yang cocok.' : 'Belum ada pesan yang dikirim.'}</p>}
            <Pager page={announcements} />
        </section>}
    </PortalLayout>;
}

import { Link, useForm } from '@inertiajs/react';
import { BuildingsIcon } from '@phosphor-icons/react/Buildings';
import { IdentificationBadgeIcon } from '@phosphor-icons/react/IdentificationBadge';
import { MapPinIcon } from '@phosphor-icons/react/MapPin';
import { useState, type FormEvent, type ReactNode } from 'react';
import { Errors, inputClass, labelClass, primaryClass, quietClass, TenantPicker, type TenantOption } from '../../PortalForm';
import PortalLayout, { panelClass, type PortalPageProps } from '../../PortalLayout';
import { PageHeading, PreviewStats, StatusBadge } from '../../PortalPreview';

type Unit = { id: string; code: string; name: string; is_active: boolean; members: number; update_url: string | null };
type Department = Unit & { description: string | null; parent_id: string | null };
type Position = Unit & { description: string | null; department_id: string | null };
type Location = Unit & { address: string | null; geofence_radius_meters: number | null };
export type Company = { company_name: string; legal_name: string | null; address: string | null; email: string | null; phone: string | null; timezone: string | null };

type Props = PortalPageProps & {
    tenants: TenantOption[];
    selectedTenantId: string | null;
    canDecide: boolean;
    organization: {
        company: Company;
        departments: Department[];
        positions: Position[];
        locations: Location[];
        urls: { company: string; department: string; position: string; location: string } | null;
    } | null;
};

type Option = { id: string; name: string };

const timezones = [['Asia/Jakarta', 'WIB (Asia/Jakarta)'], ['Asia/Makassar', 'WITA (Asia/Makassar)'], ['Asia/Jayapura', 'WIT (Asia/Jayapura)']];

export function UnitForm({ unit, url, relation, onDone }: { unit: Department | Position | null; url: string; relation: { key: 'parent_id' | 'department_id'; label: string; options: Option[] }; onDone: () => void }) {
    const current = unit && (relation.key === 'parent_id' ? (unit as Department).parent_id : (unit as Position).department_id);
    const form = useForm({ code: unit?.code ?? '', name: unit?.name ?? '', description: unit?.description ?? '', relation: current ?? '', is_active: unit?.is_active ?? true });

    function submit(event: FormEvent<HTMLFormElement>) {
        event.preventDefault();
        form.transform(({ relation: related, ...data }) => ({ ...data, description: data.description || null, [relation.key]: related || null }));
        const options = { preserveScroll: true, onSuccess: onDone };
        if (unit) form.patch(url, options);
        else form.post(url, options);
    }

    return <form onSubmit={submit} className="mt-3 rounded-xl bg-[#f8faf8] p-4">
        <div className="grid gap-4 sm:grid-cols-2">
            <label className={labelClass}>Kode *<input required maxLength={50} pattern="[A-Za-z0-9._\/\-]+" value={form.data.code} onChange={(event) => form.setData('code', event.target.value)} className={inputClass} /></label>
            <label className={labelClass}>Nama *<input required maxLength={255} value={form.data.name} onChange={(event) => form.setData('name', event.target.value)} className={inputClass} /></label>
            <label className={labelClass}>{relation.label}<select value={form.data.relation} onChange={(event) => form.setData('relation', event.target.value)} className={inputClass}><option value="">Tidak ada</option>{relation.options.filter((option) => option.id !== unit?.id).map((option) => <option key={option.id} value={option.id}>{option.name}</option>)}</select></label>
            <label className={labelClass}>Keterangan<input maxLength={10000} value={form.data.description} onChange={(event) => form.setData('description', event.target.value)} className={inputClass} /></label>
        </div>
        <label className="mt-3 flex items-center gap-2 text-xs text-[#52665a]"><input type="checkbox" checked={form.data.is_active} onChange={(event) => form.setData('is_active', event.target.checked)} />Aktif</label>
        <Errors errors={form.errors} />
        <div className="mt-4 flex gap-3"><button type="submit" disabled={form.processing} className={primaryClass}>Simpan</button><button type="button" onClick={onDone} className={quietClass}>Batal</button></div>
    </form>;
}

function LocationForm({ location, url, onDone }: { location: Location; url: string; onDone: () => void }) {
    const form = useForm({ code: location.code, name: location.name, address: location.address ?? '', geofence_radius_meters: location.geofence_radius_meters?.toString() ?? '', is_active: location.is_active });

    function submit(event: FormEvent<HTMLFormElement>) {
        event.preventDefault();
        form.transform((data) => ({ ...data, address: data.address || null, geofence_radius_meters: data.geofence_radius_meters ? Number(data.geofence_radius_meters) : null }));
        form.patch(url, { preserveScroll: true, onSuccess: onDone });
    }

    return <form onSubmit={submit} className="mt-3 rounded-xl bg-[#f8faf8] p-4">
        <div className="grid gap-4 sm:grid-cols-2">
            <label className={labelClass}>Kode *<input required maxLength={50} pattern="[A-Za-z0-9._\/\-]+" value={form.data.code} onChange={(event) => form.setData('code', event.target.value)} className={inputClass} /></label>
            <label className={labelClass}>Nama *<input required maxLength={255} value={form.data.name} onChange={(event) => form.setData('name', event.target.value)} className={inputClass} /></label>
            <label className={labelClass}>Alamat<input maxLength={10000} value={form.data.address} onChange={(event) => form.setData('address', event.target.value)} className={inputClass} /></label>
            <label className={labelClass}>Radius absensi (meter)<input type="number" min={1} max={100000} value={form.data.geofence_radius_meters} onChange={(event) => form.setData('geofence_radius_meters', event.target.value)} className={inputClass} /></label>
        </div>
        <label className="mt-3 flex items-center gap-2 text-xs text-[#52665a]"><input type="checkbox" checked={form.data.is_active} onChange={(event) => form.setData('is_active', event.target.checked)} />Aktif</label>
        <Errors errors={form.errors} />
        <div className="mt-4 flex gap-3"><button type="submit" disabled={form.processing} className={primaryClass}>Simpan</button><button type="button" onClick={onDone} className={quietClass}>Batal</button></div>
    </form>;
}

export function CompanyForm({ company, url }: { company: Company; url: string }) {
    const form = useForm({ company_name: company.company_name, legal_name: company.legal_name ?? '', address: company.address ?? '', email: company.email ?? '', phone: company.phone ?? '', timezone: company.timezone ?? '' });
    const known = timezones.some(([value]) => value === company.timezone);

    function submit(event: FormEvent<HTMLFormElement>) {
        event.preventDefault();
        form.transform((data) => ({ ...data, legal_name: data.legal_name || null, address: data.address || null, email: data.email || null, phone: data.phone || null }));
        form.put(url, { preserveScroll: true, onSuccess: () => form.setDefaults() });
    }

    return <form onSubmit={submit}>
        <div className="mt-4 grid gap-4 sm:grid-cols-2 lg:grid-cols-3">
            <label className={labelClass}>Nama perusahaan *<input required maxLength={255} value={form.data.company_name} onChange={(event) => form.setData('company_name', event.target.value)} className={inputClass} /></label>
            <label className={labelClass}>Nama badan hukum<input maxLength={255} value={form.data.legal_name} onChange={(event) => form.setData('legal_name', event.target.value)} className={inputClass} /></label>
            <label className={labelClass}>Zona waktu *<select required value={form.data.timezone} onChange={(event) => form.setData('timezone', event.target.value)} className={inputClass}><option value="">Pilih zona waktu</option>{timezones.map(([value, label]) => <option key={value} value={value}>{label}</option>)}{company.timezone && !known && <option value={company.timezone}>{company.timezone}</option>}</select></label>
            <label className={labelClass}>Alamat<input maxLength={10000} value={form.data.address} onChange={(event) => form.setData('address', event.target.value)} className={inputClass} /></label>
            <label className={labelClass}>Email<input type="email" maxLength={255} value={form.data.email} onChange={(event) => form.setData('email', event.target.value)} className={inputClass} /></label>
            <label className={labelClass}>Telepon<input maxLength={50} value={form.data.phone} onChange={(event) => form.setData('phone', event.target.value)} className={inputClass} /></label>
        </div>
        <Errors errors={form.errors} />
        <button type="submit" disabled={form.processing || !form.isDirty} className={`${primaryClass} mt-4`}>Simpan perusahaan</button>
    </form>;
}

function UnitRow({ unit, detail, onEdit, children }: { unit: Unit; detail: string; onEdit: () => void; children: ReactNode }) {
    return <li className="py-3 text-xs"><div className="flex flex-wrap items-center justify-between gap-3">
        <div className="min-w-0"><p className="font-semibold text-[#385a49]">{unit.name} <span className="font-normal text-[#9aa79e]">{unit.code}</span></p>{detail && <p className="mt-1 text-[#8a9990]">{detail}</p>}</div>
        <div className="flex items-center gap-3"><span className="whitespace-nowrap text-[#718379]">{unit.members} orang</span>{!unit.is_active && <StatusBadge tone="neutral">Nonaktif</StatusBadge>}{unit.update_url && <button type="button" onClick={onEdit} className={quietClass}>Ubah</button>}</div>
    </div>{children}</li>;
}

export default function Organization(props: Props) {
    const { organization } = props;
    const [editing, setEditing] = useState<string | null>(null);
    const done = () => setEditing(null);
    const departments = organization?.departments ?? [];
    const departmentName = (id: string | null) => departments.find((department) => department.id === id)?.name;
    const activeDepartments = departments.filter((department) => department.is_active);

    return <PortalLayout {...props} active="organization" title="Organisasi">
        <PageHeading eyebrow="Struktur perusahaan" title="Organisasi" description="Kelola data perusahaan, departemen, jabatan, dan lokasi kerja." />
        <TenantPicker tenants={props.tenants} selected={props.selectedTenantId} url={props.navigation.organization} />
        {!organization && <p className="mt-4 text-xs text-[#8a9990]">Pilih perusahaan untuk melihat organisasinya.</p>}
        {organization && <>
            {!props.canDecide && <p className="mt-4 text-xs text-[#8a9990]">HR dapat melihat struktur organisasi. Hanya owner yang dapat mengubahnya.</p>}
            <PreviewStats items={[
                { label: 'Departemen', value: activeDepartments.length, detail: 'Aktif', icon: BuildingsIcon },
                { label: 'Jabatan', value: organization.positions.filter((item) => item.is_active).length, detail: 'Aktif', icon: IdentificationBadgeIcon },
                { label: 'Lokasi Kerja', value: organization.locations.filter((item) => item.is_active).length, detail: 'Aktif', icon: MapPinIcon },
            ]} />
            <section className={`${panelClass} mt-4`} aria-labelledby="company-title"><h2 id="company-title" className="font-heading text-base font-bold">Perusahaan</h2>
                {organization.urls ? <CompanyForm key={props.selectedTenantId} company={organization.company} url={organization.urls.company} /> : <p className="mt-3 text-xs leading-5 text-[#74847a]">{[organization.company.legal_name ?? organization.company.company_name, organization.company.address, organization.company.email, organization.company.phone, organization.company.timezone].filter(Boolean).join(' · ')}</p>}
            </section>
            <div className="mt-4 grid items-start gap-4 xl:grid-cols-2">
                <section className={panelClass} aria-labelledby="departments-title">
                    <div className="flex items-center justify-between gap-3"><h2 id="departments-title" className="font-heading text-base font-bold">Departemen</h2>{organization.urls && <button type="button" onClick={() => setEditing('new-department')} className={quietClass}>Tambah departemen</button>}</div>
                    {editing === 'new-department' && organization.urls && <UnitForm unit={null} url={organization.urls.department} relation={{ key: 'parent_id', label: 'Induk', options: activeDepartments }} onDone={done} />}
                    <ul className="mt-3 divide-y divide-[#f0f3ef]">{departments.map((item) => <UnitRow key={item.id} unit={item} detail={[departmentName(item.parent_id) && `Bagian dari ${departmentName(item.parent_id)}`, item.description].filter(Boolean).join(' · ')} onEdit={() => setEditing(item.id)}>{editing === item.id && item.update_url && <UnitForm unit={item} url={item.update_url} relation={{ key: 'parent_id', label: 'Induk', options: activeDepartments }} onDone={done} />}</UnitRow>)}{departments.length === 0 && <li className="py-3 text-xs text-[#8a9990]">Belum ada departemen.</li>}</ul>
                </section>
                <section className={panelClass} aria-labelledby="positions-title">
                    <div className="flex items-center justify-between gap-3"><h2 id="positions-title" className="font-heading text-base font-bold">Jabatan</h2>{organization.urls && <button type="button" onClick={() => setEditing('new-position')} className={quietClass}>Tambah jabatan</button>}</div>
                    {editing === 'new-position' && organization.urls && <UnitForm unit={null} url={organization.urls.position} relation={{ key: 'department_id', label: 'Departemen', options: activeDepartments }} onDone={done} />}
                    <ul className="mt-3 divide-y divide-[#f0f3ef]">{organization.positions.map((item) => <UnitRow key={item.id} unit={item} detail={[departmentName(item.department_id), item.description].filter(Boolean).join(' · ')} onEdit={() => setEditing(item.id)}>{editing === item.id && item.update_url && <UnitForm unit={item} url={item.update_url} relation={{ key: 'department_id', label: 'Departemen', options: activeDepartments }} onDone={done} />}</UnitRow>)}{organization.positions.length === 0 && <li className="py-3 text-xs text-[#8a9990]">Belum ada jabatan.</li>}</ul>
                </section>
                <section className={`${panelClass} xl:col-span-2`} aria-labelledby="locations-title">
                    <div className="flex items-center justify-between gap-3"><h2 id="locations-title" className="font-heading text-base font-bold">Lokasi Kerja</h2>{organization.urls && <Link href={organization.urls.location} className={quietClass}>Tambah di Pengaturan</Link>}</div>
                    <ul className="mt-3 divide-y divide-[#f0f3ef]">{organization.locations.map((item) => <UnitRow key={item.id} unit={item} detail={[item.address, item.geofence_radius_meters ? `radius ${item.geofence_radius_meters} m` : 'radius absensi belum diatur'].filter(Boolean).join(' · ')} onEdit={() => setEditing(item.id)}>{editing === item.id && item.update_url && <LocationForm location={item} url={item.update_url} onDone={done} />}</UnitRow>)}{organization.locations.length === 0 && <li className="py-3 text-xs text-[#8a9990]">Belum ada lokasi kerja.</li>}</ul>
                </section>
            </div>
        </>}
    </PortalLayout>;
}

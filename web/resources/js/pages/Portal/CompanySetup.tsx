import { Link } from '@inertiajs/react';
import { BuildingsIcon } from '@phosphor-icons/react/Buildings';
import { CalendarCheckIcon } from '@phosphor-icons/react/CalendarCheck';
import { CheckCircleIcon } from '@phosphor-icons/react/CheckCircle';
import { CircleIcon } from '@phosphor-icons/react/Circle';
import { ClockIcon } from '@phosphor-icons/react/Clock';
import { SquaresFourIcon } from '@phosphor-icons/react/SquaresFour';
import { UsersThreeIcon } from '@phosphor-icons/react/UsersThree';
import { lazy, Suspense, useState, type ComponentType, type ReactNode } from 'react';
import { primaryClass, quietClass, TenantPicker, WorkflowEditor, type TenantOption } from '../../PortalForm';
import PortalLayout, { panelClass, type PortalPageProps } from '../../PortalLayout';
import { PageHeading, ProgressBar, SectionHeading, StatusBadge } from '../../PortalPreview';
import { TypeForm } from './LeaveSettings';
import { CompanyForm, UnitForm, type Company } from './Organization';
import { AttendanceDefaults, type AttendanceSetup } from './Settings';

const WorkLocationForm = lazy(() => import('./WorkLocationForm'));

type StepKey = 'company' | 'organization' | 'attendance' | 'approval' | 'employees';
type ItemKey = 'address' | 'email' | 'phone' | 'timezone' | 'legal_name' | 'department' | 'position' | 'location' | 'schedule' | 'attendance_default'
    | 'leave_type' | 'leave_workflow' | 'overtime_workflow' | 'employee' | 'payroll_workdays' | 'payroll_rules';
type Item = { key: ItemKey; required: boolean; done: boolean };
type Step = { key: StepKey; items: Item[] };
type Named = { id: string; name: string };

type Setup = {
    progress: { percentage: number; completed: number; total: number; steps: Step[] };
    company: Company;
    departments: Named[];
    positions: Named[];
    attendance: AttendanceSetup;
    leaveTypes: Named[];
    owners: { id: number; name: string }[];
    leaveApprovers: number[];
    overtimeApprovers: number[];
    employeeCount: number;
    urls: Record<'company' | 'department' | 'position' | 'leave_type' | 'leave_workflow' | 'overtime_workflow' | 'employees' | 'payroll_settings', string>;
};

type Props = PortalPageProps & { tenants: TenantOption[]; selectedTenantId: string | null; pageUrl: string; setup: Setup | null };

const stepInfo: Record<StepKey, { label: string; description: string; icon: ComponentType<{ size?: number }> }> = {
    company: { label: 'Perusahaan', description: 'Identitas dan kontak perusahaan. Zona waktu dipakai untuk tanggal cuti, laporan, dan penggajian.', icon: BuildingsIcon },
    organization: { label: 'Struktur', description: 'Departemen dan jabatan untuk menempatkan karyawan.', icon: SquaresFourIcon },
    attendance: { label: 'Absensi', description: 'Lokasi, jadwal, lalu default absensi. Buat lokasi dan jadwal lebih dulu.', icon: ClockIcon },
    approval: { label: 'Cuti & Lembur', description: 'Jenis cuti dan siapa yang menyetujui pengajuan karyawan.', icon: CalendarCheckIcon },
    employees: { label: 'Karyawan', description: 'Tambahkan karyawan satu per satu atau impor dari CSV.', icon: UsersThreeIcon },
};

const itemLabels: Record<ItemKey, string> = {
    address: 'Alamat', email: 'Email', phone: 'Telepon', timezone: 'Zona waktu', legal_name: 'Nama badan hukum',
    department: 'Minimal satu departemen', position: 'Minimal satu jabatan',
    location: 'Lokasi kerja dengan titik, radius, dan zona waktu', schedule: 'Jadwal kerja', attendance_default: 'Default absensi',
    leave_type: 'Minimal satu jenis cuti', leave_workflow: 'Alur persetujuan cuti', overtime_workflow: 'Alur persetujuan lembur',
    employee: 'Minimal satu karyawan aktif', payroll_workdays: 'Hari kerja penggajian', payroll_rules: 'Aturan lembur, BPJS, dan pajak',
};

const missingIn = (step: Step) => step.items.filter((item) => item.required && !item.done).length;

function UnitSection({ title, units, url, relation }: { title: string; units: Named[]; url: string; relation: Parameters<typeof UnitForm>[0]['relation'] }) {
    const [adding, setAdding] = useState(false);

    return <section className={panelClass} aria-label={title}>
        <div className="flex items-center justify-between gap-3"><h3 className="font-heading text-sm font-bold">{title}</h3>{!adding && <button type="button" onClick={() => setAdding(true)} className={quietClass}>Tambah {title.toLowerCase()}</button>}</div>
        {adding && <UnitForm unit={null} url={url} relation={relation} onDone={() => setAdding(false)} />}
        <NameList names={units.map((unit) => unit.name)} empty={`Belum ada ${title.toLowerCase()}.`} />
    </section>;
}

function NameList({ names, empty }: { names: string[]; empty: string }) {
    return names.length === 0
        ? <p className="mt-3 text-xs text-[#8a9990]">{empty}</p>
        : <ul className="mt-3 flex flex-wrap gap-2">{names.map((name, index) => <li key={`${name}-${index}`} className="rounded-full bg-[#f1f7f1] px-3 py-1.5 text-xs font-semibold text-[#385a49]">{name}</li>)}</ul>;
}

function AttendanceStep({ setup, tenantId }: { setup: AttendanceSetup; tenantId: string }) {
    const [addingLocation, setAddingLocation] = useState(false);

    if (addingLocation && setup.workLocationUrl && setup.reverseGeocodeUrl) {
        return <Suspense fallback={<p role="status" className="mt-4 text-xs text-[#8a9990]">Memuat formulir lokasi...</p>}>
            <WorkLocationForm storeUrl={setup.workLocationUrl} reverseUrl={setup.reverseGeocodeUrl} mapStyleUrl={setup.mapStyleUrl} geocodingAvailable={setup.geocodingAvailable} backLabel="Kembali ke langkah absensi" onClose={() => setAddingLocation(false)} onSaved={() => setAddingLocation(false)} />
        </Suspense>;
    }

    return <>
        <section className={`${panelClass} mt-4`} aria-label="Lokasi kerja">
            <div className="flex items-center justify-between gap-3"><h3 className="font-heading text-sm font-bold">Lokasi kerja</h3><button type="button" onClick={() => setAddingLocation(true)} className={quietClass}>Tambah lokasi kerja</button></div>
            <NameList names={setup.defaultLocations.map((location) => location.name)} empty="Belum ada lokasi yang siap dipakai absensi." />
        </section>
        <AttendanceDefaults props={{ ...setup, selectedTenantId: tenantId, canManageDefaults: true }} />
    </>;
}

function ApprovalStep({ setup }: { setup: Setup }) {
    const [adding, setAdding] = useState(false);

    return <>
        <section className={`${panelClass} mt-4`} aria-label="Jenis cuti">
            <div className="flex items-center justify-between gap-3"><h3 className="font-heading text-sm font-bold">Jenis cuti</h3>{!adding && <button type="button" onClick={() => setAdding(true)} className={quietClass}>Tambah jenis cuti</button>}</div>
            {adding && <TypeForm type={null} url={setup.urls.leave_type} onDone={() => setAdding(false)} />}
            <NameList names={setup.leaveTypes.map((type) => type.name)} empty="Belum ada jenis cuti yang aktif." />
        </section>
        <WorkflowEditor title="Alur Persetujuan Cuti" owners={setup.owners} approvers={setup.leaveApprovers} url={setup.urls.leave_workflow} emptyText="Belum ada pemberi persetujuan. Karyawan belum bisa mengajukan cuti." />
        <WorkflowEditor title="Alur Persetujuan Lembur" owners={setup.owners} approvers={setup.overtimeApprovers} url={setup.urls.overtime_workflow} emptyText="Belum ada pemberi persetujuan. Karyawan belum bisa mengajukan lembur." />
    </>;
}

function Wizard({ setup, tenantId, dashboardUrl }: { setup: Setup; tenantId: string; dashboardUrl: string }) {
    const { progress, urls } = setup;
    const { steps } = progress;
    // Saving a form reloads the props but keeps this state, so the owner stays on the step they are filling in.
    const [current, setCurrent] = useState(() => Math.max(0, steps.findIndex((step) => missingIn(step) > 0)));
    const step = steps[current];
    const info = stepInfo[step.key];
    const missing = progress.total - progress.completed;
    const next = steps[current + 1];

    function open(index: number) {
        setCurrent(index);
        window.scrollTo({ top: 0 });
    }

    const content: Record<StepKey, () => ReactNode> = {
        company: () => <section className={`${panelClass} mt-4`} aria-label="Data perusahaan"><CompanyForm company={setup.company} url={urls.company} /></section>,
        organization: () => <div className="mt-4 grid items-start gap-4 xl:grid-cols-2">
            <UnitSection title="Departemen" units={setup.departments} url={urls.department} relation={{ key: 'parent_id', label: 'Induk', options: setup.departments }} />
            <UnitSection title="Jabatan" units={setup.positions} url={urls.position} relation={{ key: 'department_id', label: 'Departemen', options: setup.departments }} />
        </div>,
        attendance: () => <AttendanceStep setup={setup.attendance} tenantId={tenantId} />,
        approval: () => <ApprovalStep setup={setup} />,
        employees: () => <section className={`${panelClass} mt-4`} aria-label="Data karyawan">
            <p className="text-xs text-[#52665a]">{setup.employeeCount > 0 ? `${setup.employeeCount} karyawan aktif sudah terdaftar.` : 'Belum ada karyawan aktif.'}</p>
            <div className="mt-4 flex flex-wrap gap-3"><Link href={urls.employees} className={primaryClass}>Buka halaman Karyawan</Link><Link href={urls.payroll_settings} className={`${quietClass} inline-flex h-10 items-center`}>Pengaturan penggajian (opsional)</Link></div>
        </section>,
    };

    return <>
        <section className={`${panelClass} mt-4`} aria-labelledby="progress-title">
            <div className="flex flex-wrap items-center gap-x-6 gap-y-3">
                <p className="font-heading text-[40px] leading-none font-bold tracking-[-0.05em] text-[#145b3e]">{progress.percentage}%</p>
                <div className="min-w-[220px] flex-1"><h2 id="progress-title" className="text-sm font-bold text-[#34473b]">{missing === 0 ? 'Semua data wajib sudah lengkap' : `${missing} data wajib masih harus diisi`}</h2><p role="status" className="mt-1 mb-3 text-xs text-[#8a9990]">{progress.completed} dari {progress.total} data wajib terisi</p><ProgressBar value={progress.percentage} label="Kelengkapan data perusahaan" /></div>
                {missing === 0 && <Link href={dashboardUrl} className={primaryClass}>Selesai, buka dashboard</Link>}
            </div>
            <nav aria-label="Langkah kelengkapan data" className="mt-5 border-t border-[#edf1ed] pt-4">
                <ol className="grid gap-2 sm:grid-cols-3 xl:grid-cols-5">{steps.map((item, index) => {
                    const left = missingIn(item);
                    return <li key={item.key}><button type="button" onClick={() => open(index)} aria-current={index === current ? 'step' : undefined} className={`flex w-full items-center gap-3 rounded-xl border px-3 py-2.5 text-left focus-visible:outline-2 focus-visible:outline-[#176748] ${index === current ? 'border-[#d9c48a] bg-[#f6f0df]' : 'border-[#e6e9e5] bg-white hover:bg-[#f8faf8]'}`}>
                        {left === 0 ? <CheckCircleIcon size={26} weight="fill" className="shrink-0 text-[#08794f]" /> : <span className="flex h-[26px] w-[26px] shrink-0 items-center justify-center rounded-full bg-[#e9eee9] text-xs font-bold text-[#52665a]">{index + 1}</span>}
                        <span className="min-w-0"><span className="block truncate text-xs font-bold text-[#34473b]">{stepInfo[item.key].label}</span><span className="mt-0.5 block text-[11px] text-[#75867a]">{left === 0 ? 'Lengkap' : `Kurang ${left} data`}</span></span>
                    </button></li>;
                })}</ol>
            </nav>
        </section>

        <section className={`${panelClass} mt-4`} aria-labelledby="step-title">
            <SectionHeading id="step-title" icon={info.icon} title={`Langkah ${current + 1} dari ${steps.length}: ${info.label}`} description={info.description} />
            <ul className="mt-4 grid gap-x-6 gap-y-2.5 sm:grid-cols-2">{step.items.map((item) => <li key={item.key} className="flex items-center gap-2 text-xs text-[#385a49]">
                {item.done ? <CheckCircleIcon size={18} weight="fill" className="shrink-0 text-[#08794f]" /> : <CircleIcon size={18} className="shrink-0 text-[#a9b6ac]" />}
                <span>{itemLabels[item.key]}<span className="sr-only">{item.done ? ', sudah terisi' : ', belum diisi'}</span></span>
                {!item.required && <StatusBadge tone="neutral">Opsional</StatusBadge>}
            </li>)}</ul>
        </section>

        <div key={step.key}>{content[step.key]()}</div>

        <div className="mt-5 flex justify-between gap-3">
            {current > 0 ? <button type="button" onClick={() => open(current - 1)} className={`${quietClass} h-10 bg-white`}>Sebelumnya</button> : <span />}
            {next && <button type="button" onClick={() => open(current + 1)} className={missingIn(step) > 0 ? `${quietClass} h-10 bg-white` : primaryClass}>{missingIn(step) > 0 ? 'Lewati dulu' : `Lanjut ke ${stepInfo[next.key].label}`}</button>}
        </div>
    </>;
}

export default function CompanySetup(props: Props) {
    return <PortalLayout {...props} active="settings" title="Kelengkapan Data">
        <PageHeading eyebrow="Persiapan perusahaan" title="Kelengkapan Data Perusahaan" description="Isi data berikut agar absensi, cuti, dan lembur siap dipakai karyawan." />
        {(props.tenants.length > 1 || !props.selectedTenantId) && <TenantPicker tenants={props.tenants} selected={props.selectedTenantId} url={props.pageUrl} />}
        {props.setup && props.selectedTenantId
            ? <Wizard key={props.selectedTenantId} setup={props.setup} tenantId={props.selectedTenantId} dashboardUrl={props.navigation.dashboard} />
            : <p className="mt-4 text-xs text-[#8a9990]">Pilih perusahaan untuk melihat kelengkapan datanya.</p>}
    </PortalLayout>;
}

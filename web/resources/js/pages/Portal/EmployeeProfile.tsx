import { Link } from '@inertiajs/react';
import { AirplaneTiltIcon } from '@phosphor-icons/react/AirplaneTilt';
import { ArrowLeftIcon } from '@phosphor-icons/react/ArrowLeft';
import { DeviceMobileIcon } from '@phosphor-icons/react/DeviceMobile';
import { FilesIcon } from '@phosphor-icons/react/Files';
import { IdentificationCardIcon } from '@phosphor-icons/react/IdentificationCard';
import { MapPinIcon } from '@phosphor-icons/react/MapPin';
import { SignatureIcon } from '@phosphor-icons/react/Signature';
import { WalletIcon } from '@phosphor-icons/react/Wallet';
import { formatDate } from '../../PortalApprovals';
import PortalLayout, { panelClass, type PortalPageProps } from '../../PortalLayout';
import { StatusBadge } from '../../PortalPreview';
import { TabList, TabPanel, useHashTab, type PortalTab } from '../../PortalTabs';
import EmployeeAccount, { accountStatuses, type EmployeeAccountProps } from './EmployeeAccount';
import EmployeeFiles, { contractTypes, type EmployeeFilesProps } from './EmployeeFiles';
import EmployeeLeave, { type EmployeeLeaveProps } from './EmployeeLeave';
import EmployeeLocations, { type EmployeeLocationsProps } from './EmployeeLocations';
import EmployeePayroll, { type EmployeePayrollProps } from './EmployeePayroll';
import EmployeePhoto, { type EmployeePhotoProps } from './EmployeePhoto';

type Props = PortalPageProps & EmployeeLocationsProps & {
    companyName: string;
    backUrl: string;
    employee: {
        name: string;
        employee_number: string;
        email: string | null;
        phone: string | null;
        join_date: string | null;
        status: string;
        department: string | null;
        position: string | null;
        primary_location: string | null;
    };
    photo: EmployeePhotoProps['photo'];
    account: EmployeeAccountProps['account'];
    leave: EmployeeLeaveProps['leave'];
    payroll: EmployeePayrollProps['payroll'] | null;
    files: EmployeeFilesProps['files'];
};

const statuses: Record<string, string> = {
    active: 'Aktif',
    inactive: 'Tidak aktif',
    suspended: 'Ditangguhkan',
    resigned: 'Mengundurkan diri',
    terminated: 'Diberhentikan',
};

function DetailGroup({ title, items }: { title: string; items: [string, string | null][] }) {
    return <section className={panelClass}>
        <h2 className="font-heading text-base font-bold">{title}</h2>
        <dl className="mt-3 divide-y divide-[#f0f3ef] text-xs">{items.map(([label, value]) => <div key={label} className="flex justify-between gap-6 py-3"><dt className="shrink-0 text-[#7d8d83]">{label}</dt><dd className="min-w-0 text-right font-semibold break-words text-[#34473b]">{value || '—'}</dd></div>)}</dl>
    </section>;
}

export default function EmployeeProfile(props: Props) {
    const { employee, account, files, leave, payroll } = props;
    const accountStatus = accountStatuses[account.status];
    const activeContract = files.contracts.find((contract) => contract.status === 'active');
    const year = new Date().getFullYear();
    const balances = leave.balances.filter((balance) => balance.year === year);
    const sharedDocuments = files.documents.filter((document) => document.shared_with_employee).length;

    const tabs: PortalTab[] = [
        { id: 'ringkasan', label: 'Ringkasan', icon: IdentificationCardIcon },
        { id: 'akun', label: 'Akun', icon: DeviceMobileIcon, attention: account.delivery === 'failed' ? 'Email undangan gagal dikirim' : account.status === 'expired' ? 'Undangan kedaluwarsa' : null },
        { id: 'berkas', label: 'Kontrak & Dokumen', icon: FilesIcon, count: files.contracts.length + files.documents.length },
        ...(payroll ? [{ id: 'gaji', label: 'Gaji & Pajak', icon: WalletIcon, attention: payroll.salaries.length === 0 ? 'Gaji pokok belum dicatat' : null }] : []),
        { id: 'cuti', label: 'Cuti', icon: AirplaneTiltIcon },
        { id: 'lokasi', label: 'Lokasi', icon: MapPinIcon, count: props.assignments.filter((item) => !item.archived).length },
    ];
    const [active, setActive] = useHashTab(tabs);

    const shortcuts = [
        { tab: 'akun', icon: DeviceMobileIcon, label: 'Akun aplikasi', value: accountStatus.label, detail: 'Untuk masuk ke aplikasi mobile' },
        { tab: 'berkas', icon: SignatureIcon, label: 'Kontrak aktif', value: activeContract ? contractTypes[activeContract.contract_type] ?? activeContract.contract_type : 'Belum ada', detail: activeContract ? activeContract.end_date ? `Sampai ${formatDate(activeContract.end_date)}` : 'Tanpa batas waktu' : 'Tidak ada kontrak berstatus aktif' },
        { tab: 'berkas', icon: FilesIcon, label: 'Dokumen', value: `${files.documents.length} berkas`, detail: `${sharedDocuments} dibagikan ke karyawan` },
        { tab: 'cuti', icon: AirplaneTiltIcon, label: `Sisa cuti ${year}`, value: balances.length > 0 ? `${balances[0].available_days} hari` : 'Belum ada', detail: balances.length > 0 ? `${balances[0].type ?? 'Cuti'}${balances.length > 1 ? ` · ${balances.length - 1} jenis lain` : ''}` : 'Saldo belum diisi' },
    ];

    return <PortalLayout {...props} active="employees" title="Profil Karyawan">
        <Link href={props.backUrl} className="inline-flex items-center gap-2 text-xs font-semibold text-[#28744d]"><ArrowLeftIcon size={16} /> Kembali ke karyawan</Link>
        <div className={`${panelClass} mt-5 overflow-hidden !p-0`}>
            <div className="flex flex-col items-center gap-5 bg-gradient-to-br from-[#eef7f0] via-[#fafcf8] to-[#fbf6e8] px-5 py-7 text-center sm:flex-row sm:items-center sm:gap-7 sm:px-7 sm:text-left">
                <EmployeePhoto photo={props.photo} name={employee.name} />
                <div className="min-w-0 flex-1">
                    <p className="text-[11px] font-bold tracking-[0.12em] text-[#5c8a6c] uppercase">{props.companyName}</p>
                    <h1 className="mt-1.5 font-heading text-2xl font-bold tracking-[-0.045em] break-words text-[#142b20] sm:text-[30px]">{employee.name}</h1>
                    <p className="mt-1.5 text-sm text-[#5f7267]">{[employee.position, employee.department].filter(Boolean).join(' · ') || 'Jabatan belum ditentukan'}</p>
                    <div className="mt-4 flex flex-wrap items-center justify-center gap-2 sm:justify-start"><StatusBadge tone={employee.status === 'active' ? 'green' : 'neutral'}>{statuses[employee.status] ?? employee.status}</StatusBadge><span className="rounded-full border border-[#e3e8e0] bg-white/70 px-2.5 py-1 text-[10px] font-semibold text-[#5f7267]">{employee.employee_number}</span></div>
                </div>
            </div>
            <div className="border-t border-[#edf1ed]"><TabList tabs={tabs} active={active} onChange={setActive} label="Bagian profil karyawan" /></div>
        </div>

        <TabPanel id="ringkasan" active={active}>
            <div className="mt-5 grid gap-4 sm:grid-cols-2 xl:grid-cols-4">{shortcuts.map(({ tab, icon: Icon, label, value, detail }) => <button key={label} type="button" onClick={() => setActive(tab)} className="flex items-start gap-3.5 rounded-2xl border border-[#e5ebe5] bg-white p-4 text-left shadow-[0_2px_8px_rgba(27,52,40,0.025)] transition hover:border-[#bcd5c3] hover:shadow-[0_6px_18px_rgba(27,52,40,0.07)] focus-visible:outline-2 focus-visible:outline-[#176748]">
                <span className="flex h-11 w-11 shrink-0 items-center justify-center rounded-xl bg-[#e6f4ee] text-[#08734b]"><Icon size={22} /></span>
                <span className="min-w-0"><span className="block text-xs text-[#6b7d72]">{label}</span><span className="mt-1 block font-heading text-base leading-tight font-bold tracking-[-0.03em] text-[#172d21]">{value}</span><span className="mt-1.5 block text-[11px] leading-4 text-[#7d8d83]">{detail}</span></span>
            </button>)}</div>
            <div className="mt-5 grid gap-5 lg:grid-cols-2">
                <DetailGroup title="Kontak" items={[['Email', employee.email], ['Telepon', employee.phone]]} />
                <DetailGroup title="Kepegawaian" items={[['Tanggal bergabung', employee.join_date && formatDate(employee.join_date)], ['Departemen', employee.department], ['Jabatan', employee.position], ['Lokasi kerja utama', employee.primary_location]]} />
            </div>
        </TabPanel>
        <TabPanel id="akun" active={active}><EmployeeAccount account={account} email={employee.email} /></TabPanel>
        <TabPanel id="berkas" active={active}><EmployeeFiles files={files} /></TabPanel>
        {payroll && <TabPanel id="gaji" active={active}><EmployeePayroll payroll={payroll} /></TabPanel>}
        <TabPanel id="cuti" active={active}><EmployeeLeave leave={leave} /></TabPanel>
        <TabPanel id="lokasi" active={active}><EmployeeLocations assignments={props.assignments} locations={props.locations} canAssign={props.canAssign} isLocalEnvironment={props.isLocalEnvironment} assignUrl={props.assignUrl} employeeStatus={employee.status} /></TabPanel>
    </PortalLayout>;
}

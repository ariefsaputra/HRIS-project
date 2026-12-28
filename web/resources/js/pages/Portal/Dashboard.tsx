import { Link } from '@inertiajs/react';
import { AirplaneTiltIcon } from '@phosphor-icons/react/AirplaneTilt';
import { CalendarCheckIcon } from '@phosphor-icons/react/CalendarCheck';
import { ClockIcon } from '@phosphor-icons/react/Clock';
import { UsersThreeIcon } from '@phosphor-icons/react/UsersThree';
import { Area, AreaChart, CartesianGrid, Cell, Pie, PieChart, ResponsiveContainer, Tooltip, XAxis, YAxis } from 'recharts';
import { formatDate } from '../../PortalApprovals';
import { primaryClass } from '../../PortalForm';
import PortalLayout, { panelClass, type PortalPageProps } from '../../PortalLayout';
import { ProgressBar, StatusBadge } from '../../PortalPreview';

type DashboardSummary = {
    active_employees: number;
    present_today: number;
    attendance_percentage: number;
    active_leave: number;
    pending_overtime: number;
};

type DashboardActivity = {
    today: { on_time: number; late: number; not_clocked_in: number };
    trend: { date: string; present: number }[];
    requests: { id: string; kind: 'leave' | 'overtime' | 'attendance'; title: string | null; employee_name: string; status: string }[];
    agenda: { id: string; kind: 'holiday' | 'leave'; title: string; date: string }[];
};

const requestKinds = {
    leave: { title: 'Cuti', icon: AirplaneTiltIcon },
    overtime: { title: 'Lembur', icon: ClockIcon },
    attendance: { title: 'Koreksi Absensi', icon: CalendarCheckIcon },
} as const;

const requestStatuses: Record<string, { label: string; tone: 'green' | 'amber' | 'red' | 'neutral' }> = {
    pending: { label: 'Menunggu', tone: 'amber' },
    approved: { label: 'Disetujui', tone: 'green' },
    rejected: { label: 'Ditolak', tone: 'red' },
    cancelled: { label: 'Dibatalkan', tone: 'neutral' },
    superseded: { label: 'Dikoreksi langsung', tone: 'neutral' },
};

const weekday = new Intl.DateTimeFormat('id-ID', { weekday: 'short', day: 'numeric', timeZone: 'UTC' });

type IncompleteSetup = { id: string; name: string; percentage: number; missing: number; url: string };

export default function Dashboard(props: PortalPageProps & { dashboard: DashboardSummary; activity: DashboardActivity; incompleteSetups: IncompleteSetup[] }) {
    const { name, navigation, dashboard, activity } = props;
    const attendance = [
        { name: 'Tepat waktu', value: activity.today.on_time, color: '#08794f' },
        { name: 'Terlambat', value: activity.today.late, color: '#f5c45c' },
        { name: 'Belum absen', value: activity.today.not_clocked_in, color: '#d5ddd6' },
    ];
    const total = attendance.reduce((sum, item) => sum + item.value, 0);
    const trend = activity.trend.map((item) => ({ day: weekday.format(new Date(`${item.date}T00:00:00Z`)), value: item.present }));
    const today = new Intl.DateTimeFormat('id-ID', { weekday: 'long', day: 'numeric', month: 'long', year: 'numeric' }).format(new Date());
    const statistics = [
        { label: 'Total Karyawan', value: String(dashboard.active_employees), detail: `${dashboard.active_employees} karyawan aktif`, icon: UsersThreeIcon, tint: 'bg-[#e6f4ee] text-[#08734b]', card: 'from-[#f6fcf9] to-white', destination: 'employees' },
        { label: 'Hadir Hari Ini', value: String(dashboard.present_today), detail: `${dashboard.attendance_percentage.toLocaleString('id-ID')}% dari total karyawan`, icon: CalendarCheckIcon, tint: 'bg-[#e8f6e8] text-[#25834a]', card: 'from-[#f7fcf5] to-white', destination: 'attendance' },
        { label: 'Cuti Aktif', value: String(dashboard.active_leave), detail: `${dashboard.active_leave} karyawan cuti`, icon: AirplaneTiltIcon, tint: 'bg-[#fff4dc] text-[#a66b09]', card: 'from-[#fffbf3] to-white', destination: 'leave' },
        { label: 'Lembur Pending', value: String(dashboard.pending_overtime), detail: 'Perlu persetujuan', icon: ClockIcon, tint: 'bg-[#f0eafa] text-[#7051a6]', card: 'from-[#faf8fe] to-white', destination: 'overtime' },
    ] as const;

    return (
        <PortalLayout {...props} active="dashboard" title="Dashboard">
                        <div className="flex flex-wrap items-end justify-between gap-4">
                            <div>
                                <p className="mb-2 text-xs font-bold tracking-[0.12em] text-[#6b9b7c] uppercase">Ringkasan aktivitas</p>
                                <h1 className="font-heading text-2xl font-bold tracking-[-0.045em] text-[#142b20] sm:text-[30px]">Selamat datang, {name} <span aria-hidden="true">👋</span></h1>
                                <p className="mt-2 text-sm leading-6 text-[#829189]">Pantau aktivitas tim dan operasional karyawan dalam satu tempat.</p>
                            </div>
                            <div className="flex items-center gap-2 rounded-xl border border-[#e5ebe5] bg-white px-4 py-2.5 text-xs font-semibold text-[#52675a]"><CalendarCheckIcon size={17} className="text-[#438063]" /><time>{today}</time></div>
                        </div>

                        {props.incompleteSetups.map((setup) => (
                            <section key={setup.id} aria-label={`Kelengkapan data ${setup.name}`} className="mt-5 flex flex-wrap items-center gap-x-6 gap-y-4 rounded-2xl border border-[#eadfbb] bg-[#fffbef] p-5">
                                <p className="font-heading text-[30px] leading-none font-bold tracking-[-0.05em] text-[#145b3e]">{setup.percentage}%</p>
                                <div className="min-w-[220px] flex-1"><h2 className="text-sm font-bold text-[#34473b]">Data {setup.name} belum lengkap</h2><p className="mt-1 mb-3 text-xs text-[#856d35]">{setup.missing} data wajib masih harus diisi.</p><ProgressBar value={setup.percentage} label={`Kelengkapan data ${setup.name}`} /></div>
                                <Link href={setup.url} className={primaryClass}>Lengkapi data</Link>
                            </section>
                        ))}

                        <div className="mt-5 grid gap-4 sm:grid-cols-2 xl:grid-cols-4">
                            {statistics.map(({ label, value, detail, icon: Icon, tint, card, destination }) => (
                                <Link key={label} href={navigation[destination]} aria-label={`Buka halaman ${label}`} className={`group rounded-2xl border border-[#e5ebe5] bg-gradient-to-br p-4 shadow-[0_2px_8px_rgba(27,52,40,0.025)] transition hover:-translate-y-0.5 hover:border-[#bcd1c1] hover:shadow-[0_6px_18px_rgba(27,52,40,0.08)] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#176748] ${card}`}>
                                    <div className="flex items-start gap-3.5">
                                        <span className={`flex h-11 w-11 shrink-0 items-center justify-center rounded-xl ${tint}`}><Icon size={23} weight="duotone" /></span>
                                        <div className="min-w-0"><h2 className="text-xs font-semibold text-[#52645a]">{label}</h2><p className="mt-1.5 font-heading text-[27px] leading-none font-bold tracking-[-0.05em] text-[#172d21]">{value}</p><p className="mt-2 text-[11px] leading-4 text-[#8a9990]">{detail}</p></div>
                                    </div>
                                </Link>
                            ))}
                        </div>

                        <div className="mt-4 grid gap-4 xl:grid-cols-2">
                            <section className={panelClass}>
                                <h2 className="font-heading text-base font-bold tracking-[-0.03em]">Kehadiran Hari Ini</h2><p className="mt-1 text-xs text-[#9aa79e]">Belum absen termasuk karyawan yang libur atau cuti</p>
                                <div className="mt-5 flex flex-wrap items-center justify-center gap-4 sm:justify-around">
                                    <div className="relative h-[154px] w-[154px]" aria-hidden="true">
                                        <ResponsiveContainer width="100%" height="100%"><PieChart><Pie data={attendance} dataKey="value" innerRadius={52} outerRadius={72} stroke="none" startAngle={90} endAngle={-270}>{attendance.map((item) => <Cell key={item.name} fill={item.color} />)}</Pie></PieChart></ResponsiveContainer>
                                        <div className="pointer-events-none absolute inset-0 flex flex-col items-center justify-center"><span className="font-heading text-xl font-bold tracking-[-0.05em]">{activity.today.on_time + activity.today.late}</span><span className="mt-1 text-[11px] text-[#8b9b90]">dari {total} hadir</span></div>
                                    </div>
                                    <ul className="w-full max-w-[230px] space-y-4">{attendance.map((item) => <li key={item.name} className="flex items-center gap-2.5 text-xs"><span className="h-2.5 w-2.5 rounded-full" style={{ backgroundColor: item.color }} /><span className="flex-1 text-[#728177]">{item.name}</span><span className="font-bold text-[#2c3c31]">{item.value}</span></li>)}</ul>
                                </div>
                            </section>

                            <section className={panelClass}>
                                <h2 className="font-heading text-base font-bold tracking-[-0.03em]">Tren Kehadiran</h2><p className="mt-1 text-xs text-[#9aa79e]">Jumlah karyawan hadir, 7 hari terakhir</p>
                                <div className="mt-6 h-[160px] w-full" role="img" aria-label={`Jumlah hadir per hari: ${trend.map((item) => `${item.day} ${item.value}`).join(', ')}`}>
                                    <ResponsiveContainer width="100%" height="100%"><AreaChart data={trend} margin={{ top: 5, right: 8, left: -25, bottom: 0 }}><defs><linearGradient id="attendance-gradient" x1="0" y1="0" x2="0" y2="1"><stop offset="0%" stopColor="#0d8051" stopOpacity={0.22} /><stop offset="100%" stopColor="#0d8051" stopOpacity={0.01} /></linearGradient></defs><CartesianGrid vertical={false} stroke="#edf1ed" /><XAxis dataKey="day" tickLine={false} axisLine={false} tick={{ fontSize: 10, fill: '#8b9a90' }} tickMargin={10} /><YAxis allowDecimals={false} domain={[0, 'auto']} tickLine={false} axisLine={false} tick={{ fontSize: 10, fill: '#a2aea5' }} /><Tooltip formatter={(value) => [`${value} karyawan`, 'Hadir']} /><Area type="linear" dataKey="value" stroke="#08794f" strokeWidth={2} fill="url(#attendance-gradient)" dot={{ r: 3, fill: '#fff', strokeWidth: 2 }} activeDot={{ r: 4 }} /></AreaChart></ResponsiveContainer>
                                </div>
                            </section>

                            <section className={panelClass}>
                                <h2 className="font-heading text-base font-bold tracking-[-0.03em]">Pengajuan Terbaru</h2><p className="mt-1 text-xs text-[#9aa79e]">Cuti, lembur, dan koreksi absensi</p>
                                <ul className="mt-4 divide-y divide-[#f0f3ef]">{activity.requests.map((item) => {
                                    const { title, icon: Icon } = requestKinds[item.kind];
                                    const status = requestStatuses[item.status];
                                    return <li key={item.id}><Link href={navigation[item.kind]} className="flex items-center gap-3 py-3"><span className="flex h-9 w-9 shrink-0 items-center justify-center rounded-xl bg-[#f5f7f4] text-[#60766a]"><Icon size={18} /></span><div className="min-w-0 flex-1"><p className="truncate text-xs font-bold text-[#34473b]">{item.title ?? title}</p><p className="mt-1 truncate text-[11px] text-[#9aa79e]">{item.employee_name}</p></div><StatusBadge tone={status?.tone ?? 'neutral'}>{status?.label ?? item.status}</StatusBadge></Link></li>;
                                })}{activity.requests.length === 0 && <li className="py-6 text-center text-xs text-[#8a9990]">Belum ada pengajuan.</li>}</ul>
                            </section>

                            <section className={panelClass}>
                                <h2 className="font-heading text-base font-bold tracking-[-0.03em]">Agenda</h2><p className="mt-1 text-xs text-[#9aa79e]">Hari libur dan cuti dalam 30 hari ke depan</p>
                                <ul className="mt-4 divide-y divide-[#f0f3ef]">{activity.agenda.map((item) => {
                                    const Icon = item.kind === 'holiday' ? CalendarCheckIcon : AirplaneTiltIcon;
                                    return <li key={item.id} className="flex items-center gap-3 py-3"><span className="flex h-9 w-9 shrink-0 items-center justify-center rounded-xl bg-[#edf7ed] text-[#40835b]"><Icon size={18} /></span><div className="min-w-0 flex-1"><p className="truncate text-xs font-bold text-[#34473b]">{item.title}</p><p className="mt-1 text-[11px] text-[#9aa79e]">{item.kind === 'holiday' ? 'Hari libur' : 'Mulai cuti'}</p></div><time dateTime={item.date} className="text-[11px] whitespace-nowrap text-[#718379]">{formatDate(item.date)}</time></li>;
                                })}{activity.agenda.length === 0 && <li className="py-6 text-center text-xs text-[#8a9990]">Tidak ada agenda dalam 30 hari ke depan.</li>}</ul>
                            </section>
                        </div>
        </PortalLayout>
    );
}

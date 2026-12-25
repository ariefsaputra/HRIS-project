import { Link } from '@inertiajs/react';
import PortalApprovals, { formatDate, formatDateTime, type ApprovalPageProps, type ApprovalRow } from '../../PortalApprovals';
import PortalLayout from '../../PortalLayout';
import { PageHeading } from '../../PortalPreview';

type CorrectionRow = ApprovalRow & {
    work_date: string;
    timezone: string;
    clocked_in_at: string | null;
    proposed_clocked_out_at: string;
};

export default function AttendanceCorrections(props: ApprovalPageProps<CorrectionRow> & { pageUrl: string }) {
    const clockIn = (row: CorrectionRow) => row.clocked_in_at ? formatDateTime(row.clocked_in_at, row.timezone) : '—';
    const clockOut = (row: CorrectionRow) => formatDateTime(row.proposed_clocked_out_at, row.timezone);

    return <PortalLayout {...props} active="attendance" title="Koreksi Absensi">
        <PageHeading eyebrow="Kehadiran tim" title="Koreksi Absensi" description="Putuskan jam pulang yang diajukan karyawan karena lupa absen." />
        <Link href={props.selectedTenantId ? `${props.navigation.attendance}?tenant=${props.selectedTenantId}` : props.navigation.attendance} className="mt-3 inline-block text-xs font-semibold text-[#28744d]">← Kembali ke catatan absensi</Link>
        <PortalApprovals
            page={props}
            url={props.pageUrl}
            title="Daftar Pengajuan"
            noun="koreksi absensi"
            columns={['Tanggal kerja', 'Masuk', 'Pulang diajukan']}
            cells={(row) => [formatDate(row.work_date), clockIn(row), clockOut(row)]}
            summary={(row) => `${formatDate(row.work_date)} · Masuk ${clockIn(row)} · Pulang diajukan ${clockOut(row)}`}
        />
    </PortalLayout>;
}

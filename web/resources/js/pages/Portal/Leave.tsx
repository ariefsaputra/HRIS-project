import { Link } from '@inertiajs/react';
import PortalApprovals, { formatDate, type ApprovalPageProps, type ApprovalRow } from '../../PortalApprovals';
import PortalLayout from '../../PortalLayout';
import { PageHeading } from '../../PortalPreview';

type LeaveRow = ApprovalRow & {
    type: string;
    start_date: string;
    end_date: string;
    days: number;
};

function dateRange(row: LeaveRow) {
    return row.start_date === row.end_date ? formatDate(row.start_date) : `${formatDate(row.start_date)} – ${formatDate(row.end_date)}`;
}

export default function Leave(props: ApprovalPageProps<LeaveRow> & { settingsUrl: string | null }) {
    return <PortalLayout {...props} active="leave" title="Cuti & Perizinan">
        <PageHeading eyebrow="Pengelolaan waktu" title="Cuti & Perizinan" description="Lihat dan putuskan pengajuan cuti karyawan." />
        {props.settingsUrl && <Link href={props.settingsUrl} className="mt-3 inline-block text-xs font-semibold text-[#28744d]">Atur jenis cuti, persetujuan, dan hari libur</Link>}
        <PortalApprovals
            page={props}
            url={props.navigation.leave}
            title="Daftar Pengajuan"
            noun="cuti"
            columns={['Jenis', 'Tanggal', 'Durasi']}
            cells={(row) => [row.type, dateRange(row), `${row.days} hari kalender`]}
            summary={(row) => `${row.type} · ${dateRange(row)} · ${row.days} hari kalender`}
        />
    </PortalLayout>;
}

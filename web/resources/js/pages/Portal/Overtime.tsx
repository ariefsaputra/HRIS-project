import PortalApprovals, { type ApprovalPageProps, type ApprovalRow } from '../../PortalApprovals';
import { WorkflowEditor } from '../../PortalForm';
import PortalLayout from '../../PortalLayout';
import { PageHeading } from '../../PortalPreview';

type OvertimeRow = ApprovalRow & {
    source: 'employee' | 'owner';
    start_at: string;
    end_at: string;
};

type Props = ApprovalPageProps<OvertimeRow> & {
    timezone: string;
    workflow: { owners: { id: number; name: string }[]; approvers: number[]; url: string } | null;
};

function duration(row: OvertimeRow) {
    const minutes = Math.round((Date.parse(row.end_at) - Date.parse(row.start_at)) / 60000);
    return [minutes >= 60 && `${Math.floor(minutes / 60)} jam`, minutes % 60 > 0 && `${minutes % 60} menit`].filter(Boolean).join(' ');
}

export default function Overtime(props: Props) {
    const { timezone } = props;
    const date = new Intl.DateTimeFormat('id-ID', { day: 'numeric', month: 'short', year: 'numeric', timeZone: timezone });
    const time = new Intl.DateTimeFormat('id-ID', { hour: '2-digit', minute: '2-digit', timeZone: timezone });

    function period(row: OvertimeRow) {
        const start = new Date(row.start_at);
        const end = new Date(row.end_at);
        const sameDay = date.format(start) === date.format(end);
        return { date: sameDay ? date.format(start) : `${date.format(start)} – ${date.format(end)}`, time: `${time.format(start)}–${time.format(end)}` };
    }

    return <PortalLayout {...props} active="overtime" title="Lembur">
        <PageHeading eyebrow="Waktu kerja" title="Lembur" description={`Lihat dan putuskan rencana lembur karyawan. Jam ditampilkan dalam zona waktu ${timezone}.`} />
        <PortalApprovals
            page={props}
            url={props.navigation.overtime}
            title="Daftar Lembur"
            noun="lembur"
            columns={['Tanggal', 'Waktu', 'Durasi']}
            cells={(row) => [<>{period(row).date}{row.source === 'owner' && <p className="mt-1 text-[11px] text-[#9aa79e]">Ditugaskan owner</p>}</>, period(row).time, duration(row)]}
            summary={(row) => `${period(row).date} · ${period(row).time} · ${duration(row)}`}
        />
        {props.workflow && <WorkflowEditor key={props.workflow.url} {...props.workflow} emptyText="Belum ada pemberi persetujuan. Karyawan belum bisa mengajukan lembur." />}
    </PortalLayout>;
}

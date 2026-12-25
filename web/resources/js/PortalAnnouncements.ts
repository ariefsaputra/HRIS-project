export type AnnouncementType = 'announcement' | 'reminder' | 'meeting' | 'visit' | 'other';

export type AnnouncementRow = {
    id: string;
    type: AnnouncementType;
    title: string;
    location: string | null;
    audience: 'all' | 'selected';
    starts_at: string | null;
    ends_at: string | null;
    sender_name: string | null;
    recipient_count: number;
    read_count: number;
    cancelled: boolean;
    created_at: string;
    show_url: string;
};

export const announcementTypes: Record<AnnouncementType, string> = {
    announcement: 'Pengumuman',
    reminder: 'Pengingat',
    meeting: 'Meeting',
    visit: 'Kunjungan',
    other: 'Lainnya',
};

export function audienceLabel(row: AnnouncementRow) {
    return row.audience === 'all' ? `Semua karyawan (${row.recipient_count})` : `${row.recipient_count} karyawan`;
}

export function schedule(row: AnnouncementRow, timeZone: string) {
    if (!row.starts_at) return null;
    const format = new Intl.DateTimeFormat('id-ID', { weekday: 'short', day: 'numeric', month: 'short', year: 'numeric', hour: '2-digit', minute: '2-digit', timeZone });
    const start = new Date(row.starts_at);
    return row.ends_at ? format.formatRange(start, new Date(row.ends_at)) : format.format(start);
}

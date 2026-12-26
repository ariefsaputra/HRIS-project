import '../../core/utils/report_period.dart';
import '../announcements/announcement_text.dart';
import 'data/notification_repository.dart';

String notificationText(AppNotification item) {
  final details = item.details;
  final date = DateTime.tryParse('${details['work_date']}');
  final day = date == null ? '' : ' ${formatReportDate(date)}';
  final approved = details['status'] == 'approved';
  return switch (item.eventType) {
    'leave_approval_needed' => 'Pengajuan cuti menunggu keputusan Anda.',
    'leave_decided' =>
      approved
          ? 'Pengajuan cuti Anda disetujui.'
          : 'Pengajuan cuti Anda ditolak.',
    'overtime_approval_needed' => 'Pengajuan lembur menunggu keputusan Anda.',
    'overtime_decided' =>
      approved
          ? 'Pengajuan lembur Anda disetujui.'
          : 'Pengajuan lembur Anda ditolak.',
    'attendance_correction_requested' =>
      'Ada pengajuan koreksi absensi$day. Putuskan di portal web.',
    'attendance_correction_decided' =>
      'Koreksi absensi$day ${approved ? 'disetujui' : 'ditolak'}.',
    'payslip_published' => switch (DateTime.tryParse(
      '${details['period']}-01',
    )) {
      final DateTime period => 'Slip gaji ${formatMonth(period)} sudah terbit.',
      null => 'Slip gaji baru sudah terbit.',
    },
    'announcement_published' =>
      '${announcementTypeLabel('${details['type']}')}: ${details['title']}',
    'announcement_reminder' => switch (DateTime.tryParse(
      '${details['starts_at']}',
    )) {
      final DateTime start =>
        'Pengingat: ${details['title']}, ${formatDateTime(start.toLocal())}',
      null => 'Pengingat: ${details['title']}',
    },
    'announcement_cancelled' => 'Dibatalkan: ${details['title']}',
    _ => 'Ada pemberitahuan baru.',
  };
}

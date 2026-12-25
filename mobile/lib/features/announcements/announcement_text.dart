import 'package:absensi/core/theme/app_icons.dart';
import 'package:flutter/widgets.dart';

import '../../core/utils/report_period.dart';

String announcementTypeLabel(String type) => switch (type) {
  'reminder' => 'Pengingat',
  'meeting' => 'Meeting',
  'visit' => 'Kunjungan',
  'other' => 'Informasi',
  _ => 'Pengumuman',
};

IconData announcementIcon(String type) => switch (type) {
  'reminder' => AppIcons.notificationsNoneRounded,
  'meeting' => AppIcons.groupsRounded,
  'visit' => AppIcons.locationOnOutlined,
  _ => AppIcons.campaignOutlined,
};

String formatDateTime(DateTime time) =>
    '${formatReportDate(time)} ${_clock(time)}';

/// Misalnya `05/01/2027 09.00–10.30`.
String formatEventTime(DateTime start, DateTime? end) {
  if (end == null) return formatDateTime(start);
  final sameDay =
      start.year == end.year &&
      start.month == end.month &&
      start.day == end.day;
  return '${formatDateTime(start)}–'
      '${sameDay ? _clock(end) : formatDateTime(end)}';
}

String _clock(DateTime time) =>
    '${time.hour.toString().padLeft(2, '0')}.'
    '${time.minute.toString().padLeft(2, '0')}';

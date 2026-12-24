import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../dashboard/data/employee_dashboard_repository.dart';

class AttendancePunchInfo extends StatelessWidget {
  final EmployeeAttendanceToday today;

  const AttendancePunchInfo({super.key, required this.today});

  @override
  Widget build(BuildContext context) {
    if (today.clockedInAt == null && today.clockedOutAt == null) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 12),
        const Text(
          'Absensi tercatat',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
        const Text(
          'Waktu perangkat (berdasarkan catatan server)',
          style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
        ),
        if (today.clockedInAt != null)
          Text('Masuk: ${attendanceLocalTime(today.clockedInAt!)}'),
        if (today.clockedOutAt != null)
          Text('Pulang: ${attendanceLocalTime(today.clockedOutAt!)}'),
      ],
    );
  }
}

/// Waktu server (UTC) dalam zona waktu perangkat.
String attendanceLocalTime(String value) {
  if (!RegExp(
    r'^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d+)?Z$',
  ).hasMatch(value)) {
    return 'Waktu dari server tidak valid';
  }
  final parsed = DateTime.tryParse(value);
  if (parsed == null) return 'Waktu dari server tidak valid';
  final local = parsed.toLocal();
  String twoDigits(int number) => number.toString().padLeft(2, '0');
  return '${twoDigits(local.day)}-${twoDigits(local.month)}-${local.year} '
      '${twoDigits(local.hour)}:${twoDigits(local.minute)}:${twoDigits(local.second)}';
}

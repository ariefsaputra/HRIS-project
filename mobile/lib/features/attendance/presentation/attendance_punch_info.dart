import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../dashboard/data/employee_dashboard_repository.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/reveal.dart';

class AttendancePunchInfo extends StatelessWidget {
  final EmployeeAttendanceToday today;

  const AttendancePunchInfo({super.key, required this.today});

  @override
  Widget build(BuildContext context) {
    if (today.clockedInAt == null && today.clockedOutAt == null) {
      return const SizedBox.shrink();
    }

    final punches = [
      if (today.clockedInAt case final time?) ('Masuk', time),
      if (today.clockedOutAt case final time?) ('Pulang', time),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 14),
        const Text('Absensi tercatat', style: AppTypography.cardTitle),
        const Text(
          'Waktu perangkat (berdasarkan catatan server)',
          style: AppTypography.caption,
        ),
        const SizedBox(height: 12),
        for (final (index, (label, time)) in punches.indexed)
          _Punch(
            label: label,
            time: attendanceLocalTime(time),
            index: index,
            last: index == punches.length - 1,
          ),
      ],
    );
  }
}

/// Satu titik pada garis waktu; garis penghubungnya tergambar ke bawah.
class _Punch extends StatelessWidget {
  final String label;
  final String time;
  final int index;
  final bool last;

  const _Punch({
    required this.label,
    required this.time,
    required this.index,
    required this.last,
  });

  @override
  Widget build(BuildContext context) => Reveal(
    index: index * 3,
    offset: 6,
    child: Stack(
      children: [
        if (!last)
          Positioned(
            left: 4,
            top: 12,
            bottom: 0,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: AppMotion.reduced(context)
                  ? Duration.zero
                  : AppMotion.draw,
              curve: AppMotion.move,
              builder: (context, value, child) => FractionallySizedBox(
                alignment: Alignment.topCenter,
                heightFactor: value,
                child: child,
              ),
              child: const SizedBox(
                width: 2,
                child: ColoredBox(color: AppColors.gold),
              ),
            ),
          ),
        Positioned(
          left: 0,
          top: 6,
          child: Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: index == 0 ? AppColors.primaryLight : AppColors.gold,
              shape: BoxShape.circle,
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.only(left: 22, bottom: last ? 0 : 12),
          child: LabeledText(label, time),
        ),
      ],
    ),
  );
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

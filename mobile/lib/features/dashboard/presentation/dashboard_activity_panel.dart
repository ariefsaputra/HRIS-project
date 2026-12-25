import 'package:absensi/core/theme/app_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/report_period.dart';
import '../../../core/widgets/load_failure.dart';
import '../data/dashboard_repository.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_loading.dart';

/// Kehadiran hari ini, pengajuan terbaru, dan agenda 30 hari ke depan.
class DashboardActivityPanel extends StatefulWidget {
  final String tenantId;
  final DashboardRepository repository;

  const DashboardActivityPanel({
    super.key,
    required this.tenantId,
    required this.repository,
  });

  @override
  State<DashboardActivityPanel> createState() => DashboardActivityPanelState();
}

class DashboardActivityPanelState extends State<DashboardActivityPanel> {
  late Future<DashboardActivity> _activity;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant DashboardActivityPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tenantId != widget.tenantId ||
        oldWidget.repository != widget.repository) {
      _load();
    }
  }

  void _load() {
    _activity = widget.repository.activity(widget.tenantId);
    // Kesalahan ditampilkan FutureBuilder, termasuk bila datang lebih dulu.
    _activity.ignore();
  }

  Future<void> refresh() async {
    setState(_load);
    try {
      await _activity;
    } catch (_) {
      // Sudah ditampilkan di panel.
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<DashboardActivity>(
      future: _activity,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: AppSkeleton(rows: 4, bare: true),
          );
        }
        if (snapshot.hasError) {
          return Padding(
            padding: const EdgeInsets.all(16),
            child: LoadFailure(
              message: 'Aktivitas tidak dapat dimuat.',
              onRetry: () => setState(_load),
            ),
          );
        }
        final activity = snapshot.requireData;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _title('Kehadiran hari ini'),
            _AttendanceBar(activity),
            const SizedBox(height: 10),
            Text(
              '${activity.onTime} tepat waktu · ${activity.late} terlambat · '
              '${activity.notClockedIn} belum absen',
            ),
            _title('Pengajuan terbaru'),
            if (activity.requests.isEmpty)
              _empty('Belum ada pengajuan.')
            else
              for (final request in activity.requests)
                _row(
                  icon: switch (request.kind) {
                    'leave' => AppIcons.flightRounded,
                    'overtime' => AppIcons.accessTimeRounded,
                    _ => AppIcons.editNoteRounded,
                  },
                  title: request.employeeName,
                  detail:
                      '${_requestLabel(request)} · '
                      '${_statusLabel(request.status)} · '
                      '${formatReportDate(request.submittedAt)}',
                ),
            _title('Agenda 30 hari ke depan'),
            if (activity.agenda.isEmpty)
              _empty('Belum ada agenda.')
            else
              for (final item in activity.agenda)
                _row(
                  icon: item.isHoliday
                      ? AppIcons.calendarTodayOutlined
                      : AppIcons.flightRounded,
                  title: item.title,
                  detail:
                      '${item.isHoliday ? 'Hari libur' : 'Mulai cuti'} · '
                      '${formatReportDate(item.date)}',
                ),
          ],
        );
      },
    );
  }

  Widget _title(String text) => Padding(
    padding: const EdgeInsets.only(top: 14, bottom: 6),
    child: Text(text, style: AppTypography.cardTitle),
  );

  Widget _empty(String text) =>
      Text(text, style: const TextStyle(color: AppColors.textSecondary));

  Widget _row({
    required IconData icon,
    required String title,
    required String detail,
  }) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        IconTile(icon, size: 36),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
              Text(
                detail,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// Bagian tepat waktu, terlambat, dan belum absen. Angkanya ada pada teks di
/// bawahnya, jadi batang ini tidak dibacakan pembaca layar.
class _AttendanceBar extends StatelessWidget {
  static const _onTime = Color(0xFF16845B);
  static const _late = Color(0xFFC98A1B);
  static const _notClockedIn = Color(0xFFD5DAD6);

  final DashboardActivity activity;

  const _AttendanceBar(this.activity);

  @override
  Widget build(BuildContext context) {
    final parts = [
      ('Tepat waktu', activity.onTime, _onTime),
      ('Terlambat', activity.late, _late),
      ('Belum absen', activity.notClockedIn, _notClockedIn),
    ];
    final visible = parts.where((part) => part.$2 > 0).toList();
    if (visible.isEmpty) return const SizedBox.shrink();
    return ExcludeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 4),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: AppMotion.reduced(context)
                ? Duration.zero
                : AppMotion.draw,
            curve: AppMotion.enter,
            builder: (context, value, child) => ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: Align(
                alignment: Alignment.centerLeft,
                widthFactor: value,
                child: child,
              ),
            ),
            child: Row(
              spacing: 2,
              children: [
                for (final (_, count, color) in visible)
                  Expanded(
                    flex: count,
                    child: Container(height: 12, color: color),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 14,
            runSpacing: 4,
            children: [
              for (final (label, _, color) in parts)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(label, style: AppTypography.caption),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }
}

String _requestLabel(DashboardRequest request) => switch (request.kind) {
  'leave' => request.title ?? 'Cuti',
  'overtime' => 'Lembur',
  _ => 'Koreksi absensi',
};

String _statusLabel(String status) => switch (status) {
  'pending' => 'Menunggu',
  'approved' => 'Disetujui',
  'rejected' => 'Ditolak',
  'cancelled' => 'Dibatalkan',
  _ => status,
};

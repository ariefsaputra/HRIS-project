import 'package:absensi/core/theme/app_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/report_period.dart';
import '../../../core/widgets/load_failure.dart';
import '../data/dashboard_repository.dart';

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
            padding: EdgeInsets.all(16),
            child: Center(child: CircularProgressIndicator()),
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
    child: Text(text, style: const TextStyle(fontWeight: FontWeight.w700)),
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
        Icon(icon, size: 20, color: AppColors.primary),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title),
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

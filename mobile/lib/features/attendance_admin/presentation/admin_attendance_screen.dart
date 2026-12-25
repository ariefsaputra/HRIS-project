import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:absensi/core/theme/app_icons.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/wave_header.dart';
import '../../../core/utils/report_period.dart';
import '../../tenant/models/tenant_model.dart';
import '../data/admin_attendance_repository.dart';
import '../../../core/widgets/app_badge.dart';
import '../../attendance/presentation/attendance_today_text.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_loading.dart';
import '../../../core/widgets/initial_avatar.dart';
import '../../../core/widgets/load_failure.dart';
import '../../../core/widgets/page_parts.dart';
import '../../../core/widgets/reveal.dart';

class AdminAttendanceScreen extends StatelessWidget {
  final TenantModel tenant;
  final AdminAttendanceRepository repository;

  const AdminAttendanceScreen({
    super.key,
    required this.tenant,
    required this.repository,
  });

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.background,
      child: SingleChildScrollView(
        child: Column(
          children: [
            const WaveHeader(
              child: WaveHeaderText(
                title: 'Absensi',
                subtitle: 'Pantau kehadiran karyawan perusahaan Anda.',
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 28, 20, 32),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _AttendanceResults(
                        tenant: tenant,
                        repository: repository,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AttendanceResults extends StatefulWidget {
  final TenantModel tenant;
  final AdminAttendanceRepository repository;

  const _AttendanceResults({required this.tenant, required this.repository});

  @override
  State<_AttendanceResults> createState() => _AttendanceResultsState();
}

class _AttendanceResultsState extends State<_AttendanceResults> {
  DateTime? _date;
  AdminAttendancePage? _result;
  AdminAttendanceSummary? _summary;
  String? _error;
  bool _loading = false;
  int _requestId = 0;
  int _page = 1;

  @override
  void didUpdateWidget(covariant _AttendanceResults oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tenant.id != widget.tenant.id ||
        oldWidget.repository != widget.repository) {
      _requestId++;
      _date = null;
      _result = null;
      _summary = null;
      _error = null;
      _loading = false;
    }
  }

  @override
  void dispose() {
    _requestId++;
    super.dispose();
  }

  Future<void> _selectDate() async {
    final tenantId = widget.tenant.id;
    final date = await showDatePicker(
      context: context,
      firstDate: DateTime(1000),
      lastDate: DateTime(9999, 12, 31),
      initialDate: _date,
    );
    if (!mounted || date == null || widget.tenant.id != tenantId) return;
    setState(() => _date = date);
    await _load(1);
  }

  Future<void> _load(int page) async {
    final date = _date;
    if (date == null) return;
    final requestId = ++_requestId;
    final tenantId = widget.tenant.id;
    setState(() {
      _page = page;
      _loading = true;
      _result = null;
      _summary = null;
      _error = null;
    });
    try {
      final result = await widget.repository.records(
        tenantId: tenantId,
        date: date,
        page: page,
      );
      if (!mounted || requestId != _requestId) return;
      final summary = await widget.repository.summary(
        tenantId: tenantId,
        date: date,
      );
      if (mounted && requestId == _requestId) {
        setState(() {
          _result = result;
          _summary = summary;
        });
      }
    } on DioException catch (error) {
      if (mounted && requestId == _requestId) {
        setState(() {
          _error = switch (error.response?.statusCode) {
            401 => 'Sesi tidak berlaku. Silakan masuk kembali.',
            403 => 'Anda tidak memiliki izin melihat absensi.',
            400 || 404 => 'Tenant tidak tersedia. Periksa kembali akses Anda.',
            422 => 'Tanggal absensi tidak valid.',
            429 => 'Terlalu banyak permintaan. Coba lagi nanti.',
            _ => 'Absensi gagal dimuat. Periksa koneksi dan coba lagi.',
          };
        });
      }
    } on FormatException {
      if (mounted && requestId == _requestId) {
        setState(() => _error = 'Respons absensi tidak valid.');
      }
    } finally {
      if (mounted && requestId == _requestId) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final date = _date;
    final result = _result;
    final summary = _summary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle(
          'Daftar absensi',
          subtitle:
              'Hanya clock-in yang tercatat ditampilkan. Data kosong tidak menunjukkan ketidakhadiran.',
        ),
        const SizedBox(height: 14),
        OutlinedButton.icon(
          onPressed: _selectDate,
          icon: const Icon(AppIcons.dateRangeRounded),
          label: Text(
            date == null
                ? 'Pilih tanggal'
                : 'Tanggal ${formatReportDate(date)}',
          ),
        ),
        const SizedBox(height: 16),
        if (_loading)
          const AppSkeleton(rows: 4)
        else if (_error != null) ...[
          LoadFailure(message: _error!, onRetry: () => _load(_page)),
        ] else if (result != null) ...[
          if (summary != null)
            Reveal(
              child: Row(
                spacing: 12,
                children: [
                  Expanded(
                    child: _SummaryTile(
                      icon: AppIcons.eventAvailableRounded,
                      text: 'Clock-in tercatat: ${summary.recorded}',
                    ),
                  ),
                  Expanded(
                    child: _SummaryTile(
                      icon: AppIcons.accessTimeRounded,
                      text: 'Terlambat: ${summary.late}',
                      gold: true,
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 12),
          if (result.records.isEmpty)
            const EmptyState(
              'Tidak ada clock-in tercatat pada tanggal ini.',
              icon: AppIcons.eventNoteOutlined,
            )
          else
            for (final (index, record) in result.records.indexed)
              Reveal(
                key: ValueKey('${record.employeeNumber}:${record.workDate}'),
                index: index,
                child: _RecordCard(record),
              ),
          ListPager(
            summary: '${result.total} clock-in',
            page: result.page,
            lastPage: result.lastPage,
            onPage: _load,
            onReload: () => _load(1),
          ),
        ] else
          const EmptyState(
            'Pilih tanggal untuk memuat absensi.',
            icon: AppIcons.calendarMonthOutlined,
          ),
      ],
    );
  }
}

class _SummaryTile extends StatelessWidget {
  final IconData icon;
  final String text;
  final bool gold;

  const _SummaryTile({
    required this.icon,
    required this.text,
    this.gold = false,
  });

  @override
  Widget build(BuildContext context) => AppCard(
    padding: const EdgeInsets.all(12),
    child: Row(
      children: [
        if (gold) IconTile.gold(icon, size: 36) else IconTile(icon, size: 36),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
}

class _RecordCard extends StatelessWidget {
  final AdminAttendanceRecord record;

  const _RecordCard(this.record);

  @override
  Widget build(BuildContext context) => AppCard(
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.all(14),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InitialAvatar(record.employeeName),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(record.employeeName, style: AppTypography.cardTitle),
              const SizedBox(height: 2),
              Text(
                '${record.employeeNumber} · ${record.workDate}',
                style: AppTypography.caption,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  StatusBadge(
                    attendanceRecordStatus(record.status),
                    tone: attendanceRecordTone(record.status),
                  ),
                  StatusBadge(
                    switch (record.arrivalStatus) {
                      'on_time' => 'Tepat waktu',
                      'late' => 'Terlambat',
                      null => 'Status kedatangan tidak tersedia',
                      final other => other,
                    },
                    tone: switch (record.arrivalStatus) {
                      'on_time' => BadgeTone.positive,
                      'late' => BadgeTone.waiting,
                      _ => BadgeTone.neutral,
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

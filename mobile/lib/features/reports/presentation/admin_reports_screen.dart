import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:absensi/core/theme/app_icons.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/report_period.dart';
import '../../../core/widgets/wave_header.dart';
import '../../dashboard/data/dashboard_repository.dart';
import '../../tenant/models/tenant_model.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_loading.dart';
import '../../../core/widgets/load_failure.dart';
import '../../../core/widgets/page_parts.dart';
import '../../../core/widgets/reveal.dart';

class AdminReportsScreen extends StatelessWidget {
  final TenantModel tenant;
  final DashboardRepository repository;

  const AdminReportsScreen({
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
                title: 'Laporan',
                subtitle: 'Akses informasi laporan perusahaan Anda.',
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
                      const SectionTitle('Daftar laporan'),
                      _ReportResults(tenant: tenant, repository: repository),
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

class _ReportResults extends StatefulWidget {
  final TenantModel tenant;
  final DashboardRepository repository;

  const _ReportResults({required this.tenant, required this.repository});

  @override
  State<_ReportResults> createState() => _ReportResultsState();
}

class _ReportResultsState extends State<_ReportResults> {
  DateTimeRange? _range;
  DashboardReport? _report;
  String? _error;
  bool _loading = false;
  int _requestId = 0;

  @override
  void didUpdateWidget(covariant _ReportResults oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tenant.id != widget.tenant.id ||
        oldWidget.repository != widget.repository) {
      _requestId++;
      _range = null;
      _report = null;
      _error = null;
      _loading = false;
    }
  }

  @override
  void dispose() {
    _requestId++;
    super.dispose();
  }

  Future<void> _selectRange() async {
    final tenantId = widget.tenant.id;
    final range = await selectReportPeriod(context, initialRange: _range);
    if (!mounted || range == null || widget.tenant.id != tenantId) return;
    setState(() => _range = range);
    await _load();
  }

  Future<void> _load() async {
    final range = _range;
    if (range == null) return;
    final requestId = ++_requestId;
    setState(() {
      _loading = true;
      _report = null;
      _error = null;
    });
    try {
      final report = await widget.repository.report(widget.tenant.id, range);
      if (mounted && requestId == _requestId) {
        setState(() => _report = report);
      }
    } on DioException catch (error) {
      if (mounted && requestId == _requestId) {
        setState(() {
          _error = switch (error.response?.statusCode) {
            401 => 'Sesi tidak berlaku. Silakan masuk kembali.',
            403 => 'Anda tidak memiliki izin melihat laporan.',
            400 || 404 => 'Tenant tidak tersedia. Periksa kembali akses Anda.',
            422 => 'Periode laporan tidak valid.',
            429 => 'Terlalu banyak permintaan. Coba lagi nanti.',
            _ => 'Laporan gagal dimuat. Periksa koneksi dan coba lagi.',
          };
        });
      }
    } on FormatException {
      if (mounted && requestId == _requestId) {
        setState(() => _error = 'Respons laporan tidak valid.');
      }
    } finally {
      if (mounted && requestId == _requestId) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final range = _range;
    final report = _report;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 14),
        OutlinedButton.icon(
          onPressed: _selectRange,
          icon: const Icon(AppIcons.dateRangeRounded),
          label: const Text('Pilih periode laporan'),
        ),
        const SizedBox(height: 8),
        Text(
          range == null
              ? 'Pilih periode untuk memuat laporan.'
              : 'Periode ${formatReportDate(range.start)} – ${formatReportDate(range.end)}. '
                    'Cuti berdasarkan tanggal mulai. Absensi menggunakan tanggal akhir; '
                    'payslip menggunakan bulan tanggal akhir.',
          style: AppTypography.caption,
        ),
        const SizedBox(height: 16),
        if (_loading)
          const AppSkeleton()
        else if (_error != null) ...[
          LoadFailure(message: _error!, onRetry: _load),
        ] else if (report != null) ...[
          for (final (index, (icon, title, value)) in [
            (
              const IconTile(AppIcons.eventAvailableRounded),
              'Absensi tercatat',
              report.recordedAttendance,
            ),
            (
              const IconTile.gold(AppIcons.flightRounded),
              'Cuti menunggu',
              report.pendingLeave,
            ),
            (
              const IconTile(AppIcons.accountBalanceWalletRounded),
              'Payslip terbit',
              report.publishedPayslips,
            ),
          ].indexed)
            Reveal(
              index: index,
              child: AppCard(
                margin: const EdgeInsets.only(bottom: 12),
                child: Row(
                  children: [
                    icon,
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(title, style: AppTypography.cardTitle),
                    ),
                    CountUp(value, style: AppTypography.pageTitle),
                  ],
                ),
              ),
            ),
          TextButton.icon(
            onPressed: _load,
            icon: const Icon(AppIcons.refreshRounded),
            label: const Text('Muat ulang'),
          ),
        ],
      ],
    );
  }
}

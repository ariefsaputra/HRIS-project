import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:absensi/core/theme/app_icons.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_unavailable_summary_card.dart';
import '../../../core/widgets/wave_header.dart';
import '../../../core/utils/report_period.dart';
import '../../tenant/models/tenant_model.dart';
import '../data/admin_attendance_repository.dart';

class AdminAttendanceScreen extends StatelessWidget {
  final TenantModel tenant;
  final AdminAttendanceRepository? repository;

  const AdminAttendanceScreen({
    super.key,
    required this.tenant,
    this.repository,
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
                      if (repository != null)
                        _AttendanceResults(
                          tenant: tenant,
                          repository: repository!,
                        )
                      else ...[
                        const Text(
                          'Ringkasan kehadiran',
                          style: TextStyle(
                            fontFamily: AppTypography.headingFont,
                            color: AppColors.textPrimary,
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 5),
                        const Text(
                          'Data ringkasan belum terhubung.',
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 12,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 14),
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final width = (constraints.maxWidth - 12) / 2;
                            return Wrap(
                              spacing: 12,
                              runSpacing: 12,
                              children: [
                                SizedBox(
                                  width: width,
                                  child: AppUnavailableSummaryCard(
                                    title: 'Hadir',
                                    icon: AppIcons.eventAvailableRounded,
                                  ),
                                ),
                                SizedBox(
                                  width: width,
                                  child: AppUnavailableSummaryCard(
                                    title: 'Terlambat',
                                    icon: AppIcons.scheduleRounded,
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                        const SizedBox(height: 28),
                        const Text(
                          'Daftar absensi',
                          style: TextStyle(
                            fontFamily: AppTypography.headingFont,
                            color: AppColors.textPrimary,
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 32,
                          ),
                          decoration: _cardDecoration(),
                          child: Column(
                            children: [
                              Container(
                                width: 64,
                                height: 64,
                                decoration: BoxDecoration(
                                  color: const Color(0xFFEDF6F0),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: const Icon(
                                  AppIcons.factCheckOutlined,
                                  color: AppColors.primary,
                                  size: 32,
                                ),
                              ),
                              const SizedBox(height: 16),
                              const Text(
                                'Data absensi belum terhubung',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontFamily: AppTypography.headingFont,
                                  color: AppColors.textPrimary,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 8),
                              const Text(
                                'Daftar kehadiran akan tersedia setelah integrasi '
                                'dengan sistem selesai.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 12,
                                  height: 1.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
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
        const Text(
          'Daftar absensi',
          style: TextStyle(
            fontFamily: AppTypography.headingFont,
            color: AppColors.textPrimary,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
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
          const Center(child: CircularProgressIndicator())
        else if (_error != null) ...[
          Text(_error!),
          TextButton(
            onPressed: () => _load(_page),
            child: const Text('Coba lagi'),
          ),
        ] else if (result != null) ...[
          if (summary != null)
            Wrap(
              spacing: 12,
              children: [
                Chip(label: Text('Clock-in tercatat: ${summary.recorded}')),
                Chip(label: Text('Terlambat: ${summary.late}')),
              ],
            ),
          if (result.records.isEmpty)
            const Text('Tidak ada clock-in tercatat pada tanggal ini.')
          else
            for (final record in result.records)
              Card(
                child: ListTile(
                  title: Text(record.employeeName),
                  subtitle: Text(
                    '${record.employeeNumber} · ${record.workDate}\n'
                    '${record.status} · ${record.arrivalStatus ?? 'Status kedatangan tidak tersedia'}',
                  ),
                ),
              ),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text('${result.total} clock-in · Halaman ${result.page}'),
              Wrap(
                children: [
                  TextButton(
                    onPressed: result.page > 1
                        ? () => _load(result.page - 1)
                        : null,
                    child: const Text('Sebelumnya'),
                  ),
                  TextButton(
                    onPressed: result.page < result.lastPage
                        ? () => _load(result.page + 1)
                        : null,
                    child: const Text('Berikutnya'),
                  ),
                ],
              ),
            ],
          ),
          TextButton.icon(
            onPressed: () => _load(1),
            icon: const Icon(AppIcons.refreshRounded),
            label: const Text('Muat ulang'),
          ),
        ] else
          const Text('Pilih tanggal untuk memuat absensi.'),
      ],
    );
  }
}

BoxDecoration _cardDecoration() {
  return BoxDecoration(
    color: AppColors.surface,
    borderRadius: BorderRadius.circular(20),
    border: Border.all(color: AppColors.border),
    boxShadow: [
      BoxShadow(
        color: AppColors.primary.withValues(alpha: 0.04),
        blurRadius: 20,
        offset: const Offset(0, 6),
      ),
    ],
  );
}

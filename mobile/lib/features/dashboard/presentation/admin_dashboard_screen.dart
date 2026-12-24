import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:absensi/core/theme/app_icons.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/report_period.dart';
import '../data/dashboard_repository.dart';
import '../../organization/presentation/organization_screen.dart';
import '../../tenant/models/tenant_model.dart';

class AdminDashboardScreen extends StatefulWidget {
  final TenantModel tenant;
  final DashboardRepository? repository;
  final VoidCallback? onEmployeesPressed;
  final VoidCallback? onActiveEmployeesPressed;
  final VoidCallback? onOrganizationPressed;
  final VoidCallback? onAttendancePressed;
  final VoidCallback? onReportsPressed;
  final VoidCallback? onLeavePressed;
  final VoidCallback? onOvertimePressed;
  final VoidCallback? onPayrollPressed;
  final VoidCallback? onSettingsPressed;

  final Future<void> Function()? onRefresh;

  const AdminDashboardScreen({
    super.key,
    required this.tenant,
    this.repository,
    this.onEmployeesPressed,
    this.onActiveEmployeesPressed,
    this.onOrganizationPressed,
    this.onAttendancePressed,
    this.onReportsPressed,
    this.onLeavePressed,
    this.onOvertimePressed,
    this.onPayrollPressed,
    this.onSettingsPressed,
    this.onRefresh,
  });

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  final _summaryKey = GlobalKey<_SummaryPanelState>();

  TenantModel get tenant => widget.tenant;
  VoidCallback? get onEmployeesPressed => widget.onEmployeesPressed;
  VoidCallback? get onOrganizationPressed => widget.onOrganizationPressed;
  VoidCallback? get onAttendancePressed => widget.onAttendancePressed;
  VoidCallback? get onReportsPressed => widget.onReportsPressed;
  VoidCallback? get onLeavePressed => widget.onLeavePressed;
  VoidCallback? get onOvertimePressed => widget.onOvertimePressed;
  VoidCallback? get onPayrollPressed => widget.onPayrollPressed;
  VoidCallback? get onSettingsPressed => widget.onSettingsPressed;

  @override
  Widget build(BuildContext context) {
    final scroll = SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      child: Column(
        children: [
          _header(),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 28, 20, 32),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _sectionHeading('Ringkasan', 'Data dari tenant terpilih.'),
                    const SizedBox(height: 14),
                    _SummaryPanel(
                      key: _summaryKey,
                      tenant: tenant,
                      repository: widget.repository,
                      buildGrid: _summaryGrid,
                    ),
                    const SizedBox(height: 28),
                    _menuPanel(context),
                    const SizedBox(height: 28),
                    _activityPanel(),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
    return ColoredBox(
      color: AppColors.background,
      child: widget.repository == null && widget.onRefresh == null
          ? scroll
          : RefreshIndicator(
              color: AppColors.primary,
              backgroundColor: Colors.white,
              displacement: 56,
              onRefresh: () async {
                if (widget.onRefresh != null) {
                  await widget.onRefresh!();
                }
                await _summaryKey.currentState?.refresh();
              },
              child: scroll,
            ),
    );
  }

  // Nama perusahaan tampil di app bar hijau (MainNavigationScreen) bila
  // dashboard ditampilkan di dalam navigasi; standalone ditampilkan di sini.
  Widget _header() {
    const radius = BorderRadius.vertical(bottom: Radius.circular(32));
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: AppColors.primary,
        borderRadius: radius,
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: CustomPaint(
          painter: const _HeaderWavePainter(),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 36),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Assalamu’alaikum,',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    SizedBox(height: 6),
                    Text(
                      'Admin HR',
                      style: TextStyle(
                        fontFamily: AppTypography.headingFont,
                        color: Colors.white,
                        fontSize: 32,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.8,
                      ),
                    ),
                    SizedBox(height: 10),
                    Text(
                      'Kelola data SDM perusahaan Anda dengan mudah dan efisien.',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _sectionHeading(String title, String subtitle) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontFamily: AppTypography.headingFont,
            color: AppColors.textPrimary,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          style: const TextStyle(
            color: AppColors.textSecondary,
            fontSize: 12,
            height: 1.4,
          ),
        ),
      ],
    );
  }

  Widget _summaryGrid(List<_SummaryItem> items) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 600 ? 4 : 2;
        final width = (constraints.maxWidth - (columns - 1) * 12) / columns;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final item in items)
              SizedBox(width: width, child: _summaryCard(item)),
          ],
        );
      },
    );
  }

  Widget _summaryCard(_SummaryItem item) {
    final onTap = switch (item.target) {
      _SummaryTarget.activeEmployees =>
        widget.onActiveEmployeesPressed ?? onEmployeesPressed,
      _SummaryTarget.attendance => onAttendancePressed,
      _SummaryTarget.leave => onLeavePressed,
      _SummaryTarget.payroll => onPayrollPressed,
    };
    return Container(
      decoration: _panelDecoration(),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: item.tint,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(item.icon, color: item.color, size: 20),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Text(
                          item.value,
                          style: const TextStyle(
                            fontFamily: AppTypography.headingFont,
                            color: AppColors.textPrimary,
                            fontSize: 23,
                            fontWeight: FontWeight.w700,
                            height: 1.2,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  item.title,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: item.tint,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    item.badge,
                    style: TextStyle(
                      color: item.color,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _menuPanel(BuildContext context) {
    const menus = [
      _MenuItem('Karyawan', AppIcons.peopleAltRounded),
      _MenuItem('Organisasi', AppIcons.accountTreeRounded),
      _MenuItem('Absensi', AppIcons.calendarMonthRounded),
      _MenuItem('Cuti', AppIcons.flightRounded),
      _MenuItem('Lembur', AppIcons.accessTimeRounded),
      _MenuItem('Payroll', AppIcons.accountBalanceWalletRounded),
      _MenuItem('Laporan', AppIcons.barChartRounded),
      _MenuItem('Pengaturan', AppIcons.settingsRounded),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeading('Menu Utama', 'Akses fitur pengelolaan SDM.'),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: _panelDecoration(),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth / 4;
              return Wrap(
                runSpacing: 8,
                children: [
                  for (final item in menus)
                    SizedBox(
                      width: width,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () {
                          if (item.label == 'Karyawan' &&
                              onEmployeesPressed != null) {
                            onEmployeesPressed!();
                            return;
                          }
                          if (item.label == 'Absensi' &&
                              onAttendancePressed != null) {
                            onAttendancePressed!();
                            return;
                          }
                          if (item.label == 'Laporan' &&
                              onReportsPressed != null) {
                            onReportsPressed!();
                            return;
                          }
                          if (item.label == 'Cuti' && onLeavePressed != null) {
                            onLeavePressed!();
                            return;
                          }
                          if (item.label == 'Lembur' &&
                              onOvertimePressed != null) {
                            onOvertimePressed!();
                            return;
                          }
                          if (item.label == 'Payroll' &&
                              onPayrollPressed != null) {
                            onPayrollPressed!();
                            return;
                          }
                          if (item.label == 'Pengaturan' &&
                              onSettingsPressed != null) {
                            onSettingsPressed!();
                            return;
                          }
                          if (item.label == 'Organisasi') {
                            if (onOrganizationPressed != null) {
                              onOrganizationPressed!();
                              return;
                            }
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (context) =>
                                    OrganizationScreen(tenant: tenant),
                              ),
                            );
                            return;
                          }
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                'Menu ${item.label} belum diimplementasikan.',
                              ),
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 2,
                            vertical: 4,
                          ),
                          child: Column(
                            children: [
                              Container(
                                width: 48,
                                height: 48,
                                decoration: BoxDecoration(
                                  color: const Color(0xFFEDF6F0),
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: Icon(
                                  item.icon,
                                  color: AppColors.primary,
                                  size: 24,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                item.label,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: AppColors.textPrimary,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  height: 1.3,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _activityPanel() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeading(
          'Aktivitas Terkini',
          'Aktivitas perusahaan belum tersedia.',
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          decoration: _panelDecoration(),
          child: const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Text('Belum ada API aktivitas dashboard.'),
          ),
        ),
      ],
    );
  }

  BoxDecoration _panelDecoration() {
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
}

class _SummaryPanel extends StatefulWidget {
  final TenantModel tenant;
  final DashboardRepository? repository;
  final Widget Function(List<_SummaryItem>) buildGrid;

  const _SummaryPanel({
    super.key,
    required this.tenant,
    required this.repository,
    required this.buildGrid,
  });

  @override
  State<_SummaryPanel> createState() => _SummaryPanelState();
}

class _SummaryPanelState extends State<_SummaryPanel> {
  DateTimeRange? _range;
  int? _active;
  DashboardReport? _report;
  String? _activeError;
  String? _reportError;
  bool _activeLoading = false;
  bool _reportLoading = false;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    refresh();
  }

  @override
  void didUpdateWidget(covariant _SummaryPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tenant.id != widget.tenant.id ||
        oldWidget.repository != widget.repository) {
      _range = null;
      _active = null;
      _report = null;
      _activeError = null;
      _reportError = null;
      _activeLoading = false;
      _reportLoading = false;
      refresh();
    }
  }

  Future<void> refresh() async {
    final generation = ++_generation;
    final repository = widget.repository;
    if (repository == null) return;
    final tenantId = widget.tenant.id;
    final range = _range;
    setState(() {
      _activeLoading = true;
      _active = null;
      _activeError = null;
      _reportLoading = range != null;
      _report = null;
      _reportError = null;
    });
    await Future.wait([
      _loadActive(repository, tenantId, generation),
      if (range != null) _loadReport(repository, tenantId, range, generation),
    ]);
  }

  Future<void> _loadActive(
    DashboardRepository repository,
    String tenantId,
    int generation,
  ) async {
    try {
      final value = await repository.activeEmployees(tenantId);
      if (mounted && generation == _generation) {
        setState(() => _active = value);
      }
    } on DioException catch (error) {
      if (mounted && generation == _generation) {
        setState(() => _activeError = _errorMessage(error));
      }
    } on FormatException {
      if (mounted && generation == _generation) {
        setState(() => _activeError = 'Respons jumlah karyawan tidak valid.');
      }
    } finally {
      if (mounted && generation == _generation) {
        setState(() => _activeLoading = false);
      }
    }
  }

  Future<void> _loadReport(
    DashboardRepository repository,
    String tenantId,
    DateTimeRange range,
    int generation,
  ) async {
    try {
      final value = await repository.report(tenantId, range);
      if (mounted && generation == _generation) {
        setState(() => _report = value);
      }
    } on DioException catch (error) {
      if (mounted && generation == _generation) {
        setState(() => _reportError = _errorMessage(error));
      }
    } on FormatException {
      if (mounted && generation == _generation) {
        setState(() => _reportError = 'Respons laporan tidak valid.');
      }
    } finally {
      if (mounted && generation == _generation) {
        setState(() => _reportLoading = false);
      }
    }
  }

  String _errorMessage(DioException error) {
    if (error.response?.statusCode == 403) {
      return 'Anda tidak memiliki izin untuk melihat ringkasan.';
    }
    if (error.response?.statusCode == 401) {
      return 'Sesi tidak berlaku. Silakan masuk kembali.';
    }
    if (error.response?.statusCode == 404) {
      return 'Tenant tidak tersedia atau akses telah dicabut.';
    }
    if (error.response?.statusCode == 422) {
      return 'Periode laporan tidak valid.';
    }
    if (error.response?.statusCode == 429) {
      return 'Terlalu banyak permintaan. Silakan coba lagi nanti.';
    }
    return 'Gagal memuat ringkasan. Periksa koneksi dan coba lagi.';
  }

  Future<void> _selectRange() async {
    final tenantId = widget.tenant.id;
    final range = await selectReportPeriod(context, initialRange: _range);
    if (!mounted || range == null || widget.tenant.id != tenantId) return;
    setState(() => _range = range);
    await refresh();
  }

  @override
  Widget build(BuildContext context) {
    final range = _range;
    final report = _report;
    final items = [
      _SummaryItem(
        target: _SummaryTarget.activeEmployees,
        title: 'Karyawan Aktif',
        value: _active?.toString() ?? '—',
        badge: _activeLoading ? 'Memuat' : 'Saat ini',
        icon: AppIcons.groupsRounded,
        color: const Color(0xFF16845B),
        tint: const Color(0xFFE6F5EA),
      ),
      _SummaryItem(
        target: _SummaryTarget.attendance,
        title: 'Absensi Tercatat',
        value: report?.recordedAttendance.toString() ?? '—',
        badge: _reportLoading ? 'Memuat' : 'Tanggal akhir',
        icon: AppIcons.eventAvailableRounded,
        color: const Color(0xFF16845B),
        tint: const Color(0xFFE6F5EA),
      ),
      _SummaryItem(
        target: _SummaryTarget.leave,
        title: 'Cuti Menunggu',
        value: report?.pendingLeave.toString() ?? '—',
        badge: _reportLoading ? 'Memuat' : 'Dalam periode',
        icon: AppIcons.flightRounded,
        color: const Color(0xFF9A681A),
        tint: const Color(0xFFFFF3DB),
      ),
      _SummaryItem(
        target: _SummaryTarget.payroll,
        title: 'Payslip Terbit',
        value: report?.publishedPayslips.toString() ?? '—',
        badge: _reportLoading ? 'Memuat' : 'Bulan tanggal akhir',
        icon: AppIcons.accountBalanceWalletRounded,
        color: const Color(0xFF6653A5),
        tint: const Color(0xFFF0ECFC),
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.repository == null)
          const Text('Layanan ringkasan belum tersedia.')
        else ...[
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
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 12),
        ],
        widget.buildGrid(items),
        if (_activeError != null || _reportError != null) ...[
          const SizedBox(height: 8),
          if (_activeError != null) Text(_activeError!),
          if (_reportError != null) Text(_reportError!),
          TextButton(onPressed: refresh, child: const Text('Coba lagi')),
        ],
      ],
    );
  }
}

enum _SummaryTarget { activeEmployees, attendance, leave, payroll }

class _SummaryItem {
  final _SummaryTarget target;
  final String title;
  final String value;
  final String badge;
  final IconData icon;
  final Color color;
  final Color tint;

  const _SummaryItem({
    required this.target,
    required this.title,
    required this.value,
    required this.badge,
    required this.icon,
    required this.color,
    required this.tint,
  });
}

class _MenuItem {
  final String label;
  final IconData icon;

  const _MenuItem(this.label, this.icon);
}

class _HeaderWavePainter extends CustomPainter {
  const _HeaderWavePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final back = Path()
      ..moveTo(size.width * 0.45, size.height)
      ..cubicTo(
        size.width * 0.7,
        size.height * 0.95,
        size.width * 0.85,
        size.height * 0.7,
        size.width,
        size.height * 0.62,
      )
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(
      back,
      Paint()..color = Colors.white.withValues(alpha: 0.07),
    );

    final front = Path()
      ..moveTo(size.width * 0.65, size.height)
      ..cubicTo(
        size.width * 0.8,
        size.height * 0.9,
        size.width * 0.9,
        size.height * 0.8,
        size.width,
        size.height * 0.76,
      )
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(
      front,
      Paint()..color = Colors.white.withValues(alpha: 0.08),
    );
  }

  @override
  bool shouldRepaint(covariant _HeaderWavePainter oldDelegate) => false;
}

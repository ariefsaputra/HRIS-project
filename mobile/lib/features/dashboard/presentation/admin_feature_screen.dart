import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:absensi/core/theme/app_icons.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/approval_request_list.dart';
import '../../tenant/models/tenant_model.dart';
import '../data/admin_overtime_repository.dart';
import '../data/admin_settings_repository.dart';
import '../data/admin_payroll_repository.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_loading.dart';
import '../../../core/widgets/initial_avatar.dart';
import '../../../core/widgets/load_failure.dart';
import '../../../core/widgets/page_parts.dart';
import '../../../core/widgets/reveal.dart';

enum AdminFeaturePage {
  overtime(
    title: 'Lembur',
    heading: 'Lembur karyawan',
    description: 'Informasi pengajuan dan riwayat lembur perusahaan.',
  ),
  payroll(
    title: 'Payroll',
    heading: 'Payroll perusahaan',
    description: 'Informasi periode dan riwayat payroll perusahaan.',
  ),
  settings(
    title: 'Pengaturan',
    heading: 'Pengaturan perusahaan',
    description: 'Pengaturan profil perusahaan dan absensi.',
  );

  final String title;
  final String heading;
  final String description;

  const AdminFeaturePage({
    required this.title,
    required this.heading,
    required this.description,
  });
}

class AdminFeatureScreen extends StatelessWidget {
  final AdminFeaturePage page;
  final TenantModel tenant;
  final PreferredSizeWidget appBar;
  final Widget bottomNavigationBar;
  final AdminOvertimeRepository overtimeRepository;
  final AdminSettingsRepository settingsRepository;
  final AdminPayrollRepository payrollRepository;
  final VoidCallback onAttendanceConfigurationPressed;
  final VoidCallback onEmployeesPressed;
  final VoidCallback onHolidaysPressed;
  final VoidCallback onHrUsersPressed;

  const AdminFeatureScreen({
    super.key,
    required this.page,
    required this.tenant,
    required this.appBar,
    required this.bottomNavigationBar,
    required this.overtimeRepository,
    required this.settingsRepository,
    required this.payrollRepository,
    required this.onAttendanceConfigurationPressed,
    required this.onEmployeesPressed,
    required this.onHolidaysPressed,
    required this.onHrUsersPressed,
  });

  @override
  Widget build(BuildContext context) {
    if (page == AdminFeaturePage.settings) {
      return Scaffold(
        appBar: appBar,
        bottomNavigationBar: bottomNavigationBar,
        body: tenant.canAccessAdminDashboard
            ? _SettingsMenu(
                tenant: tenant,
                repository: settingsRepository,
                bottomNavigationBar: bottomNavigationBar,
                onAttendanceConfigurationPressed:
                    onAttendanceConfigurationPressed,
                onEmployeesPressed: onEmployeesPressed,
                onHolidaysPressed: onHolidaysPressed,
                onHrUsersPressed: onHrUsersPressed,
              )
            : const Center(
                child: LoadFailure(
                  message: 'Anda tidak memiliki izin melihat pengaturan.',
                ),
              ),
      );
    }

    return Scaffold(
      appBar: appBar,
      bottomNavigationBar: bottomNavigationBar,
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: revealAll([
                PageIntro(title: page.heading, description: page.description),
                const SizedBox(height: 22),
                CompanyBanner(tenant.name),
                const SizedBox(height: 28),
                if (page == AdminFeaturePage.overtime)
                  ApprovalRequestList(
                    tenantId: tenant.id,
                    noun: 'lembur',
                    isOwner: tenant.isOwner,
                    repository: overtimeRepository,
                  )
                else
                  _PayrollResults(
                    tenant: tenant,
                    repository: payrollRepository,
                  ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _PayrollResults extends StatefulWidget {
  final TenantModel tenant;
  final AdminPayrollRepository repository;

  const _PayrollResults({required this.tenant, required this.repository});

  @override
  State<_PayrollResults> createState() => _PayrollResultsState();
}

class _PayrollResultsState extends State<_PayrollResults> {
  AdminPayslipPage? _result;
  String? _error;
  bool _loading = false;
  int _requestId = 0;
  int _page = 1;

  @override
  void initState() {
    super.initState();
    _load(1);
  }

  @override
  void didUpdateWidget(covariant _PayrollResults oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tenant.id != widget.tenant.id ||
        oldWidget.repository != widget.repository) {
      _load(1);
    }
  }

  @override
  void dispose() {
    _requestId++;
    super.dispose();
  }

  Future<void> _load(int page) async {
    final requestId = ++_requestId;
    setState(() {
      _page = page;
      _loading = true;
      _result = null;
      _error = null;
    });
    try {
      final result = await widget.repository.list(
        tenantId: widget.tenant.id,
        page: page,
      );
      if (mounted && requestId == _requestId) {
        setState(() => _result = result);
      }
    } on DioException catch (error) {
      if (mounted && requestId == _requestId) {
        setState(() {
          _error = switch (error.response?.statusCode) {
            401 => 'Sesi tidak berlaku. Silakan masuk kembali.',
            403 => 'Anda tidak memiliki izin melihat payroll.',
            400 || 404 => 'Tenant tidak tersedia. Periksa kembali akses Anda.',
            429 => 'Terlalu banyak permintaan. Coba lagi nanti.',
            _ => 'Payroll gagal dimuat. Periksa koneksi dan coba lagi.',
          };
        });
      }
    } on FormatException {
      if (mounted && requestId == _requestId) {
        setState(() => _error = 'Respons payroll tidak valid.');
      }
    } finally {
      if (mounted && requestId == _requestId) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final result = _result;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle(
          'Daftar payslip',
          subtitle:
              'Nilai dan identitas berasal dari snapshot payslip. Pengelolaan tidak tersedia di layar ini.',
        ),
        const SizedBox(height: 14),
        if (_loading)
          const AppSkeleton(rows: 4)
        else if (_error != null) ...[
          LoadFailure(message: _error!, onRetry: () => _load(_page)),
        ] else if (result != null) ...[
          if (result.payslips.isEmpty)
            const EmptyState(
              'Belum ada payslip.',
              icon: AppIcons.requestQuoteOutlined,
            )
          else
            for (final (index, payslip) in result.payslips.indexed)
              Reveal(
                index: index,
                child: AppCard(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      InitialAvatar(payslip.employeeName),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              payslip.employeeName,
                              style: AppTypography.cardTitle,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${payslip.employeeNumber} · ${payslip.period} · ${payslip.status}',
                              style: AppTypography.caption,
                            ),
                            const SizedBox(height: 6),
                            LabeledText(
                              'Bersih',
                              '${payslip.currency} ${payslip.netAmount}',
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ListPager(
            summary: '${result.total} payslip',
            page: result.page,
            lastPage: result.lastPage,
            onPage: _load,
            onReload: () => _load(1),
          ),
        ],
      ],
    );
  }
}

class _SettingsMenu extends StatelessWidget {
  final TenantModel tenant;
  final AdminSettingsRepository repository;
  final Widget bottomNavigationBar;
  final VoidCallback onAttendanceConfigurationPressed;
  final VoidCallback onEmployeesPressed;
  final VoidCallback onHolidaysPressed;
  final VoidCallback onHrUsersPressed;

  const _SettingsMenu({
    required this.tenant,
    required this.repository,
    required this.bottomNavigationBar,
    required this.onAttendanceConfigurationPressed,
    required this.onEmployeesPressed,
    required this.onHolidaysPressed,
    required this.onHrUsersPressed,
  });

  void _openCompanyProfile(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => Scaffold(
          appBar: AppBar(title: const Text('Profil Perusahaan')),
          bottomNavigationBar: bottomNavigationBar,
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: _SettingsResults(tenant: tenant, repository: repository),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.primary,
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        child: ColoredBox(
          color: AppColors.background,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
                children: revealAll([
                  _SettingsMenuCard(
                    icon: AppIcons.calendarMonthOutlined,
                    title: 'Pengaturan Kerja',
                    subtitle: 'Lokasi kerja, jam kerja, shift, dan hari kerja',
                    highlighted: true,
                    onTap: onAttendanceConfigurationPressed,
                  ),
                  _SettingsMenuCard(
                    icon: AppIcons.apartmentOutlined,
                    title: 'Profil Perusahaan',
                    subtitle: 'Data dan informasi perusahaan',
                    onTap: () => _openCompanyProfile(context),
                  ),
                  _SettingsMenuCard(
                    icon: AppIcons.peopleOutlineRounded,
                    title: 'Manajemen Karyawan',
                    subtitle: 'Kelola data karyawan dan penugasan',
                    onTap: onEmployeesPressed,
                  ),
                  _SettingsMenuCard(
                    icon: AppIcons.calendarTodayOutlined,
                    title: 'Hari Libur',
                    subtitle: 'Kalender libur perusahaan',
                    onTap: onHolidaysPressed,
                  ),
                  if (tenant.isOwner)
                    _SettingsMenuCard(
                      icon: AppIcons.shieldOutlined,
                      title: 'Pengguna HR',
                      subtitle: 'Undang atau cabut akses HR',
                      onTap: onHrUsersPressed,
                    ),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SettingsMenuCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool highlighted;

  const _SettingsMenuCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.highlighted = false,
  });

  @override
  Widget build(BuildContext context) => MenuCard(
    leading: highlighted ? IconTile.gold(icon) : IconTile(icon),
    title: title,
    description: subtitle,
    onTap: onTap,
    color: highlighted ? AppColors.mint : AppColors.surface,
  );
}

class _SettingsResults extends StatefulWidget {
  final TenantModel tenant;
  final AdminSettingsRepository repository;

  const _SettingsResults({required this.tenant, required this.repository});

  @override
  State<_SettingsResults> createState() => _SettingsResultsState();
}

class _SettingsResultsState extends State<_SettingsResults> {
  AdminSettings? _settings;
  String? _error;
  bool _loading = false;
  int _requestId = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant _SettingsResults oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tenant.id != widget.tenant.id ||
        oldWidget.repository != widget.repository) {
      _load();
    }
  }

  @override
  void dispose() {
    _requestId++;
    super.dispose();
  }

  Future<void> _load() async {
    final requestId = ++_requestId;
    setState(() {
      _loading = true;
      _settings = null;
      _error = null;
    });
    try {
      final settings = await widget.repository.read(widget.tenant.id);
      if (mounted && requestId == _requestId) {
        setState(() => _settings = settings);
      }
    } on DioException catch (error) {
      if (mounted && requestId == _requestId) {
        setState(() {
          _error = switch (error.response?.statusCode) {
            401 => 'Sesi tidak berlaku. Silakan masuk kembali.',
            403 => 'Anda tidak memiliki izin melihat pengaturan.',
            400 || 404 => 'Tenant tidak tersedia. Periksa kembali akses Anda.',
            429 => 'Terlalu banyak permintaan. Coba lagi nanti.',
            _ => 'Pengaturan gagal dimuat. Periksa koneksi dan coba lagi.',
          };
        });
      }
    } on FormatException {
      if (mounted && requestId == _requestId) {
        setState(() => _error = 'Respons pengaturan tidak valid.');
      }
    } finally {
      if (mounted && requestId == _requestId) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = _settings;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const InlineNotice('Pengaturan hanya dapat dilihat di layar ini.'),
        const SizedBox(height: 14),
        if (_loading)
          const AppSkeleton(rows: 4)
        else if (_error != null) ...[
          LoadFailure(message: _error!, onRetry: _load),
        ] else if (settings != null) ...[
          _SettingsGroup('Profil perusahaan', [
            ('Nama perusahaan', settings.companyName ?? 'Belum tersedia'),
            ('Nama legal', settings.legalName ?? 'Belum tersedia'),
            ('Kode perusahaan', settings.companyCode ?? 'Belum tersedia'),
            ('Zona waktu', settings.timezone ?? 'Belum tersedia'),
          ]),
          const SizedBox(height: 24),
          _SettingsGroup('Pengaturan absensi', [
            ('Akurasi GPS maksimum', '${settings.gpsAccuracy} meter'),
            ('Batas usia lokasi', '${settings.captureFreshness} detik'),
            ('Clock-in awal', '${settings.earlyClockIn} menit'),
            ('Batas clock-in terlambat', '${settings.lateCutoff} menit'),
            ('Tenggang clock-out', '${settings.missingClockOutGrace} menit'),
            ('Ukuran selfie maksimum', '${settings.selfieMaxBytes} byte'),
          ]),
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

class _SettingsGroup extends StatelessWidget {
  final String title;
  final List<(String, String)> rows;

  const _SettingsGroup(this.title, this.rows);

  @override
  Widget build(BuildContext context) => Reveal(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionTitle(title),
        const SizedBox(height: 12),
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Column(
            children: [
              for (final (index, (label, value)) in rows.indexed) ...[
                if (index > 0) const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          label,
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          value,
                          textAlign: TextAlign.right,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    ),
  );
}

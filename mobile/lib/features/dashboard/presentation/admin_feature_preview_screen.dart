import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:absensi/core/theme/app_icons.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../tenant/models/tenant_model.dart';
import '../data/admin_overtime_repository.dart';
import '../data/admin_settings_repository.dart';
import '../data/admin_payroll_repository.dart';

enum AdminPreviewPage {
  overtime(
    title: 'Lembur',
    heading: 'Lembur karyawan',
    description: 'Informasi pengajuan dan riwayat lembur perusahaan.',
    sections: [
      _PreviewSection('Pengajuan lembur', AppIcons.scheduleRounded),
      _PreviewSection('Riwayat lembur', AppIcons.historyRounded),
    ],
  ),
  payroll(
    title: 'Payroll',
    heading: 'Payroll perusahaan',
    description: 'Informasi periode dan riwayat payroll perusahaan.',
    sections: [
      _PreviewSection('Periode payroll', AppIcons.calendarMonthOutlined),
      _PreviewSection('Riwayat payroll', AppIcons.receiptLongOutlined),
    ],
  ),
  settings(
    title: 'Pengaturan',
    heading: 'Pengaturan perusahaan',
    description: 'Pengaturan profil perusahaan dan absensi.',
    sections: [
      _PreviewSection('Profil perusahaan', AppIcons.apartmentRounded),
      _PreviewSection('Pengaturan absensi', AppIcons.calendarMonthOutlined),
    ],
  );

  final String title;
  final String heading;
  final String description;
  final List<_PreviewSection> _sections;

  const AdminPreviewPage({
    required this.title,
    required this.heading,
    required this.description,
    required this._sections,
  });
}

class _PreviewSection {
  final String title;
  final IconData icon;

  const _PreviewSection(this.title, this.icon);
}

class AdminFeaturePreviewScreen extends StatelessWidget {
  final AdminPreviewPage page;
  final TenantModel tenant;
  final PreferredSizeWidget appBar;
  final Widget bottomNavigationBar;
  final AdminOvertimeRepository? overtimeRepository;
  final AdminSettingsRepository? settingsRepository;
  final AdminPayrollRepository? payrollRepository;
  final VoidCallback? onAttendanceConfigurationPressed;
  final VoidCallback? onEmployeesPressed;

  const AdminFeaturePreviewScreen({
    super.key,
    required this.page,
    required this.tenant,
    required this.appBar,
    required this.bottomNavigationBar,
    this.overtimeRepository,
    this.settingsRepository,
    this.payrollRepository,
    this.onAttendanceConfigurationPressed,
    this.onEmployeesPressed,
  });

  @override
  Widget build(BuildContext context) {
    if (page == AdminPreviewPage.settings) {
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
              )
            : const Center(
                child: Text('Anda tidak memiliki izin melihat pengaturan.'),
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
              children: [
                Text(
                  page.heading,
                  style: const TextStyle(
                    fontFamily: AppTypography.headingFont,
                    color: AppColors.textPrimary,
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.7,
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  page.description,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 13,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 22),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(
                          AppIcons.apartmentRounded,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'PERUSAHAAN',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.75),
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.2,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              tenant.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontFamily: AppTypography.headingFont,
                                color: Colors.white,
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 28),
                if (page == AdminPreviewPage.overtime &&
                    overtimeRepository != null)
                  _OvertimeResults(
                    tenant: tenant,
                    repository: overtimeRepository!,
                  )
                else if (page == AdminPreviewPage.payroll &&
                    payrollRepository != null)
                  _PayrollResults(
                    tenant: tenant,
                    repository: payrollRepository!,
                  )
                else ...[
                  const Text(
                    'Informasi',
                    style: TextStyle(
                      fontFamily: AppTypography.headingFont,
                      color: AppColors.textPrimary,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 5),
                  const Text(
                    'Tampilan ini belum terhubung ke sistem.',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 14),
                  for (final section in page._sections) ...[
                    _SectionCard(section: section),
                    const SizedBox(height: 12),
                  ],
                ],
              ],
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
        const Text(
          'Daftar payslip',
          style: TextStyle(
            fontFamily: AppTypography.headingFont,
            color: AppColors.textPrimary,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Nilai dan identitas berasal dari snapshot payslip. Pengelolaan tidak tersedia di layar ini.',
        ),
        const SizedBox(height: 14),
        if (_loading)
          const Center(child: CircularProgressIndicator())
        else if (_error != null) ...[
          Text(_error!),
          TextButton(
            onPressed: () => _load(_page),
            child: const Text('Coba lagi'),
          ),
        ] else if (result != null) ...[
          if (result.payslips.isEmpty)
            const Text('Belum ada payslip.')
          else
            for (final payslip in result.payslips)
              Card(
                child: ListTile(
                  title: Text(payslip.employeeName),
                  subtitle: Text(
                    '${payslip.employeeNumber} · ${payslip.period} · ${payslip.status}\n'
                    'Bersih: ${payslip.currency} ${payslip.netAmount}',
                  ),
                ),
              ),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text('${result.total} payslip · Halaman ${result.page}'),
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
        ],
      ],
    );
  }
}

class _SettingsMenu extends StatelessWidget {
  final TenantModel tenant;
  final AdminSettingsRepository? repository;
  final Widget bottomNavigationBar;
  final VoidCallback? onAttendanceConfigurationPressed;
  final VoidCallback? onEmployeesPressed;

  const _SettingsMenu({
    required this.tenant,
    required this.repository,
    required this.bottomNavigationBar,
    required this.onAttendanceConfigurationPressed,
    required this.onEmployeesPressed,
  });

  void _unavailable(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Pengaturan ini belum tersedia.')),
    );
  }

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
                child: repository == null
                    ? const Text('Pengaturan belum terhubung ke sistem.')
                    : _SettingsResults(tenant: tenant, repository: repository!),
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
                children: [
                  _SettingsMenuCard(
                    icon: AppIcons.calendarMonthOutlined,
                    title: 'Pengaturan Kerja',
                    subtitle: 'Lokasi kerja, jam kerja, shift, dan hari kerja',
                    highlighted: true,
                    onTap:
                        onAttendanceConfigurationPressed ??
                        () => _unavailable(context),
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
                    onTap: onEmployeesPressed ?? () => _unavailable(context),
                  ),
                  _SettingsMenuCard(
                    icon: AppIcons.calendarTodayOutlined,
                    title: 'Hari Libur & Cuti',
                    subtitle: 'Kalender libur perusahaan',
                    onTap: () => _unavailable(context),
                  ),
                  _SettingsMenuCard(
                    icon: AppIcons.shieldOutlined,
                    title: 'Peran & Akses',
                    subtitle: 'Pengaturan role dan permission',
                    onTap: () => _unavailable(context),
                  ),
                  _SettingsMenuCard(
                    icon: AppIcons.notificationsNoneRounded,
                    title: 'Notifikasi',
                    subtitle: 'Atur pengingat dan pemberitahuan',
                    onTap: () => _unavailable(context),
                  ),
                  _SettingsMenuCard(
                    icon: AppIcons.settingsOutlined,
                    title: 'Pengaturan Aplikasi',
                    subtitle: 'Bahasa, tema, dan lainnya',
                    onTap: () => _unavailable(context),
                  ),
                ],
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
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: highlighted ? AppColors.successBackground : AppColors.surface,
        elevation: highlighted ? 0 : 1,
        shadowColor: AppColors.textPrimary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 68),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  Icon(icon, color: AppColors.primaryLight, size: 26),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: const TextStyle(
                            fontFamily: AppTypography.headingFont,
                            color: AppColors.textPrimary,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          subtitle,
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 11,
                            height: 1.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(
                    AppIcons.chevronRightRounded,
                    color: AppColors.textSecondary,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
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
        const Text('Pengaturan hanya dapat dilihat di layar ini.'),
        const SizedBox(height: 14),
        if (_loading)
          const Center(child: CircularProgressIndicator())
        else if (_error != null) ...[
          Text(_error!),
          TextButton(onPressed: _load, child: const Text('Coba lagi')),
        ] else if (settings != null) ...[
          const Text(
            'Profil perusahaan',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          ListTile(
            title: const Text('Nama perusahaan'),
            subtitle: Text(settings.companyName ?? 'Belum tersedia'),
          ),
          ListTile(
            title: const Text('Nama legal'),
            subtitle: Text(settings.legalName ?? 'Belum tersedia'),
          ),
          ListTile(
            title: const Text('Kode perusahaan'),
            subtitle: Text(settings.companyCode ?? 'Belum tersedia'),
          ),
          ListTile(
            title: const Text('Zona waktu'),
            subtitle: Text(settings.timezone ?? 'Belum tersedia'),
          ),
          const SizedBox(height: 12),
          const Text(
            'Pengaturan absensi',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          ListTile(
            title: const Text('Akurasi GPS maksimum'),
            subtitle: Text('${settings.gpsAccuracy} meter'),
          ),
          ListTile(
            title: const Text('Batas usia lokasi'),
            subtitle: Text('${settings.captureFreshness} detik'),
          ),
          ListTile(
            title: const Text('Clock-in awal'),
            subtitle: Text('${settings.earlyClockIn} menit'),
          ),
          ListTile(
            title: const Text('Batas clock-in terlambat'),
            subtitle: Text('${settings.lateCutoff} menit'),
          ),
          ListTile(
            title: const Text('Tenggang clock-out'),
            subtitle: Text('${settings.missingClockOutGrace} menit'),
          ),
          ListTile(
            title: const Text('Ukuran selfie maksimum'),
            subtitle: Text('${settings.selfieMaxBytes} byte'),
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

class _OvertimeResults extends StatefulWidget {
  final TenantModel tenant;
  final AdminOvertimeRepository repository;

  const _OvertimeResults({required this.tenant, required this.repository});

  @override
  State<_OvertimeResults> createState() => _OvertimeResultsState();
}

class _OvertimeResultsState extends State<_OvertimeResults> {
  AdminOvertimePage? _result;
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
  void didUpdateWidget(covariant _OvertimeResults oldWidget) {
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
            403 => 'Anda tidak memiliki izin melihat lembur.',
            400 || 404 => 'Tenant tidak tersedia. Periksa kembali akses Anda.',
            429 => 'Terlalu banyak permintaan. Coba lagi nanti.',
            _ => 'Lembur gagal dimuat. Periksa koneksi dan coba lagi.',
          };
        });
      }
    } on FormatException {
      if (mounted && requestId == _requestId) {
        setState(() => _error = 'Respons lembur tidak valid.');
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
        const Text(
          'Pengajuan dan riwayat',
          style: TextStyle(
            fontFamily: AppTypography.headingFont,
            color: AppColors.textPrimary,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Waktu rencana dari server (UTC); persetujuan tidak tersedia di layar ini.',
        ),
        const SizedBox(height: 14),
        if (_loading)
          const Center(child: CircularProgressIndicator())
        else if (_error != null) ...[
          Text(_error!),
          TextButton(
            onPressed: () => _load(_page),
            child: const Text('Coba lagi'),
          ),
        ] else if (result != null) ...[
          if (result.requests.isEmpty)
            const Text('Belum ada pengajuan lembur.')
          else
            for (final request in result.requests)
              Card(
                child: ListTile(
                  title: Text(request.employeeName),
                  subtitle: Text(
                    '${request.employeeNumber} · ${request.status}\n'
                    '${request.plannedStart} – ${request.plannedEnd}',
                  ),
                ),
              ),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text('${result.total} pengajuan · Halaman ${result.page}'),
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
        ],
      ],
    );
  }
}

class _SectionCard extends StatelessWidget {
  final _PreviewSection section;

  const _SectionCard({required this.section});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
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
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: const Color(0xFFEDF6F0),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(section.icon, color: AppColors.primary, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  section.title,
                  style: const TextStyle(
                    fontFamily: AppTypography.headingFont,
                    color: AppColors.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 5),
                const Text(
                  'Belum terhubung',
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
      ),
    );
  }
}

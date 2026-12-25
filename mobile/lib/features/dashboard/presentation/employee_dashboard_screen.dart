import 'package:material_ui/material_ui.dart';
import 'package:absensi/core/theme/app_icons.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/wave_header.dart';
import '../../auth/models/user_model.dart';
import '../../attendance/presentation/attendance_today_text.dart';
import '../../attendance/presentation/attendance_punch_info.dart';
import '../../tenant/models/tenant_model.dart';
import '../data/employee_dashboard_repository.dart';

class EmployeeDashboardScreen extends StatefulWidget {
  final UserModel user;
  final TenantModel tenant;
  final VoidCallback? onHistoryPressed;
  final EmployeeDashboardRepository? repository;
  final VoidCallback onAccountPressed;
  final VoidCallback? onAttendancePressed;
  final VoidCallback? onLeavePressed;
  final VoidCallback? onOvertimePressed;
  final VoidCallback? onSchedulePressed;
  final VoidCallback? onDocumentsPressed;
  final VoidCallback? onPayslipsPressed;
  final int refreshVersion;

  const EmployeeDashboardScreen({
    super.key,
    required this.user,
    required this.tenant,
    this.onHistoryPressed,
    this.repository,
    required this.onAccountPressed,
    this.onAttendancePressed,
    this.onLeavePressed,
    this.onOvertimePressed,
    this.onSchedulePressed,
    this.onDocumentsPressed,
    this.onPayslipsPressed,
    this.refreshVersion = 0,
  });

  @override
  State<EmployeeDashboardScreen> createState() =>
      _EmployeeDashboardScreenState();
}

class _EmployeeDashboardScreenState extends State<EmployeeDashboardScreen> {
  Future<EmployeeAttendanceToday>? _today;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onShow: () => setState(_load));
    _load();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant EmployeeDashboardScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tenant.id != widget.tenant.id ||
        oldWidget.repository != widget.repository ||
        oldWidget.refreshVersion != widget.refreshVersion ||
        oldWidget.user != widget.user) {
      _load();
    }
  }

  void _load() {
    _today = widget.repository?.today(widget.tenant.id);
    // Kesalahan ditampilkan FutureBuilder, termasuk bila datang lebih dulu.
    _today?.ignore();
  }

  @override
  Widget build(BuildContext context) {
    final textScale = MediaQuery.textScalerOf(context).scale(1);

    return ColoredBox(
      color: AppColors.background,
      child: SingleChildScrollView(
        child: Column(
          children: [
            WaveHeader(
              child: Row(
                children: [
                  const CircleAvatar(
                    radius: 32,
                    backgroundColor: AppColors.surface,
                    child: Icon(
                      AppIcons.personOutlineRounded,
                      size: 38,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Selamat datang,',
                          style: TextStyle(color: Colors.white, fontSize: 15),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          widget.user.name,
                          style: const TextStyle(
                            fontFamily: AppTypography.headingFont,
                            color: Colors.white,
                            fontSize: 25,
                            fontWeight: FontWeight.w700,
                            height: 1.2,
                          ),
                        ),
                        const SizedBox(height: 5),
                        const Text(
                          'Karyawan',
                          style: TextStyle(color: Colors.white70, fontSize: 14),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _todayPanel(),
                      const SizedBox(height: 24),
                      const Text(
                        'Menu',
                        style: TextStyle(
                          fontFamily: AppTypography.headingFont,
                          color: AppColors.textPrimary,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Menu yang belum terhubung tidak dapat digunakan.',
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 14),
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final columns =
                              constraints.maxWidth >= 300 && textScale <= 1.15
                              ? 4
                              : 2;
                          final width =
                              (constraints.maxWidth - (columns - 1) * 10) /
                              columns;
                          return Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: [
                              _MenuTile(
                                width: width,
                                icon: AppIcons.calendarMonthOutlined,
                                label: 'Riwayat Absensi',
                                onPressed: widget.onHistoryPressed,
                              ),
                              _MenuTile(
                                width: width,
                                icon: AppIcons.eventAvailableOutlined,
                                label: 'Pengajuan Cuti',
                                onPressed: widget.onLeavePressed,
                              ),
                              _MenuTile(
                                width: width,
                                icon: AppIcons.moreTimeRounded,
                                label: 'Lembur',
                                onPressed: widget.onOvertimePressed,
                              ),
                              _MenuTile(
                                width: width,
                                icon: AppIcons.requestQuoteOutlined,
                                label: 'Slip Gaji',
                                onPressed: widget.onPayslipsPressed,
                              ),
                              _MenuTile(
                                width: width,
                                icon: AppIcons.eventNoteOutlined,
                                label: 'Jadwal Shift',
                                onPressed: widget.onSchedulePressed,
                              ),
                              _MenuTile(
                                width: width,
                                icon: AppIcons.personOutlineRounded,
                                label: 'Akun Saya',
                                onPressed: widget.onAccountPressed,
                              ),
                              _MenuTile(
                                width: width,
                                icon: AppIcons.folderOpenOutlined,
                                label: 'Dokumen Kerja',
                                onPressed: widget.onDocumentsPressed,
                              ),
                              _MenuTile(
                                width: width,
                                icon: AppIcons.gridViewRounded,
                                label: 'Menu Lainnya',
                              ),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 28),
                      const Text(
                        'Informasi',
                        style: TextStyle(
                          fontFamily: AppTypography.headingFont,
                          color: AppColors.textPrimary,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 14),
                      const _DashboardCard(
                        child: Row(
                          children: [
                            _IconTile(
                              icon: AppIcons.campaignOutlined,
                              background: Color(0xFFFFF3DB),
                              color: Color(0xFF9A681A),
                            ),
                            SizedBox(width: 14),
                            Expanded(
                              child: _CardText(
                                title: 'Informasi belum tersedia',
                                description:
                                    'Pengumuman belum terhubung ke sistem.',
                              ),
                            ),
                          ],
                        ),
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

  Widget _todayPanel() {
    if (_today == null) {
      return const _DashboardCard(
        child: _CardText(
          title: 'Status absensi belum tersedia',
          description: 'Koneksi absensi belum disiapkan.',
        ),
      );
    }
    return FutureBuilder<EmployeeAttendanceToday>(
      future: _today,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const _DashboardCard(
            child: Row(
              children: [
                CircularProgressIndicator(),
                SizedBox(width: 16),
                Expanded(child: Text('Memuat status absensi...')),
              ],
            ),
          );
        }
        if (snapshot.hasError) {
          return _DashboardCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _CardText(
                  title: 'Status absensi tidak tersedia',
                  description: attendanceTodayError(snapshot.error),
                ),
                TextButton(
                  onPressed: () => setState(_load),
                  child: const Text('Coba lagi'),
                ),
              ],
            ),
          );
        }

        final today = snapshot.requireData;
        final scheduleDescription = today.workDate == null
            ? 'Tanggal kerja belum tersedia dari server.'
            : 'Tanggal kerja: ${today.workDate}'
                  '${today.timezone == null ? '' : ' (${today.timezone})'}';
        final status = attendanceTodayStatus(today);
        return Column(
          children: [
            _DashboardCard(
              child: Row(
                children: [
                  const _IconTile(icon: AppIcons.calendarMonthOutlined),
                  const SizedBox(width: 14),
                  Expanded(
                    child: _CardText(
                      title: today.shiftName ?? 'Informasi jadwal',
                      description: scheduleDescription,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            _DashboardCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const _IconTile(icon: AppIcons.accessTimeRounded),
                      const SizedBox(width: 14),
                      Expanded(
                        child: _CardText(
                          title: status,
                          description: 'Status berdasarkan data server.',
                        ),
                      ),
                    ],
                  ),
                  AttendancePunchInfo(today: today),
                  const SizedBox(height: 20),
                  FilledButton.icon(
                    onPressed: (today.canClockIn || today.canClockOut)
                        ? widget.onAttendancePressed
                        : null,
                    icon: const Icon(AppIcons.fingerprintRounded),
                    label: Text(
                      today.canClockOut ? 'Absensi Pulang' : 'Absensi Masuk',
                    ),
                  ),
                  TextButton(
                    onPressed: () => setState(_load),
                    child: const Text('Muat ulang status'),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _DashboardCard extends StatelessWidget {
  final Widget child;

  const _DashboardCard({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: child,
    );
  }
}

class _IconTile extends StatelessWidget {
  final IconData icon;
  final Color background;
  final Color color;

  const _IconTile({
    required this.icon,
    this.background = AppColors.successBackground,
    this.color = AppColors.primary,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 52,
      height: 52,
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(15),
      ),
      child: Icon(icon, color: color, size: 28),
    );
  }
}

class _CardText extends StatelessWidget {
  final String title;
  final String description;

  const _CardText({required this.title, required this.description});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontFamily: AppTypography.headingFont,
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          description,
          style: const TextStyle(
            color: AppColors.textSecondary,
            fontSize: 13,
            height: 1.4,
          ),
        ),
      ],
    );
  }
}

class _MenuTile extends StatelessWidget {
  final double width;
  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  const _MenuTile({
    required this.width,
    required this.icon,
    required this.label,
    this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    return SizedBox(
      width: width,
      child: Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(18),
          child: Container(
            constraints: const BoxConstraints(minHeight: 106),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 14),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 28,
                  color: enabled ? AppColors.primary : AppColors.textDisabled,
                ),
                const SizedBox(height: 8),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: enabled
                        ? AppColors.textPrimary
                        : AppColors.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    height: 1.25,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

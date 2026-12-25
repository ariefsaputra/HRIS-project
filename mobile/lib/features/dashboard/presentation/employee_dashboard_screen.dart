import 'package:material_ui/material_ui.dart';
import 'package:absensi/core/theme/app_icons.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/wave_header.dart';
import '../../auth/models/user_model.dart';
import '../../attendance/presentation/attendance_today_text.dart';
import '../../attendance/presentation/attendance_punch_info.dart';
import '../../tenant/models/tenant_model.dart';
import '../../../core/utils/report_period.dart';
import '../../notifications/data/notification_inbox.dart';
import '../../notifications/notification_text.dart';
import '../data/employee_dashboard_repository.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_loading.dart';
import '../../../core/widgets/initial_avatar.dart';
import '../../../core/widgets/page_parts.dart';
import '../../../core/widgets/reveal.dart';
import '../../../core/widgets/state_visuals.dart';

class EmployeeDashboardScreen extends StatefulWidget {
  final UserModel user;
  final TenantModel tenant;
  final VoidCallback onHistoryPressed;
  final EmployeeDashboardRepository repository;
  final NotificationInbox inbox;
  final VoidCallback onAccountPressed;
  final VoidCallback onAttendancePressed;
  final VoidCallback onLeavePressed;
  final VoidCallback onOvertimePressed;
  final VoidCallback onSchedulePressed;
  final VoidCallback onDocumentsPressed;
  final VoidCallback onPayslipsPressed;
  final VoidCallback onAnnouncementsPressed;
  final int refreshVersion;

  const EmployeeDashboardScreen({
    super.key,
    required this.user,
    required this.tenant,
    required this.onHistoryPressed,
    required this.repository,
    required this.inbox,
    required this.onAccountPressed,
    required this.onAttendancePressed,
    required this.onLeavePressed,
    required this.onOvertimePressed,
    required this.onSchedulePressed,
    required this.onDocumentsPressed,
    required this.onPayslipsPressed,
    required this.onAnnouncementsPressed,
    this.refreshVersion = 0,
  });

  @override
  State<EmployeeDashboardScreen> createState() =>
      _EmployeeDashboardScreenState();
}

class _EmployeeDashboardScreenState extends State<EmployeeDashboardScreen> {
  late Future<EmployeeAttendanceToday> _today;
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
    _today = widget.repository.today(widget.tenant.id);
    // Kesalahan ditampilkan FutureBuilder, termasuk bila datang lebih dulu.
    _today.ignore();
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
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: const BoxDecoration(
                      color: AppColors.goldLight,
                      shape: BoxShape.circle,
                    ),
                    child: InitialAvatar(widget.user.name, radius: 28),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: revealAll([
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
                      ]),
                    ),
                  ),
                ],
              ),
            ),
            // Kartu hari ini menumpang di tepi header.
            Transform.translate(
              offset: const Offset(0, -22),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: revealAll(from: 1, [
                        _todayPanel(),
                        const SizedBox(height: 24),
                        const SectionTitle('Menu'),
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
                                  gold: true,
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
                                  gold: true,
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
                                  gold: true,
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
                                  icon: AppIcons.campaignOutlined,
                                  label: 'Pengumuman',
                                  gold: true,
                                  onPressed: widget.onAnnouncementsPressed,
                                ),
                              ],
                            );
                          },
                        ),
                        const SizedBox(height: 28),
                        const SectionTitle('Informasi'),
                        const SizedBox(height: 14),
                        ListenableBuilder(
                          listenable: widget.inbox,
                          builder: (context, _) => _informationPanel(),
                        ),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _informationPanel() {
    final inbox = widget.inbox;
    final latest = inbox.items?.firstOrNull;
    final (title, description) = switch (latest) {
      final item? => (notificationText(item), formatReportDate(item.createdAt)),
      null when inbox.failed => (
        'Informasi tidak dapat dimuat',
        'Buka ikon lonceng untuk mencoba lagi.',
      ),
      null when inbox.items == null => ('Memuat informasi...', ''),
      null => (
        'Belum ada informasi baru',
        'Kabar cuti, koreksi, dan slip gaji tampil di sini.',
      ),
    };
    return AppCard(
      onTap: latest == null ? null : () => inbox.open(latest),
      child: Row(
        children: [
          const IconTile.gold(AppIcons.campaignOutlined),
          const SizedBox(width: 14),
          Expanded(
            child: _CardText(title: title, description: description),
          ),
        ],
      ),
    );
  }

  Widget _todayPanel() {
    return FutureBuilder<EmployeeAttendanceToday>(
      future: _today,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const AppCard(
            raised: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Memuat status absensi...', style: AppTypography.caption),
                SizedBox(height: 10),
                AppSkeleton(rows: 2, bare: true),
              ],
            ),
          );
        }
        if (snapshot.hasError) {
          return AppCard(
            raised: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const IconTile(
                      AppIcons.cloudOffOutlined,
                      color: AppColors.errorDeep,
                      background: AppColors.errorBackground,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: _CardText(
                        title: 'Status absensi tidak tersedia',
                        description: attendanceTodayError(snapshot.error),
                      ),
                    ),
                  ],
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
        final active = today.canClockIn || today.canClockOut;
        return AppCard(
          raised: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const IconTile(AppIcons.calendarMonthOutlined),
                  const SizedBox(width: 14),
                  Expanded(
                    child: _CardText(
                      title: today.shiftName ?? 'Informasi jadwal',
                      description: scheduleDescription,
                    ),
                  ),
                ],
              ),
              const Divider(height: 28),
              Row(
                children: [
                  if (active)
                    const PulseRings(
                      size: 44,
                      child: IconTile.gold(
                        AppIcons.accessTimeRounded,
                        size: 36,
                      ),
                    )
                  else
                    const IconTile(AppIcons.accessTimeRounded),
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
              const SizedBox(height: 18),
              Sheen(
                enabled: active,
                child: FilledButton.icon(
                  onPressed: active ? widget.onAttendancePressed : null,
                  icon: const Icon(AppIcons.fingerprintRounded),
                  label: Text(
                    today.canClockOut ? 'Absensi Pulang' : 'Absensi Masuk',
                  ),
                ),
              ),
              TextButton(
                onPressed: () => setState(_load),
                child: const Text('Muat ulang status'),
              ),
            ],
          ),
        );
      },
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
        Text(title, style: AppTypography.cardTitle),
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
  final bool gold;
  final VoidCallback onPressed;

  const _MenuTile({
    required this.width,
    required this.icon,
    required this.label,
    this.gold = false,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: AppCard(
        onTap: onPressed,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 14),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 82),
          child: Column(
            children: [
              if (gold) IconTile.gold(icon) else IconTile(icon),
              const SizedBox(height: 8),
              Text(
                label,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  height: 1.25,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

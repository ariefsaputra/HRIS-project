import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:absensi/core/theme/app_icons.dart';

import '../../../core/location/device_location_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../dashboard/data/employee_dashboard_repository.dart';
import '../data/attendance_history_repository.dart';
import '../data/attendance_camera.dart';
import '../data/attendance_clock_repository.dart';
import 'attendance_history_screen.dart';
import 'attendance_location_screen.dart';
import 'attendance_punch_info.dart';
import 'attendance_today_text.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/widgets/app_badge.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_loading.dart';
import '../../../core/widgets/brand_swoosh.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/load_failure.dart';
import '../../../core/widgets/reveal.dart';
import '../../../core/widgets/state_visuals.dart';

class EmployeeAttendanceScreen extends StatefulWidget {
  final String tenantId;
  final EmployeeDashboardRepository todayRepository;
  final AttendanceHistoryRepository historyRepository;
  final AttendanceClockRepository clockRepository;
  final VoidCallback onScheduleSelected;
  final AttendanceCamera? camera;
  final DeviceLocationService? locationService;
  final VoidCallback? onAttendanceChanged;

  /// Naikkan nilainya untuk membuka riwayat dari luar layar ini.
  final int historyRequestVersion;

  const EmployeeAttendanceScreen({
    super.key,
    required this.tenantId,
    required this.todayRepository,
    required this.historyRepository,
    required this.clockRepository,
    required this.onScheduleSelected,
    this.camera,
    this.locationService,
    this.onAttendanceChanged,
    this.historyRequestVersion = 0,
  });

  @override
  State<EmployeeAttendanceScreen> createState() =>
      _EmployeeAttendanceScreenState();
}

class _EmployeeAttendanceScreenState extends State<EmployeeAttendanceScreen> {
  bool _showHistory = false;
  bool _busy = false;
  int _generation = 0;
  String? _message;
  late Future<EmployeeAttendanceToday> _today;
  late Future<AttendanceClockSession> _session;
  AttendanceClockAttempt? _pendingAttempt;
  late AttendanceCamera _camera;
  late DeviceLocationService _location;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _camera = widget.camera ?? AttendanceCamera();
    _location = widget.locationService ?? DeviceLocationService();
    _lifecycle = AppLifecycleListener(onShow: _refreshAfterReturn);
    _reload();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  /// Status bisa sudah berganti hari selama aplikasi di latar belakang.
  /// Kamera juga memindahkan aplikasi ke latar, jadi proses absen dibiarkan.
  void _refreshAfterReturn() {
    if (_busy || _pendingAttempt != null) return;
    setState(() {
      _message = null;
      _reload();
    });
  }

  Future<AttendanceClockSession> _prepareSession(
    String tenantId,
    AttendanceClockRepository repository,
  ) async {
    final generation = _generation;
    await _camera.cleanLostCapture();
    final session = await repository.prepare(tenantId);
    if (!session.pending ||
        !mounted ||
        generation != _generation ||
        _busy ||
        _pendingAttempt != null) {
      return session;
    }
    try {
      final today = await repository.recover(session);
      if (mounted && generation == _generation) _showRecovered(today);
      return session.recovered;
    } on DioException {
      return session;
    } on FormatException {
      return session;
    } on AttendanceClockException {
      return session;
    }
  }

  void _showRecovered(EmployeeAttendanceToday today) {
    setState(() {
      _today = Future.value(today);
      _message =
          'Absensi sebelumnya sudah diperiksa ke server. Ikuti status terbaru; '
          'absen lagi hanya jika tombolnya aktif.';
    });
  }

  Future<void> _checkPending(AttendanceClockSession session) async {
    if (_busy) return;
    final generation = _generation;
    setState(() => _busy = true);
    try {
      final today = await widget.clockRepository.recover(session);
      if (!mounted || generation != _generation) return;
      _pendingAttempt = null;
      _session = Future.value(session.recovered);
      _showRecovered(today);
      widget.onAttendanceChanged?.call();
    } on AttendanceClockException catch (error) {
      if (mounted && generation == _generation) {
        setState(() => _message = error.message);
      }
    } on DioException catch (error) {
      if (mounted && generation == _generation) {
        setState(() => _message = attendanceTodayError(error));
      }
    } on FormatException catch (error) {
      if (mounted && generation == _generation) {
        setState(() => _message = attendanceTodayError(error));
      }
    } on PlatformException {
      if (mounted && generation == _generation) {
        setState(() => _message = 'Penyimpanan aman tidak dapat diakses.');
      }
    } finally {
      if (mounted && generation == _generation) setState(() => _busy = false);
    }
  }

  void _reload() {
    final tenantId = widget.tenantId;
    _today = widget.todayRepository.today(tenantId);
    _session = _prepareSession(tenantId, widget.clockRepository);
    // Kesalahan ditampilkan FutureBuilder, termasuk bila datang lebih dulu.
    _today.ignore();
    _session.ignore();
  }

  @override
  void didUpdateWidget(covariant EmployeeAttendanceScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tenantId != widget.tenantId ||
        oldWidget.historyRepository != widget.historyRepository ||
        oldWidget.clockRepository != widget.clockRepository ||
        oldWidget.todayRepository != widget.todayRepository) {
      _generation++;
      _showHistory = false;
      _busy = false;
      _pendingAttempt = null;
      _message = null;
      _reload();
    }
    if (oldWidget.historyRequestVersion != widget.historyRequestVersion) {
      _showHistory = true;
    }
  }

  Future<void> _start(
    AttendanceClockSession session,
    AttendanceClockAction action,
    EmployeeAttendanceToday today,
  ) async {
    if (_busy) return;
    final generation = _generation;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      // Ditanyakan sebelum lokasi diambil, karena lokasi cepat kedaluwarsa.
      // Server tetap menentukan sendiri apakah absensi ini lebih awal.
      String? earlyReason;
      final onTimeFrom = today.clockOutOnTimeFrom;
      if (action == AttendanceClockAction.clockOut &&
          onTimeFrom != null &&
          DateTime.now().isBefore(onTimeFrom)) {
        earlyReason = await _earlyReason(onTimeFrom);
        if (earlyReason == null || !mounted || generation != _generation) {
          return;
        }
      }
      String? windowReason;
      final opens = today.clockInOpensAt;
      final closes = today.clockInClosesAt;
      if (action == AttendanceClockAction.clockIn &&
          opens != null &&
          closes != null &&
          (DateTime.now().isBefore(opens) || DateTime.now().isAfter(closes))) {
        windowReason = await _windowReason(opens: opens, closes: closes);
        if (windowReason == null || !mounted || generation != _generation) {
          return;
        }
      }
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Selfie dan lokasi absensi'),
          content: const Text(
            'Kamera digunakan untuk selfie dan GPS digunakan untuk memeriksa lokasi absensi. '
            'Foto sementara diproses di perangkat sebelum dikirim ke server.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              style: compactButtonStyle,
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Lanjut'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted || generation != _generation) return;
      final selfie = await _camera.capture();
      if (selfie == null || !mounted || generation != _generation) return;
      final preview = MemoryImage(selfie.bytes);
      final approved = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Periksa selfie'),
          content: Image(image: preview),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              style: compactButtonStyle,
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Gunakan selfie'),
            ),
          ],
        ),
      );
      await preview.evict();
      if (approved != true || !mounted || generation != _generation) return;
      final confirmation = await Navigator.of(context)
          .push<AttendanceLocationConfirmation>(
            MaterialPageRoute(
              builder: (context) => AttendanceLocationScreen(
                locationService: _location,
                geofences: today.geofences,
                title: action == AttendanceClockAction.clockIn
                    ? 'Lokasi absensi masuk'
                    : 'Lokasi absensi pulang',
              ),
            ),
          );
      if (confirmation == null || !mounted || generation != _generation) return;
      final attempt = AttendanceClockAttempt(
        session: session,
        action: action,
        location: confirmation.location,
        selfie: selfie.bytes,
        mimeSubtype: selfie.mimeSubtype,
        outsideGeofenceReason: confirmation.outsideReason,
        earlyDepartureReason: earlyReason,
        outsideWindowReason: windowReason,
      );
      await _send(attempt, generation);
    } on AttendanceClockException catch (error) {
      if (mounted && generation == _generation) {
        setState(() => _message = error.message);
      }
    } on LocationPickerException catch (error) {
      if (mounted && generation == _generation) {
        setState(() => _message = error.message);
      }
    } on PlatformException {
      if (mounted && generation == _generation) {
        setState(
          () => _message =
              'Kamera atau penyimpanan aman tidak dapat diakses. Periksa izin perangkat.',
        );
      }
    } on FileSystemException {
      if (mounted && generation == _generation) {
        setState(
          () => _message = 'Foto sementara tidak dapat dibaca atau dihapus.',
        );
      }
    } finally {
      if (mounted && generation == _generation) setState(() => _busy = false);
    }
  }

  /// Pesan terakhir yang menandakan absensi diterima server.
  String? _successMessage;

  Future<void> _send(AttendanceClockAttempt attempt, int generation) async {
    final repository = widget.clockRepository;
    try {
      await repository.send(attempt);
      if (!mounted || generation != _generation) return;
      setState(() {
        _pendingAttempt = null;
        _message = attempt.action == AttendanceClockAction.clockIn
            ? 'Absensi masuk berhasil dikirim. Status dimuat ulang dari server.'
            : 'Absensi pulang berhasil dikirim. Status dimuat ulang dari server.';
        _successMessage = _message;
        _reload();
      });
      HapticFeedback.mediumImpact();
      widget.onAttendanceChanged?.call();
    } on AttendanceOutsideGeofenceException {
      if (!mounted || generation != _generation) return;
      if (attempt.outsideGeofenceReason != null) {
        setState(() {
          _message =
              'Server menolak absensi di luar area meskipun alasan sudah diberikan.';
          _reload();
        });
        return;
      }
      final reason = await _outsideReason();
      if (!mounted || generation != _generation) return;
      if (reason == null) {
        setState(() {
          _message = 'Absensi di luar area dibatalkan.';
          _reload();
        });
        return;
      }
      await _send(attempt.withOutsideReason(reason), generation);
    } on AttendanceClockInReasonException catch (error) {
      if (!mounted || generation != _generation) return;
      final reason = attempt.outsideWindowReason == null
          ? await _windowReason(action: 'Kirim absensi')
          : null;
      if (!mounted || generation != _generation) return;
      if (reason == null) {
        setState(() {
          _message = error.message;
          _reload();
        });
        return;
      }
      await _send(attempt.withOutsideWindowReason(reason), generation);
    } on AttendanceEarlyDepartureException catch (error) {
      // Jam perangkat bisa berbeda dari server, jadi alasan diminta di sini.
      if (!mounted || generation != _generation) return;
      final reason = attempt.earlyDepartureReason == null
          ? await _earlyReason(null, action: 'Kirim absensi')
          : null;
      if (!mounted || generation != _generation) return;
      if (reason == null) {
        setState(() {
          _message = error.message;
          _reload();
        });
        return;
      }
      await _send(attempt.withEarlyDepartureReason(reason), generation);
    } on AttendanceClockException catch (error) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _pendingAttempt = attempt.isPending ? attempt : null;
        _message = error.message;
        if (!attempt.isPending) _reload();
      });
    } on PlatformException {
      if (!mounted || generation != _generation) return;
      setState(() {
        _pendingAttempt = attempt.isPending ? attempt : null;
        _message =
            'Penyimpanan aman tidak dapat diakses. Periksa hasil absensi sebelum mencoba lagi.';
      });
    }
  }

  Future<String?> _outsideReason() => _askReason(
    title: 'Absensi di luar area',
    label: 'Alasan absensi di luar area',
    action: 'Kirim absensi',
  );

  Future<String?> _windowReason({
    DateTime? opens,
    DateTime? closes,
    String action = 'Lanjut',
  }) => _askReason(
    title: 'Di luar jam absensi masuk',
    description: opens == null || closes == null
        ? 'Anda tetap bisa absensi masuk dengan mengisi alasannya.'
        : 'Absensi masuk dibuka pukul ${attendanceClockTime(opens)} sampai '
              '${attendanceClockTime(closes)}. Anda tetap bisa absensi masuk '
              'sekarang dengan mengisi alasannya.',
    label: 'Alasan absensi di luar jam',
    action: action,
  );

  Future<String?> _earlyReason(
    DateTime? onTimeFrom, {
    String action = 'Lanjut',
  }) => _askReason(
    title: 'Belum jam pulang',
    description: onTimeFrom == null
        ? 'Anda tetap bisa absensi pulang dengan mengisi alasannya.'
        : 'Jam pulang Anda mulai ${attendanceClockTime(onTimeFrom)}. Anda tetap bisa '
              'absensi pulang sekarang dengan mengisi alasannya.',
    label: 'Alasan pulang lebih awal',
    action: action,
  );

  Future<String?> _askReason({
    required String title,
    String? description,
    required String label,
    required String action,
  }) async {
    final formKey = GlobalKey<FormState>();
    var reason = '';
    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: Text(title),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (description != null) ...[
                Text(description),
                const SizedBox(height: 16),
              ],
              TextFormField(
                maxLines: 4,
                maxLength: 1000,
                onChanged: (value) => reason = value,
                decoration: InputDecoration(labelText: label),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Alasan wajib diisi.'
                    : null,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: compactButtonStyle,
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.pop(context, reason.trim());
              }
            },
            child: Text(action),
          ),
        ],
      ),
    );
  }

  Future<void> _retry() async {
    final attempt = _pendingAttempt;
    if (_busy || attempt == null) return;
    final generation = _generation;
    setState(() => _busy = true);
    try {
      await _send(attempt, generation);
    } finally {
      if (mounted && generation == _generation) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_showHistory) {
      return AttendanceHistoryScreen(
        tenantId: widget.tenantId,
        repository: widget.historyRepository,
        onBack: () => setState(() => _showHistory = false),
      );
    }
    return ColoredBox(
      color: AppColors.background,
      child: SingleChildScrollView(
        child: Column(
          children: [
            Stack(
              children: [
                const ClipRRect(
                  borderRadius: AppRadius.header,
                  child: BrandSwoosh(
                    child: SizedBox(height: 96, width: double.infinity),
                  ),
                ),
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 720),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                      child: _TodayPanel(
                        future: _today,
                        onRefresh: () => setState(_reload),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: revealAll(from: 1, [
                      const _LocationIllustration(),
                      const SizedBox(height: 24),
                      _clockControls(),
                      const SizedBox(height: 24),
                      AppCard(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 4,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _MenuRow(
                              icon: AppIcons.calendarMonthOutlined,
                              label: 'Riwayat Absensi',
                              onTap: () => setState(() => _showHistory = true),
                            ),
                            const Divider(height: 1, color: AppColors.border),
                            _MenuRow(
                              icon: AppIcons.editNoteRounded,
                              label: 'Pengajuan Koreksi Absensi',
                              detail: 'Pilih absensi yang salah di riwayat.',
                              onTap: () => setState(() => _showHistory = true),
                            ),
                            const Divider(height: 1, color: AppColors.border),
                            _MenuRow(
                              icon: AppIcons.barChartRounded,
                              label: 'Jadwal dan Rekap Bulanan',
                              onTap: widget.onScheduleSelected,
                            ),
                          ],
                        ),
                      ),
                    ]),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _clockControls() {
    return FutureBuilder<EmployeeAttendanceToday>(
      future: _today,
      builder: (context, todaySnapshot) => FutureBuilder<AttendanceClockSession>(
        future: _session,
        builder: (context, sessionSnapshot) {
          final today =
              todaySnapshot.connectionState == ConnectionState.done &&
                  !todaySnapshot.hasError
              ? todaySnapshot.data
              : null;
          final session =
              sessionSnapshot.connectionState == ConnectionState.done &&
                  !sessionSnapshot.hasError
              ? sessionSnapshot.data
              : null;
          final available =
              !_busy &&
              _pendingAttempt == null &&
              session != null &&
              !session.pending;
          String? stateMessage = _message;
          if (session?.pending == true && _pendingAttempt == null) {
            stateMessage ??=
                'Hasil absensi sebelumnya belum pasti. Periksa status ke server sebelum mencoba lagi.';
          } else if (sessionSnapshot.hasError && _pendingAttempt == null) {
            final error = sessionSnapshot.error;
            stateMessage = error is AttendanceClockException
                ? error.message
                : error is DioException
                ? attendanceTodayError(error)
                : 'Tidak dapat memeriksa kesiapan absensi. Coba muat ulang.';
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Sheen(
                enabled: available && today?.canClockIn == true,
                child: FilledButton.icon(
                  onPressed: available && today?.canClockIn == true
                      ? () => _start(
                          session,
                          AttendanceClockAction.clockIn,
                          today!,
                        )
                      : null,
                  icon: const Icon(AppIcons.cameraAltOutlined),
                  label: const Text('Absensi Masuk'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(60),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: available && today?.canClockOut == true
                    ? () => _start(
                        session,
                        AttendanceClockAction.clockOut,
                        today!,
                      )
                    : null,
                icon: const Icon(AppIcons.logoutRounded),
                label: const Text('Absensi Pulang'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(56),
                ),
              ),
              if (today != null &&
                  !today.canClockOut &&
                  today.clockedInAt == null) ...[
                const SizedBox(height: 8),
                const Text(
                  'Absensi pulang bisa ditekan setelah absensi masuk tercatat.',
                  textAlign: TextAlign.center,
                  style: AppTypography.caption,
                ),
              ],
              if (_pendingAttempt != null) ...[
                const SizedBox(height: 10),
                FilledButton(
                  onPressed: _busy ? null : _retry,
                  child: const Text('Ulangi pengiriman yang sama'),
                ),
              ],
              if (session != null &&
                  (session.pending || _pendingAttempt != null)) ...[
                const SizedBox(height: 10),
                OutlinedButton(
                  onPressed: _busy ? null : () => _checkPending(session),
                  child: const Text('Periksa status ke server'),
                ),
              ],
              if (_busy)
                const Padding(
                  padding: EdgeInsets.only(top: 16),
                  child: Center(child: CircularProgressIndicator()),
                ),
              if (stateMessage != null) ...[
                const SizedBox(height: 14),
                InlineNotice(
                  stateMessage,
                  tone: stateMessage == _successMessage
                      ? NoticeTone.success
                      : NoticeTone.info,
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _TodayPanel extends StatelessWidget {
  final Future<EmployeeAttendanceToday> future;
  final VoidCallback onRefresh;

  const _TodayPanel({required this.future, required this.onRefresh});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      raised: true,
      padding: const EdgeInsets.all(20),
      child: SizedBox(
        width: double.infinity,
        child: FutureBuilder<EmployeeAttendanceToday>(
          future: future,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const AppSkeleton(rows: 2, bare: true);
            }
            if (snapshot.hasError) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(attendanceTodayError(snapshot.error)),
                  TextButton(
                    onPressed: onRefresh,
                    child: const Text('Coba lagi'),
                  ),
                ],
              );
            }
            final today = snapshot.requireData;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _CardText(
                  title: today.shiftName ?? 'Informasi jadwal',
                  description: today.workDate == null
                      ? 'Tanggal kerja belum tersedia dari server.'
                      : 'Tanggal kerja: ${today.workDate}'
                            '${today.timezone == null ? '' : ' (${today.timezone})'}',
                ),
                const SizedBox(height: 12),
                StatusBadge(
                  attendanceTodayStatus(today),
                  tone: switch (today.occurrenceStatus) {
                    'clocked_in' || 'completed' => BadgeTone.positive,
                    'missing_clock_out' => BadgeTone.waiting,
                    _ when today.canClockIn || today.canClockOut =>
                      BadgeTone.positive,
                    _ => BadgeTone.neutral,
                  },
                ),
                if (today.locationName case final location?) ...[
                  const SizedBox(height: 10),
                  LabeledText('Lokasi', location),
                ],
                AttendancePunchInfo(today: today),
                TextButton(
                  onPressed: onRefresh,
                  child: const Text('Muat ulang status'),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _LocationIllustration extends StatelessWidget {
  const _LocationIllustration();

  @override
  Widget build(BuildContext context) {
    return const ExcludeSemantics(
      child: Center(
        child: PulseRings(
          size: 188,
          child: CircleAvatar(
            radius: 58,
            backgroundColor: AppColors.surface,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Padding(
                  padding: EdgeInsets.only(top: 30),
                  child: Icon(
                    AppIcons.mapOutlined,
                    size: 62,
                    color: AppColors.sage,
                  ),
                ),
                Padding(
                  padding: EdgeInsets.only(bottom: 22),
                  child: Icon(
                    AppIcons.locationOnRounded,
                    size: 52,
                    color: AppColors.primary,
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

class _MenuRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String? detail;
  final VoidCallback onTap;

  const _MenuRow({
    required this.icon,
    required this.label,
    this.detail,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final detail = this.detail;
    return Material(
      color: Colors.transparent,
      child: ListTile(
        contentPadding: EdgeInsets.zero,
        leading: IconTile(icon, size: 40),
        title: Text(label),
        subtitle: detail == null ? null : Text(detail),
        trailing: const Icon(AppIcons.chevronRightRounded),
        onTap: onTap,
      ),
    );
  }
}

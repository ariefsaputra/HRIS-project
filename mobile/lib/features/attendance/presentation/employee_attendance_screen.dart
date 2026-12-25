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

class EmployeeAttendanceScreen extends StatefulWidget {
  final String? tenantId;
  final EmployeeDashboardRepository? todayRepository;
  final AttendanceHistoryRepository? historyRepository;
  final AttendanceClockRepository? clockRepository;
  final AttendanceCamera? camera;
  final DeviceLocationService? locationService;
  final VoidCallback? onAttendanceChanged;

  /// Naikkan nilainya untuk membuka riwayat dari luar layar ini.
  final int historyRequestVersion;

  const EmployeeAttendanceScreen({
    super.key,
    this.tenantId,
    this.todayRepository,
    this.historyRepository,
    this.clockRepository,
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
  Future<EmployeeAttendanceToday>? _today;
  Future<AttendanceClockSession>? _session;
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
      final today = await widget.clockRepository!.recover(session);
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
    _today = tenantId == null ? null : widget.todayRepository?.today(tenantId);
    final repository = widget.clockRepository;
    _session = tenantId == null || repository == null
        ? null
        : _prepareSession(tenantId, repository);
    // Kesalahan ditampilkan FutureBuilder, termasuk bila datang lebih dulu.
    _today?.ignore();
    _session?.ignore();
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
    AttendanceGeofence? geofence,
  ) async {
    if (_busy) return;
    final generation = _generation;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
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
                geofence: geofence,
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

  Future<void> _send(AttendanceClockAttempt attempt, int generation) async {
    final repository = widget.clockRepository!;
    try {
      await repository.send(attempt);
      if (!mounted || generation != _generation) return;
      setState(() {
        _pendingAttempt = null;
        _message = attempt.action == AttendanceClockAction.clockIn
            ? 'Absensi masuk berhasil dikirim. Status dimuat ulang dari server.'
            : 'Absensi pulang berhasil dikirim. Status dimuat ulang dari server.';
        _reload();
      });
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

  Future<String?> _outsideReason() async {
    final formKey = GlobalKey<FormState>();
    var reason = '';
    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Absensi di luar area'),
        content: Form(
          key: formKey,
          child: TextFormField(
            maxLines: 4,
            maxLength: 1000,
            onChanged: (value) => reason = value,
            decoration: const InputDecoration(
              labelText: 'Alasan absensi di luar area',
            ),
            validator: (value) => value == null || value.trim().isEmpty
                ? 'Alasan wajib diisi.'
                : null,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.pop(context, reason.trim());
              }
            },
            child: const Text('Kirim absensi'),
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
    final tenantId = widget.tenantId;
    final historyRepository = widget.historyRepository;
    if (_showHistory && tenantId != null && historyRepository != null) {
      return AttendanceHistoryScreen(
        tenantId: tenantId,
        repository: historyRepository,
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
                Container(
                  height: 72,
                  decoration: const BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.vertical(
                      bottom: Radius.circular(32),
                    ),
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
                    children: [
                      const _LocationIllustration(),
                      const SizedBox(height: 12),
                      const _AttendanceCard(
                        child: Row(
                          children: [
                            _AttendanceIcon(icon: AppIcons.nearMeOutlined),
                            SizedBox(width: 14),
                            Expanded(
                              child: _CardText(
                                title: 'Lokasi kerja',
                                description:
                                    'Lokasi absensi ditentukan oleh server.',
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      _clockControls(),
                      const SizedBox(height: 24),
                      _AttendanceCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Material(
                              color: Colors.transparent,
                              child: ListTile(
                                enabled:
                                    historyRepository != null &&
                                    tenantId != null,
                                contentPadding: EdgeInsets.zero,
                                leading: const Icon(
                                  AppIcons.calendarMonthOutlined,
                                ),
                                title: const Text('Riwayat Absensi'),
                                trailing: const Icon(
                                  AppIcons.chevronRightRounded,
                                ),
                                onTap:
                                    historyRepository == null ||
                                        tenantId == null
                                    ? null
                                    : () => setState(() => _showHistory = true),
                              ),
                            ),
                            const Divider(height: 1, color: AppColors.border),
                            const _UnavailableMenuRow(
                              icon: AppIcons.editNoteRounded,
                              label: 'Pengajuan Koreksi Absensi',
                            ),
                            const Divider(height: 1, color: AppColors.border),
                            const _UnavailableMenuRow(
                              icon: AppIcons.barChartRounded,
                              label: 'Rekap Bulanan',
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'Koreksi dan rekap bulanan belum tersedia.',
                              style: TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 12,
                                height: 1.4,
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
          } else if (_session != null &&
              sessionSnapshot.hasError &&
              _pendingAttempt == null) {
            final error = sessionSnapshot.error;
            stateMessage = error is AttendanceClockException
                ? error.message
                : error is DioException
                ? attendanceTodayError(error)
                : 'Tidak dapat memeriksa kesiapan absensi. Coba muat ulang.';
          } else if (_session == null) {
            stateMessage = 'Absensi masuk dan pulang belum tersedia.';
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FilledButton.icon(
                onPressed: available && today?.canClockIn == true
                    ? () => _start(
                        session,
                        AttendanceClockAction.clockIn,
                        today!.geofence,
                      )
                    : null,
                icon: const Icon(AppIcons.cameraAltOutlined),
                label: const Text('Absensi Masuk'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(60),
                ),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: available && today?.canClockOut == true
                    ? () => _start(
                        session,
                        AttendanceClockAction.clockOut,
                        today!.geofence,
                      )
                    : null,
                icon: const Icon(AppIcons.logoutRounded),
                label: const Text('Absensi Pulang'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(56),
                ),
              ),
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
              if (_busy) const Center(child: CircularProgressIndicator()),
              if (stateMessage != null) ...[
                const SizedBox(height: 8),
                Text(stateMessage, textAlign: TextAlign.center),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _TodayPanel extends StatelessWidget {
  final Future<EmployeeAttendanceToday>? future;
  final VoidCallback onRefresh;

  const _TodayPanel({required this.future, required this.onRefresh});

  @override
  Widget build(BuildContext context) {
    if (future == null) {
      return const _AttendanceCard(
        child: _CardText(
          title: 'Jadwal belum tersedia',
          description: 'Status absensi belum tersedia',
        ),
      );
    }
    return _AttendanceCard(
      child: FutureBuilder<EmployeeAttendanceToday>(
        future: future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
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
              Text(attendanceTodayStatus(today)),
              if (today.locationName != null)
                Text('Lokasi: ${today.locationName}'),
              AttendancePunchInfo(today: today),
              TextButton(
                onPressed: onRefresh,
                child: const Text('Muat ulang status'),
              ),
            ],
          );
        },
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
        child: CircleAvatar(
          radius: 76,
          backgroundColor: AppColors.successBackground,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Padding(
                padding: EdgeInsets.only(top: 36),
                child: Icon(
                  AppIcons.mapOutlined,
                  size: 78,
                  color: AppColors.sage,
                ),
              ),
              Padding(
                padding: EdgeInsets.only(bottom: 28),
                child: Icon(
                  AppIcons.locationOnRounded,
                  size: 68,
                  color: AppColors.primary,
                ),
              ),
            ],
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
        Text(
          title,
          style: const TextStyle(
            fontFamily: AppTypography.headingFont,
            color: AppColors.textPrimary,
            fontSize: 15,
            fontWeight: FontWeight.w700,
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

class _UnavailableMenuRow extends StatelessWidget {
  final IconData icon;
  final String label;

  const _UnavailableMenuRow({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      enabled: false,
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon, color: AppColors.textDisabled),
      title: Text(label, style: const TextStyle(fontSize: 14)),
      trailing: const Icon(AppIcons.chevronRightRounded),
    );
  }
}

class _AttendanceCard extends StatelessWidget {
  final Widget child;

  const _AttendanceCard({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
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
      child: child,
    );
  }
}

class _AttendanceIcon extends StatelessWidget {
  final IconData icon;

  const _AttendanceIcon({required this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 52,
      height: 52,
      decoration: BoxDecoration(
        color: AppColors.successBackground,
        borderRadius: BorderRadius.circular(15),
      ),
      child: Icon(icon, color: AppColors.primary, size: 28),
    );
  }
}

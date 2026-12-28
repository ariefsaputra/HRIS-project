import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../attendance_admin/data/location_picker_services.dart';
import '../../dashboard/data/employee_dashboard_repository.dart';
import 'attendance_location_map.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/load_failure.dart';
import '../../../core/widgets/reveal.dart';
import '../../../core/widgets/state_visuals.dart';

class AttendanceLocationConfirmation {
  final DeviceLocation location;
  final String? outsideReason;

  const AttendanceLocationConfirmation(this.location, this.outsideReason);
}

/// Menampilkan posisi karyawan sebelum absensi dikirim.
class AttendanceLocationScreen extends StatefulWidget {
  final DeviceLocationService locationService;
  final List<AttendanceGeofence> geofences;
  final String title;

  /// Server menolak lokasi yang terlalu lama (bawaan 120 detik), jadi posisi
  /// yang lebih tua dari ini diambil ulang sebelum dikirim.
  final Duration maxAge;

  const AttendanceLocationScreen({
    super.key,
    required this.locationService,
    required this.geofences,
    required this.title,
    this.maxAge = const Duration(seconds: 60),
  });

  @override
  State<AttendanceLocationScreen> createState() =>
      _AttendanceLocationScreenState();
}

class _AttendanceLocationScreenState extends State<AttendanceLocationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _reason = TextEditingController();
  final _maps = OverpassPlaceService();
  DeviceLocation? _location;
  Stopwatch? _age;
  String? _message;
  bool _locating = false;

  @override
  void initState() {
    super.initState();
    _locate();
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<bool> _locate() async {
    setState(() {
      _locating = true;
      _message = null;
    });
    DeviceLocation? location;
    String? message;
    try {
      location = await widget.locationService.currentLocation();
    } on LocationPickerException catch (error) {
      message = error.message;
    }
    if (!mounted) return false;
    setState(() {
      _locating = false;
      _message = message;
      if (location != null) {
        _location = location;
        _age = Stopwatch()..start();
      }
    });
    return location != null;
  }

  bool _isOutside(DeviceLocation location) =>
      widget.geofences.isNotEmpty &&
      !widget.geofences.any((area) => area.contains(location.point));

  /// Alasan posisi ini pasti ditolak server, atau null bila bisa dikirim.
  String? _locationProblem(DeviceLocation location) {
    final accuracy = location.accuracy;
    if (accuracy == null || accuracy <= 0) {
      return 'Akurasi GPS tidak tersedia. Perbarui lokasi.';
    }
    final limit = widget.geofences.firstOrNull?.maxAccuracyMeters;
    if (limit != null && accuracy > limit) {
      return 'Akurasi GPS belum cukup (batas ${limit.round()} m). Pindah ke '
          'area terbuka, lalu perbarui lokasi.';
    }
    final areas = widget.geofences.where(
      (area) => area.contains(location.point),
    );
    if (areas.length > 1) {
      return 'Posisi Anda berada di lebih dari satu area absensi. Pindah ke '
          'titik yang hanya masuk satu area, lalu perbarui lokasi.';
    }
    return null;
  }

  Future<void> _submit() async {
    final previous = _location;
    if (_locating || previous == null) return;
    if (_formKey.currentState?.validate() == false) return;
    if (_age!.elapsed >= widget.maxAge) {
      if (!await _locate() || !mounted) return;
      final current = _location!;
      if (_locationProblem(current) != null) return;
      if (_isOutside(current) != _isOutside(previous)) {
        setState(
          () => _message =
              'Posisi Anda berubah. Periksa kembali sebelum '
              'mengirim.',
        );
        return;
      }
    }
    final location = _location!;
    Navigator.of(context).pop(
      AttendanceLocationConfirmation(
        location,
        _isOutside(location) ? _reason.text.trim() : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final location = _location;
    final problem = location == null ? null : _locationProblem(location);
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: Text(widget.title)),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (location != null) ...[
                    ClipRRect(
                      borderRadius: AppRadius.card,
                      child: AttendanceLocationMap(
                        styleUrl: _maps.mapStyleUrl,
                        point: location.point,
                        geofences: widget.geofences,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Reveal(
                      child: _LocationSummary(
                        location: location,
                        geofence: nearestGeofence(
                          widget.geofences,
                          location.point,
                        ),
                      ),
                    ),
                  ],
                  if (_locating) ...[
                    const SizedBox(height: 16),
                    const Center(
                      child: PulseRings(
                        size: 132,
                        repeating: true,
                        child: IconTile(AppIcons.locationOnRounded, size: 64),
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Mengambil lokasi GPS...',
                      textAlign: TextAlign.center,
                    ),
                  ],
                  if ((_message ?? problem) != null) ...[
                    const SizedBox(height: 12),
                    InlineNotice.error((_message ?? problem)!),
                  ],
                  if (location != null && _isOutside(location)) ...[
                    const SizedBox(height: 16),
                    Form(
                      key: _formKey,
                      child: TextFormField(
                        controller: _reason,
                        minLines: 2,
                        maxLines: 4,
                        maxLength: 1000,
                        decoration: const InputDecoration(
                          labelText: 'Alasan absensi di luar area',
                          alignLabelWithHint: true,
                        ),
                        validator: (value) => (value ?? '').trim().isEmpty
                            ? 'Alasan wajib diisi.'
                            : null,
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  OutlinedButton.icon(
                    onPressed: _locating ? null : _locate,
                    icon: const Icon(AppIcons.gpsFixed),
                    label: const Text('Perbarui lokasi'),
                  ),
                  const SizedBox(height: 10),
                  FilledButton(
                    onPressed: location == null || _locating || problem != null
                        ? null
                        : _submit,
                    child: const Text('Kirim absensi'),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Peta dimuat dari ${_maps.mapProvider}. Area peta yang '
                    'terlihat dan alamat IP perangkat dikirim ke layanan '
                    'tersebut.',
                    style: AppTypography.caption,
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

class _LocationSummary extends StatelessWidget {
  final DeviceLocation location;
  final AttendanceGeofence? geofence;

  const _LocationSummary({required this.location, required this.geofence});

  @override
  Widget build(BuildContext context) {
    final area = geofence;
    final outside = area != null && !area.contains(location.point);
    final accuracy = location.accuracy;
    return AppCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconTile(
            AppIcons.locationOnRounded,
            color: outside ? AppColors.errorDeep : AppColors.primary,
            background: outside ? AppColors.errorBackground : AppColors.mint,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  area == null
                      ? 'Area kantor tidak tersedia'
                      : outside
                      ? 'Anda di luar area absensi'
                      : 'Anda di dalam area absensi',
                  style: AppTypography.cardTitle.copyWith(
                    color: outside ? AppColors.errorDeep : null,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  area == null
                      ? 'Server akan memeriksa lokasi Anda saat absensi dikirim.'
                      : 'Jarak ke ${area.name ?? 'titik kantor'}: '
                            '${formatDistance(area.distanceTo(location.point))} '
                            '(radius ${formatDistance(area.radiusMeters)})',
                ),
                if (accuracy != null && accuracy > 0)
                  Text('Akurasi GPS: ±${accuracy.ceil()} m'),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

String formatDistance(double meters) => meters < 1000
    ? '${meters.round()} m'
    : '${(meters / 1000).toStringAsFixed(1).replaceAll('.', ',')} km';

import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/location/device_location_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../dashboard/data/employee_dashboard_repository.dart';

/// Peta hanya-lihat: titik karyawan dan area absensi.
class AttendanceLocationMap extends StatefulWidget {
  final String? styleUrl;
  final GeoPoint point;
  final List<AttendanceGeofence> geofences;

  const AttendanceLocationMap({
    super.key,
    required this.styleUrl,
    required this.point,
    required this.geofences,
  });

  @override
  State<AttendanceLocationMap> createState() => _AttendanceLocationMapState();
}

class _AttendanceLocationMapState extends State<AttendanceLocationMap> {
  MapLibreMapController? _controller;
  Circle? _marker;
  Timer? _timer;
  bool _loaded = false;
  bool _failed = false;

  bool get _available =>
      widget.styleUrl != null &&
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  @override
  void initState() {
    super.initState();
    if (_available) {
      _timer = Timer(const Duration(seconds: 20), () {
        if (mounted && !_loaded) setState(() => _failed = true);
      });
    }
  }

  @override
  void didUpdateWidget(covariant AttendanceLocationMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.point != widget.point && _loaded) _guard(_showPoint);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _guard(Future<void> Function() action) async {
    try {
      await action();
    } on PlatformException {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _draw() async {
    final controller = _controller;
    if (controller == null) return;
    for (final geofence in widget.geofences) {
      final ring = geofenceRing(
        geofence,
      ).map((point) => LatLng(point.latitude, point.longitude)).toList();
      await controller.addFill(
        FillOptions(
          geometry: [ring],
          fillColor: '#174E40',
          fillOutlineColor: '#174E40',
          fillOpacity: 0.18,
        ),
      );
      await controller.addLine(
        LineOptions(geometry: ring, lineColor: '#174E40', lineWidth: 2),
      );
    }
    _marker = null;
    await _showPoint();
  }

  Future<void> _showPoint() async {
    final controller = _controller;
    if (controller == null) return;
    final target = LatLng(widget.point.latitude, widget.point.longitude);
    final marker = _marker;
    if (marker == null) {
      _marker = await controller.addCircle(
        CircleOptions(
          geometry: target,
          circleRadius: 9,
          circleColor: '#1A73E8',
          circleStrokeColor: '#FFFFFF',
          circleStrokeWidth: 3,
        ),
      );
    } else {
      await controller.updateCircle(marker, CircleOptions(geometry: target));
    }

    final geofence = nearestGeofence(widget.geofences, widget.point);
    if (geofence == null) {
      await controller.animateCamera(CameraUpdate.newLatLngZoom(target, 16));
      return;
    }
    final points = [...geofenceRing(geofence), widget.point];
    final latitudes = points.map((point) => point.latitude);
    final longitudes = points.map((point) => point.longitude);
    await controller.animateCamera(
      CameraUpdate.newLatLngBounds(
        LatLngBounds(
          southwest: LatLng(latitudes.reduce(min), longitudes.reduce(min)),
          northeast: LatLng(latitudes.reduce(max), longitudes.reduce(max)),
        ),
        left: 32,
        top: 32,
        right: 32,
        bottom: 32,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_available || _failed) {
      return const Text(
        'Peta tidak dapat ditampilkan. Absensi tetap bisa dikirim.',
        style: TextStyle(color: AppColors.textSecondary),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: SizedBox(
        height: 280,
        child: Stack(
          children: [
            MapLibreMap(
              styleString: widget.styleUrl!,
              initialCameraPosition: CameraPosition(
                target: LatLng(widget.point.latitude, widget.point.longitude),
                zoom: 16,
              ),
              // Titik karyawan harus berada di atas area kantor.
              annotationOrder: const [
                AnnotationType.fill,
                AnnotationType.line,
                AnnotationType.symbol,
                AnnotationType.circle,
              ],
              onMapCreated: (controller) => _controller = controller,
              onStyleLoadedCallback: () {
                if (!mounted) return;
                _timer?.cancel();
                setState(() => _loaded = true);
                _guard(_draw);
              },
              gestureRecognizers: {
                Factory<OneSequenceGestureRecognizer>(
                  () => EagerGestureRecognizer(),
                ),
              },
            ),
            if (!_loaded) const Center(child: CircularProgressIndicator()),
          ],
        ),
      ),
    );
  }
}

/// Area yang memuat titik ini, atau yang batasnya paling dekat.
AttendanceGeofence? nearestGeofence(
  List<AttendanceGeofence> geofences,
  GeoPoint point,
) {
  double gap(AttendanceGeofence area) =>
      area.distanceTo(point) - area.radiusMeters;
  return geofences.isEmpty
      ? null
      : geofences.reduce((a, b) => gap(b) < gap(a) ? b : a);
}

/// Lingkaran area sebagai poligon tertutup, karena radius lingkaran MapLibre
/// memakai piksel dan bukan meter.
List<GeoPoint> geofenceRing(AttendanceGeofence geofence, {int segments = 64}) {
  final latitude = geofence.radiusMeters / 6371008.8 * 180 / pi;
  final longitude =
      latitude / max(cos(geofence.center.latitude * pi / 180), 0.000001);
  return [
    for (var index = 0; index <= segments; index++)
      GeoPoint(
        geofence.center.latitude +
            latitude * sin(2 * pi * (index % segments) / segments),
        geofence.center.longitude +
            longitude * cos(2 * pi * (index % segments) / segments),
      ),
  ];
}

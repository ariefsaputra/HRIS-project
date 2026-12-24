import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../data/location_picker_services.dart';

class WorkLocationMap extends StatefulWidget {
  final String? styleUrl;
  final GeoPoint? point;
  final int focusRevision;
  final ValueChanged<GeoPoint> onSelect;

  const WorkLocationMap({
    super.key,
    required this.styleUrl,
    required this.point,
    required this.focusRevision,
    required this.onSelect,
  });

  @override
  State<WorkLocationMap> createState() => _WorkLocationMapState();
}

class _WorkLocationMapState extends State<WorkLocationMap> {
  MapLibreMapController? _controller;
  GeoPoint? _center;
  Timer? _timer;
  bool _loaded = false;
  bool _failed = false;
  int _attempt = 0;

  bool get _supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  @override
  void initState() {
    super.initState();
    if (widget.styleUrl != null && _supported) _startTimeout();
  }

  void _startTimeout() {
    _timer?.cancel();
    _timer = Timer(const Duration(seconds: 20), () {
      if (mounted && !_loaded) setState(() => _failed = true);
    });
  }

  @override
  void didUpdateWidget(covariant WorkLocationMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.focusRevision != oldWidget.focusRevision &&
        widget.point != null) {
      _moveTo(widget.point!);
    }
  }

  Future<void> _moveTo(GeoPoint point) async {
    final controller = _controller;
    if (controller == null) return;
    try {
      await controller.animateCamera(
        CameraUpdate.newLatLngZoom(LatLng(point.latitude, point.longitude), 16),
      );
    } on PlatformException {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.styleUrl == null) {
      return const Text(
        'Peta belum dikonfigurasi. Siapkan URL Overpass untuk menampilkan peta.',
      );
    }
    if (!_supported) {
      return const Text('Peta hanya tersedia di Android dan iOS.');
    }
    final initial = widget.point ?? const GeoPoint(0, 0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 320,
          child: Stack(
            children: [
              MapLibreMap(
                key: ValueKey(_attempt),
                styleString: widget.styleUrl!,
                initialCameraPosition: CameraPosition(
                  target: LatLng(initial.latitude, initial.longitude),
                  zoom: widget.point == null ? 2 : 16,
                ),
                trackCameraPosition: true,
                onMapCreated: (controller) => _controller = controller,
                onStyleLoadedCallback: () {
                  if (!mounted) return;
                  _timer?.cancel();
                  setState(() {
                    _loaded = true;
                    _failed = false;
                    _center = widget.point ?? initial;
                  });
                  if (widget.point != null) _moveTo(widget.point!);
                },
                onCameraMove: (camera) {
                  _center = GeoPoint(
                    camera.target.latitude,
                    camera.target.longitude,
                  );
                },
                onMapClick: (_, point) {
                  if (!_loaded) return;
                  widget.onSelect(GeoPoint(point.latitude, point.longitude));
                  _moveTo(GeoPoint(point.latitude, point.longitude));
                },
                gestureRecognizers: {
                  Factory<OneSequenceGestureRecognizer>(
                    () => EagerGestureRecognizer(),
                  ),
                },
              ),
              if (_loaded)
                IgnorePointer(
                  child: Center(
                    child: Transform.translate(
                      offset: const Offset(0, -18),
                      child: const Icon(
                        AppIcons.locationOnRounded,
                        color: AppColors.error,
                        size: 36,
                      ),
                    ),
                  ),
                ),
              if (!_loaded && !_failed)
                const Center(child: CircularProgressIndicator()),
              if (_failed)
                Center(
                  child: ColoredBox(
                    color: AppColors.surface,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text(
                            'Peta tidak dapat dimuat. Periksa koneksi dan key Maps.',
                          ),
                          TextButton(
                            onPressed: () {
                              setState(() {
                                _controller = null;
                                _loaded = false;
                                _failed = false;
                                _attempt++;
                              });
                              _startTimeout();
                            },
                            child: const Text('Coba lagi'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Ketuk peta untuk memilih titik, atau geser peta lalu pilih titik tengah.',
        ),
        OutlinedButton(
          onPressed: !_loaded || _failed || _center == null
              ? null
              : () => widget.onSelect(_center!),
          child: const Text('Pilih titik tengah peta'),
        ),
      ],
    );
  }
}

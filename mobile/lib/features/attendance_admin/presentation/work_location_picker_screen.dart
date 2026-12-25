import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_icons.dart';
import '../data/location_picker_services.dart';
import 'work_location_map.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/load_failure.dart';

class SelectedWorkLocation {
  final GeoPoint point;
  final String? address;

  const SelectedWorkLocation({required this.point, this.address});
}

class WorkLocationPickerScreen extends StatefulWidget {
  final DeviceLocationService? deviceLocationService;
  final OverpassPlaceService? placeService;
  final GeoPoint? initialPoint;
  final Widget Function(
    String? styleUrl,
    GeoPoint? point,
    int focusRevision,
    ValueChanged<GeoPoint> onSelect,
  )?
  mapBuilder;

  const WorkLocationPickerScreen({
    super.key,
    this.deviceLocationService,
    this.placeService,
    this.initialPoint,
    this.mapBuilder,
  });

  @override
  State<WorkLocationPickerScreen> createState() =>
      _WorkLocationPickerScreenState();
}

class _WorkLocationPickerScreenState extends State<WorkLocationPickerScreen> {
  final _query = TextEditingController();
  late final DeviceLocationService _location =
      widget.deviceLocationService ?? DeviceLocationService();
  late final OverpassPlaceService _places =
      widget.placeService ?? OverpassPlaceService();
  DeviceLocation? _gps;
  late GeoPoint? _point = widget.initialPoint;
  String? _address;
  List<NearbyPlace> _results = const [];
  String? _locationMessage;
  String? _searchMessage;
  bool _locating = false;
  bool _searching = false;
  int _gpsRevision = 0;
  int _selectionRevision = 0;
  int _focusRevision = 0;
  bool _selectedFromGps = false;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _useDeviceLocation() async {
    final revision = ++_gpsRevision;
    final selectionRevision = _selectionRevision;
    setState(() {
      _locating = true;
      _locationMessage = null;
      _searchMessage = null;
      _results = const [];
    });
    try {
      final result = await _location.currentLocation();
      if (!mounted || revision != _gpsRevision) return;
      setState(() {
        _gps = result;
        if (selectionRevision == _selectionRevision) {
          _point = result.point;
          _address = null;
          _selectedFromGps = true;
          _focusRevision++;
        } else {
          _locationMessage = 'Titik telah diubah; hasil GPS tidak diterapkan.';
        }
      });
      if (_places.isConfigured) await _search();
    } on LocationPickerException catch (error) {
      if (mounted && revision == _gpsRevision) {
        setState(() => _locationMessage = error.message);
      }
    } finally {
      if (mounted && revision == _gpsRevision) {
        setState(() => _locating = false);
      }
    }
  }

  void _selectPoint(GeoPoint point, {String? address, bool focus = false}) {
    if (!validCoordinates(point.latitude, point.longitude)) {
      setState(() => _locationMessage = 'Koordinat titik tidak valid.');
      return;
    }
    setState(() {
      _selectionRevision++;
      _point = point;
      _address = address;
      _selectedFromGps = false;
      _locationMessage = null;
      if (focus) _focusRevision++;
    });
  }

  Future<void> _search() async {
    final center = _gps?.point;
    if (center == null) return;
    final revision = _gpsRevision;
    FocusScope.of(context).unfocus();
    setState(() {
      _searching = true;
      _searchMessage = null;
      _results = const [];
    });
    try {
      final results = await _places.nearby(center, name: _query.text);
      if (!mounted || revision != _gpsRevision) return;
      setState(() {
        _results = results;
        if (results.isEmpty) _searchMessage = 'Tempat tidak ditemukan.';
      });
    } on LocationPickerException catch (error) {
      if (mounted) setState(() => _searchMessage = error.message);
    } on DioException {
      if (mounted) {
        setState(
          () => _searchMessage =
              'Pencarian gagal. Periksa koneksi atau layanan Overpass.',
        );
      }
    } on FormatException catch (error) {
      if (mounted) setState(() => _searchMessage = error.message);
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Pilih lokasi kerja')),
    body: SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Pilih titik di peta atau gunakan GPS saat berada di lokasi kerja. '
              'Area peta dan pencarian tempat dikirim ke Overpass.',
              style: AppTypography.caption,
            ),
            const SizedBox(height: 12),
            widget.mapBuilder?.call(
                  _places.mapStyleUrl,
                  _point,
                  _focusRevision,
                  (point) => _selectPoint(point),
                ) ??
                WorkLocationMap(
                  styleUrl: _places.mapStyleUrl,
                  point: _point,
                  focusRevision: _focusRevision,
                  onSelect: _selectPoint,
                ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _locating ? null : _useDeviceLocation,
              icon: const Icon(AppIcons.gpsFixed),
              label: Text(_locating ? 'Mencari GPS...' : 'Gunakan lokasi GPS'),
            ),
            if (_locationMessage != null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: InlineNotice.error(_locationMessage!),
              ),
            const SizedBox(height: 12),
            TextField(
              controller: _query,
              enabled: _gps != null && _places.isConfigured && !_searching,
              onSubmitted: (_) => _search(),
              decoration: const InputDecoration(
                labelText: 'Filter nama tempat (opsional)',
                prefixIcon: Icon(AppIcons.searchRounded),
              ),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _gps == null || !_places.isConfigured || _searching
                  ? null
                  : _search,
              icon: const Icon(AppIcons.searchRounded),
              label: Text(_searching ? 'Mencari...' : 'Cari tempat terdekat'),
            ),
            if (!_places.isConfigured)
              const Text(
                'Overpass belum dikonfigurasi. Hubungi administrator untuk menyiapkan URL Overpass.',
                style: AppTypography.caption,
              ),
            if (_searchMessage != null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: InlineNotice.error(_searchMessage!),
              ),
            for (final place in _results)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const IconTile(AppIcons.locationOnOutlined, size: 40),
                title: Text(
                  place.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: place.address == null ? null : Text(place.address!),
                onTap: () => _selectPoint(
                  place.point,
                  address: place.address,
                  focus: true,
                ),
              ),
            const SizedBox(height: 8),
            Text(
              _point == null
                  ? 'Belum ada titik dipilih.'
                  : 'Titik: ${_point!.latitude.toStringAsFixed(7)}, ${_point!.longitude.toStringAsFixed(7)}',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            if (_selectedFromGps && _gps != null)
              Text(
                _gps!.accuracy == null
                    ? 'Akurasi GPS tidak tersedia.'
                    : 'Perkiraan akurasi GPS: ${_gps!.accuracy!.toStringAsFixed(0)} m',
              ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _point == null || _locating
                  ? null
                  : () => Navigator.of(context).pop(
                      SelectedWorkLocation(point: _point!, address: _address),
                    ),
              child: const Text('Gunakan titik ini'),
            ),
          ],
        ),
      ),
    ),
  );
}

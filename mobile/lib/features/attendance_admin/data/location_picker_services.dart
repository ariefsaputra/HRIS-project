import 'package:dio/dio.dart';
import '../../../core/location/device_location_service.dart';

export '../../../core/location/device_location_service.dart';

class NearbyPlace {
  final String name;
  final String? address;
  final GeoPoint point;

  const NearbyPlace({required this.name, this.address, required this.point});
}

class OverpassPlaceService {
  static const defaultBaseUrl = String.fromEnvironment('OVERPASS_BASE_URL');

  /// Keyless map used while Overpass is not configured. It has no SLA.
  static const freeMapStyleUrl =
      'https://tiles.openfreemap.org/styles/positron';

  final String baseUrl;
  final Dio _dio;

  OverpassPlaceService({this.baseUrl = defaultBaseUrl, Dio? dio})
    : _dio =
          dio ?? Dio(BaseOptions(connectTimeout: const Duration(seconds: 15)));

  bool get isConfigured {
    final uri = Uri.tryParse(baseUrl);
    return uri != null &&
        uri.scheme == 'https' &&
        uri.host.isNotEmpty &&
        uri.userInfo.isEmpty &&
        !uri.hasQuery &&
        !uri.hasFragment;
  }

  String get mapProvider => isConfigured ? 'Overpass' : 'OpenFreeMap';

  String get mapStyleUrl {
    if (!isConfigured) return freeMapStyleUrl;
    final base = baseUrl.endsWith('/') ? baseUrl : '$baseUrl/';
    return Uri.parse(base).resolve('maps/styles/light.json').toString();
  }

  static String buildQuery(GeoPoint center, String? name) {
    final trimmed = name?.trim() ?? '';
    final filter = trimmed.isEmpty
        ? '["name"]'
        : '["name"~"${_escape(trimmed)}",i]';
    final radius = trimmed.isEmpty ? 200 : 1500;
    return '[out:json][timeout:15];'
        'nwr(around:$radius,${center.latitude},${center.longitude})$filter;'
        'out center 20;';
  }

  static String _escape(String value) => value
      .replaceAllMapped(
        RegExp(r'[\\^$.|?*+()\[\]{}]'),
        (match) => '\\\\${match[0]}',
      )
      .replaceAll('"', r'\"');

  Future<List<NearbyPlace>> nearby(GeoPoint center, {String? name}) async {
    if (!isConfigured) {
      throw const LocationPickerException(
        'Pencarian tempat belum tersedia. Pilih titik di peta atau gunakan GPS.',
      );
    }
    final base = baseUrl.endsWith('/') ? baseUrl : '$baseUrl/';
    final response = await _dio.postUri<Object?>(
      Uri.parse(base).resolve('interpreter'),
      data: {'data': buildQuery(center, name)},
      options: Options(
        contentType: Headers.formUrlEncodedContentType,
        headers: {'Accept': 'application/json'},
        followRedirects: false,
        sendTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 20),
      ),
    );
    final data = response.data;
    if (data is! Map<String, dynamic> || data['elements'] is! List) {
      throw const FormatException('Respons Overpass tidak valid.');
    }
    final places = <NearbyPlace>[];
    for (final element in data['elements'] as List) {
      if (element is! Map<String, dynamic>) {
        throw const FormatException('Hasil Overpass tidak valid.');
      }
      final tags = element['tags'];
      final source = element['center'] is Map<String, dynamic>
          ? element['center'] as Map<String, dynamic>
          : element;
      final lat = source['lat'];
      final lon = source['lon'];
      if (tags is! Map<String, dynamic> ||
          tags['name'] is! String ||
          lat is! num ||
          lon is! num ||
          !validCoordinates(lat.toDouble(), lon.toDouble())) {
        continue;
      }
      final parts = [
        tags['addr:street'],
        tags['addr:housenumber'],
        tags['addr:city'],
      ].whereType<String>().where((part) => part.trim().isNotEmpty);
      places.add(
        NearbyPlace(
          name: (tags['name'] as String).trim(),
          address: parts.isEmpty ? null : parts.join(', '),
          point: GeoPoint(lat.toDouble(), lon.toDouble()),
        ),
      );
    }
    return places;
  }
}

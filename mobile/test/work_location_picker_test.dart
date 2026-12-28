import 'dart:async';
import 'dart:convert';

import 'package:absensi/features/attendance_admin/data/admin_attendance_configuration_repository.dart';
import 'package:absensi/features/attendance_admin/data/location_picker_services.dart';
import 'package:absensi/features/attendance_admin/presentation/attendance_setup_screen.dart';
import 'package:absensi/features/attendance_admin/presentation/work_location_picker_screen.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late GeolocatorPlatform original;

  setUp(() => original = GeolocatorPlatform.instance);
  tearDown(() => GeolocatorPlatform.instance = original);

  test('GPS handles disabled services and denied permissions', () async {
    final platform = _Geolocator()..enabled = false;
    GeolocatorPlatform.instance = platform;
    final service = DeviceLocationService();
    await expectLater(
      service.currentLocation(),
      throwsA(
        isA<LocationPickerException>().having(
          (e) => e.message,
          'message',
          contains('nonaktif'),
        ),
      ),
    );
    platform.enabled = true;
    platform.permission = LocationPermission.denied;
    platform.requestedPermission = LocationPermission.deniedForever;
    await expectLater(
      service.currentLocation(),
      throwsA(
        isA<LocationPickerException>().having(
          (e) => e.message,
          'message',
          contains('permanen'),
        ),
      ),
    );
    expect(platform.positionRequests, 0);
  });

  test('GPS returns the actual position', () async {
    final platform = _Geolocator();
    GeolocatorPlatform.instance = platform;
    final result = await DeviceLocationService().currentLocation();
    expect(result.point, const GeoPoint(-6.2, 106.8));
    expect(result.accuracy, isNull);
    expect(platform.positionRequests, 1);
  });

  test('Overpass query escapes the name and parses places', () async {
    final adapter = _OverpassAdapter();
    final service = OverpassPlaceService(
      baseUrl: 'https://api.overpass.ch/v1/key',
      dio: Dio()..httpClientAdapter = adapter,
    );
    final places = await service.nearby(
      const GeoPoint(-6.2, 106.8),
      name: 'A"B.(c)',
    );
    expect(places, hasLength(2));
    expect(places.first.name, 'Kantor');
    expect(places.first.address, 'Jl. Sudirman, 1, Jakarta');
    expect(places.last.point, const GeoPoint(-6.21, 106.81));
    expect(
      adapter.request!.uri.toString(),
      'https://api.overpass.ch/v1/key/interpreter',
    );
    expect(adapter.request!.headers.containsKey('Authorization'), isFalse);
    expect(adapter.request!.followRedirects, isFalse);
    final data =
        (adapter.request!.data as Map<String, dynamic>)['data'] as String;
    expect(data, contains('around:1500,-6.2,106.8'));
    expect(data, contains(r'["name"~"A\"B\\.\\(c\\)",i]'));
    expect(OverpassPlaceService(baseUrl: '').isConfigured, isFalse);
    expect(
      OverpassPlaceService(baseUrl: 'http://x.test').isConfigured,
      isFalse,
    );
    expect(
      service.mapStyleUrl,
      'https://api.overpass.ch/v1/key/maps/styles/light.json',
    );
    expect(service.mapProvider, 'Overpass');
    final unconfigured = OverpassPlaceService(baseUrl: '');
    expect(
      unconfigured.mapStyleUrl,
      'https://tiles.openfreemap.org/styles/positron',
    );
    expect(unconfigured.mapProvider, 'OpenFreeMap');
    adapter.malformed = true;
    await expectLater(
      service.nearby(const GeoPoint(-6.2, 106.8)),
      throwsFormatException,
    );
  });

  testWidgets('map selection is confirmed and clears a previous address', (
    tester,
  ) async {
    SelectedWorkLocation? result;
    GeolocatorPlatform.instance = _Geolocator();
    final service = OverpassPlaceService(
      baseUrl: 'https://api.overpass.ch/v1/key',
      dio: Dio()..httpClientAdapter = _OverpassAdapter(),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                result = await Navigator.of(context).push<SelectedWorkLocation>(
                  MaterialPageRoute(
                    builder: (_) => WorkLocationPickerScreen(
                      placeService: service,
                      mapBuilder: (style, point, revision, select) {
                        expect(
                          style,
                          'https://api.overpass.ch/v1/key/maps/styles/light.json',
                        );
                        return TextButton(
                          onPressed: () => select(const GeoPoint(-6.3, 106.9)),
                          child: const Text('Titik peta uji'),
                        );
                      },
                    ),
                  ),
                );
              },
              child: const Text('Buka'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Buka'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gunakan lokasi GPS'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Kantor'));
    await tester.tap(find.text('Kantor'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Titik peta uji'));
    await tester.tap(find.text('Titik peta uji'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Gunakan titik ini'));
    await tester.tap(find.text('Gunakan titik ini'));
    await tester.pumpAndSettle();
    expect(result?.point, const GeoPoint(-6.3, 106.9));
    expect(result?.address, isNull);
  });

  testWidgets('a pending GPS fix does not overwrite a map selection', (
    tester,
  ) async {
    final gps = _PendingLocation();
    SelectedWorkLocation? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                result = await Navigator.of(context).push<SelectedWorkLocation>(
                  MaterialPageRoute(
                    builder: (_) => WorkLocationPickerScreen(
                      deviceLocationService: gps,
                      placeService: OverpassPlaceService(baseUrl: ''),
                      mapBuilder: (_, _, _, select) => TextButton(
                        onPressed: () => select(const GeoPoint(-6.3, 106.9)),
                        child: const Text('Titik peta uji'),
                      ),
                    ),
                  ),
                );
              },
              child: const Text('Buka'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Buka'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gunakan lokasi GPS'));
    await tester.pump();
    await tester.tap(find.text('Titik peta uji'));
    gps.result.complete(const DeviceLocation(GeoPoint(-6.2, 106.8), 5));
    await tester.pumpAndSettle();
    expect(find.textContaining('hasil GPS tidak diterapkan'), findsOneWidget);
    await tester.ensureVisible(find.text('Gunakan titik ini'));
    await tester.tap(find.text('Gunakan titik ini'));
    await tester.pumpAndSettle();
    expect(result?.point, const GeoPoint(-6.3, 106.9));
  });

  testWidgets('GPS point is confirmed explicitly and a place can be chosen', (
    tester,
  ) async {
    SelectedWorkLocation? result;
    GeolocatorPlatform.instance = _Geolocator();
    final adapter = _OverpassAdapter();
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                result = await Navigator.of(context).push<SelectedWorkLocation>(
                  MaterialPageRoute(
                    builder: (_) => WorkLocationPickerScreen(
                      placeService: OverpassPlaceService(
                        baseUrl: 'https://api.overpass.ch/v1/key',
                        dio: Dio()..httpClientAdapter = adapter,
                      ),
                    ),
                  ),
                );
              },
              child: const Text('Buka'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Buka'));
    await tester.pumpAndSettle();
    expect(find.text('Belum ada titik dipilih.'), findsOneWidget);
    await tester.tap(find.text('Gunakan lokasi GPS'));
    await tester.pumpAndSettle();
    expect(adapter.request, isNotNull);
    expect(
      find.textContaining('Titik: -6.2000000, 106.8000000'),
      findsOneWidget,
    );
    await tester.ensureVisible(find.text('Kantor'));
    await tester.tap(find.text('Kantor'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Gunakan titik ini'));
    await tester.tap(find.text('Gunakan titik ini'));
    await tester.pumpAndSettle();
    expect(result?.address, 'Jl. Sudirman, 1, Jakarta');
    expect(result?.point, const GeoPoint(-6.2001, 106.8001));
  });

  testWidgets('GPS works and search is disabled when Overpass is not set', (
    tester,
  ) async {
    GeolocatorPlatform.instance = _Geolocator();
    await tester.pumpWidget(
      MaterialApp(
        home: WorkLocationPickerScreen(
          placeService: OverpassPlaceService(baseUrl: ''),
        ),
      ),
    );
    expect(
      find.textContaining('Pencarian tempat belum tersedia'),
      findsOneWidget,
    );
    await tester.tap(find.text('Gunakan lokasi GPS'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Titik: -6.2000000'), findsOneWidget);
    expect(
      tester
          .widget<OutlinedButton>(
            find.widgetWithText(OutlinedButton, 'Cari tempat terdekat'),
          )
          .onPressed,
      isNull,
    );
  });

  testWidgets('confirmed GPS coordinates are sent when creating a location', (
    tester,
  ) async {
    GeolocatorPlatform.instance = _Geolocator();
    final adapter = _LocationAdapter();
    await tester.pumpWidget(
      MaterialApp(
        home: AttendanceSetupScreen(
          kind: AttendanceSetupKind.location,
          tenantId: 'tenant-1',
          repository: AdminAttendanceConfigurationRepository(
            Dio()..httpClientAdapter = adapter,
          ),
          locationsWithoutTimezone: const [],
          shifts: const [],
        ),
      ),
    );
    await tester.enterText(find.widgetWithText(TextFormField, 'Kode'), 'MAIN');
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nama'),
      'Kantor',
    );
    await tester.ensureVisible(find.text('Pilih lokasi di peta atau GPS'));
    await tester.tap(find.text('Pilih lokasi di peta atau GPS'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gunakan lokasi GPS'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Gunakan titik ini'));
    await tester.tap(find.text('Gunakan titik ini'));
    await tester.pumpAndSettle();
    final radius = find.widgetWithText(
      TextFormField,
      'Radius geofence (meter)',
    );
    await tester.ensureVisible(radius);
    await tester.enterText(radius, '100');
    tester.testTextInput.hide();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Simpan'));
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    final data = adapter.request!.data as Map<String, dynamic>;
    expect(data['latitude'], -6.2);
    expect(data['longitude'], 106.8);
    expect(data['geofence_radius_meters'], 100);
    expect(adapter.request!.headers['X-Tenant-ID'], 'tenant-1');
  });
}

class _PendingLocation extends DeviceLocationService {
  final result = Completer<DeviceLocation>();

  @override
  Future<DeviceLocation> currentLocation() => result.future;
}

class _Geolocator extends GeolocatorPlatform {
  bool enabled = true;
  LocationPermission permission = LocationPermission.whileInUse;
  LocationPermission requestedPermission = LocationPermission.denied;
  int positionRequests = 0;

  @override
  Future<bool> isLocationServiceEnabled() async => enabled;
  @override
  Future<LocationPermission> checkPermission() async => permission;
  @override
  Future<LocationPermission> requestPermission() async => requestedPermission;
  @override
  Future<Position> getCurrentPosition({
    LocationSettings? locationSettings,
  }) async {
    positionRequests++;
    return Position(
      latitude: -6.2,
      longitude: 106.8,
      timestamp: DateTime.utc(2026),
      accuracy: 0,
      altitude: 0,
      altitudeAccuracy: 0,
      heading: 0,
      headingAccuracy: 0,
      speed: 0,
      speedAccuracy: 0,
    );
  }
}

class _OverpassAdapter implements HttpClientAdapter {
  RequestOptions? request;
  bool malformed = false;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    request = options;
    return ResponseBody.fromString(
      jsonEncode(
        malformed
            ? {'unexpected': true}
            : {
                'elements': [
                  {
                    'type': 'node',
                    'lat': -6.2001,
                    'lon': 106.8001,
                    'tags': {
                      'name': 'Kantor',
                      'addr:street': 'Jl. Sudirman',
                      'addr:housenumber': '1',
                      'addr:city': 'Jakarta',
                    },
                  },
                  {
                    'type': 'way',
                    'center': {'lat': -6.21, 'lon': 106.81},
                    'tags': {'name': 'Gedung'},
                  },
                  {
                    'type': 'node',
                    'lat': 999,
                    'lon': 106.8,
                    'tags': {'name': 'Invalid'},
                  },
                ],
              },
      ),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class _LocationAdapter implements HttpClientAdapter {
  RequestOptions? request;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    request = options;
    return ResponseBody.fromString(
      jsonEncode({
        'data': {'id': 'location-1'},
      }),
      201,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

import 'package:absensi/core/location/device_location_service.dart';
import 'package:absensi/features/attendance/presentation/attendance_location_map.dart';
import 'package:absensi/features/attendance/presentation/attendance_location_screen.dart';
import 'package:absensi/features/dashboard/data/employee_dashboard_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _center = GeoPoint(-6.2, 106.8);
const _geofence = AttendanceGeofence(
  center: _center,
  radiusMeters: 100,
  maxAccuracyMeters: 50,
);

DeviceLocation _at(GeoPoint point, {double? accuracy = 12}) => DeviceLocation(
  point,
  accuracy,
  capturedAt: DateTime.utc(2026, 12, 3, 2),
  isMocked: false,
);

final _inside = _at(const GeoPoint(-6.2005, 106.8));
final _outside = _at(const GeoPoint(-6.21, 106.8));

/// Mengembalikan hasil berurutan; null berarti GPS gagal.
class _Locations extends DeviceLocationService {
  final List<DeviceLocation?> results;
  int calls = 0;

  _Locations(this.results);

  @override
  Future<DeviceLocation> currentLocation() async {
    calls++;
    return results.removeAt(0) ??
        (throw const LocationPickerException('GPS sedang mati.'));
  }
}

void main() {
  AttendanceLocationConfirmation? result;

  Future<void> open(
    WidgetTester tester,
    _Locations locations, {
    List<AttendanceGeofence> geofences = const [_geofence],
    Duration maxAge = const Duration(minutes: 1),
  }) async {
    result = null;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => result = await Navigator.of(context).push(
              MaterialPageRoute(
                builder: (context) => AttendanceLocationScreen(
                  locationService: locations,
                  geofences: geofences,
                  title: 'Lokasi',
                  maxAge: maxAge,
                ),
              ),
            ),
            child: const Text('Buka'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Buka'));
    await tester.pumpAndSettle();
  }

  Finder send() => find.widgetWithText(FilledButton, 'Kirim absensi');

  Future<void> tapSend(WidgetTester tester) async {
    await tester.ensureVisible(send());
    await tester.tap(send());
    await tester.pumpAndSettle();
  }

  bool canSend(WidgetTester tester) =>
      tester.widget<FilledButton>(send()).onPressed != null;

  test('distance and ring match the server radius', () {
    expect(
      distanceMeters(_center, const GeoPoint(-6.21, 106.8)),
      closeTo(1111.95, 0.1),
    );
    final ring = geofenceRing(_geofence);
    expect(ring.first.latitude, ring.last.latitude);
    expect(ring.first.longitude, ring.last.longitude);
    for (final point in ring) {
      expect(distanceMeters(_center, point), closeTo(100, 0.1));
    }
  });

  test('geofence parsing tolerates older servers and rejects bad data', () {
    expect(AttendanceGeofence.fromJson(null), isNull);
    final json = {
      'latitude': -6.2,
      'longitude': 106.8,
      'radius_meters': 100,
      'max_accuracy_meters': 50,
    };
    expect(AttendanceGeofence.fromJson(json)!.radiusMeters, 100);
    expect(
      () => AttendanceGeofence.fromJson({...json, 'latitude': 100}),
      throwsFormatException,
    );
    expect(
      () => AttendanceGeofence.fromJson({...json, 'radius_meters': null}),
      throwsFormatException,
    );

    expect(AttendanceGeofence.listFromJson({'geofence': null}), isEmpty);
    expect(AttendanceGeofence.listFromJson({'geofence': json}), hasLength(1));
    final areas = AttendanceGeofence.listFromJson({
      'geofence': null,
      'geofences': [
        {...json, 'name': 'Kantor'},
        {...json, 'name': 'Cabang'},
      ],
    });
    expect(areas.map((area) => area.name), ['Kantor', 'Cabang']);
  });

  group('with an additional location', () {
    const office = AttendanceGeofence(
      name: 'Kantor',
      center: _center,
      radiusMeters: 100,
      maxAccuracyMeters: 50,
    );
    const branch = AttendanceGeofence(
      name: 'Cabang',
      center: GeoPoint(-6.21, 106.8),
      radiusMeters: 100,
      maxAccuracyMeters: 50,
    );

    testWidgets('being inside any area needs no reason', (tester) async {
      await open(tester, _Locations([_outside]), geofences: [office, branch]);
      expect(find.text('Anda di dalam area absensi'), findsOneWidget);
      expect(find.textContaining('Jarak ke Cabang: 0 m'), findsOneWidget);
      await tapSend(tester);
      expect(result!.outsideReason, isNull);
    });

    testWidgets('outside every area shows the nearest one', (tester) async {
      await open(
        tester,
        _Locations([_at(const GeoPoint(-6.207, 106.8))]),
        geofences: [office, branch],
      );
      expect(find.text('Anda di luar area absensi'), findsOneWidget);
      expect(find.textContaining('Jarak ke Cabang: 334 m'), findsOneWidget);
      expect(find.byType(TextFormField), findsOneWidget);
    });

    testWidgets('overlapping areas block sending', (tester) async {
      await open(tester, _Locations([_inside]), geofences: [office, office]);
      expect(find.textContaining('lebih dari satu area'), findsOneWidget);
      expect(canSend(tester), isFalse);
    });
  });

  testWidgets('shows distance without a map and sends the shown location', (
    tester,
  ) async {
    await open(tester, _Locations([_inside]));
    expect(
      find.text('Peta tidak dapat ditampilkan. Absensi tetap bisa dikirim.'),
      findsOneWidget,
    );
    expect(find.text('Anda di dalam area absensi'), findsOneWidget);
    expect(
      find.text('Jarak ke titik kantor: 56 m (radius 100 m)'),
      findsOneWidget,
    );
    expect(find.text('Akurasi GPS: ±12 m'), findsOneWidget);
    await tapSend(tester);
    expect(result!.location, same(_inside));
    expect(result!.outsideReason, isNull);
  });

  testWidgets('outside the area a reason is required', (tester) async {
    await open(tester, _Locations([_outside]));
    expect(find.text('Anda di luar area absensi'), findsOneWidget);
    expect(find.textContaining('1,1 km'), findsOneWidget);
    await tapSend(tester);
    expect(find.text('Alasan wajib diisi.'), findsOneWidget);
    expect(result, isNull);
    await tester.enterText(find.byType(TextFormField), ' Kunjungan klien ');
    await tapSend(tester);
    expect(result!.outsideReason, 'Kunjungan klien');
  });

  testWidgets('missing area leaves the decision to the server', (tester) async {
    await open(tester, _Locations([_outside]), geofences: const []);
    expect(find.text('Area kantor tidak tersedia'), findsOneWidget);
    await tapSend(tester);
    expect(result!.outsideReason, isNull);
  });

  testWidgets('refresh recovers from failed and inaccurate GPS', (
    tester,
  ) async {
    await open(tester, _Locations([null, _at(_center, accuracy: 80), _inside]));
    expect(find.text('GPS sedang mati.'), findsOneWidget);
    expect(canSend(tester), isFalse);
    await tester.tap(find.text('Perbarui lokasi'));
    await tester.pumpAndSettle();
    expect(find.textContaining('batas 50 m'), findsOneWidget);
    expect(canSend(tester), isFalse);
    await tester.tap(find.text('Perbarui lokasi'));
    await tester.pumpAndSettle();
    expect(canSend(tester), isTrue);
  });

  testWidgets('an old location is refreshed before sending', (tester) async {
    final fresh = _at(const GeoPoint(-6.2004, 106.8));
    final locations = _Locations([_inside, fresh]);
    await open(tester, locations, maxAge: Duration.zero);
    await tapSend(tester);
    expect(locations.calls, 2);
    expect(result!.location, same(fresh));
  });

  testWidgets('moving outside during that refresh stops the send', (
    tester,
  ) async {
    await open(tester, _Locations([_inside, _outside]), maxAge: Duration.zero);
    await tapSend(tester);
    expect(result, isNull);
    expect(find.textContaining('Posisi Anda berubah'), findsOneWidget);
    expect(find.byType(TextFormField), findsOneWidget);
  });
}

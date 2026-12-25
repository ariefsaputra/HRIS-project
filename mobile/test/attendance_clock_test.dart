import 'dart:convert';
import 'dart:typed_data';

import 'package:absensi/core/location/device_location_service.dart';
import 'package:absensi/core/network/api_interceptors.dart';
import 'package:absensi/core/storage/secure_storage.dart';
import 'package:absensi/features/attendance/data/attendance_camera.dart';
import 'package:absensi/features/attendance/data/attendance_clock_repository.dart';
import 'package:absensi/features/dashboard/data/employee_dashboard_repository.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/test_app.dart';

class _Storage extends SecureStorage {
  String? token = 'token-original';
  bool switchTokenOnMark = false;
  final pending = <String>{};

  @override
  Future<String?> getToken() async => token;

  @override
  Future<String?> getTenantId() async => 'other-tenant';

  @override
  Future<bool> hasPendingAttendance(String tenantId, String employeeId) async =>
      pending.contains('$tenantId:$employeeId');

  @override
  Future<void> markPendingAttendance(String tenantId, String employeeId) async {
    pending.add('$tenantId:$employeeId');
    if (switchTokenOnMark) token = 'different-token';
  }

  @override
  Future<void> clearPendingAttendance(
    String tenantId,
    String employeeId,
  ) async {
    pending.remove('$tenantId:$employeeId');
  }
}

class _Adapter implements HttpClientAdapter {
  final _Storage storage;
  final requests = <RequestOptions>[];
  final bodies = <String>[];
  final outcomes = <int>[];
  bool clockedIn = false;
  bool completed = false;
  bool statusUnavailable = false;
  DateTime? onTimeFrom;
  DateTime? opensAt;
  DateTime? closesAt;

  _Adapter(this.storage);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    if (options.path == '/attendance/me/profile') {
      return _json({
        'data': {'id': 'employee-1'},
      });
    }
    if (options.path == '/attendance/me/today') {
      if (statusUnavailable) return _json({}, status: 503);
      return _json({
        'data': {
          'occurrence': clockedIn || completed
              ? {
                  'status': completed ? 'completed' : 'clocked_in',
                  'shift': {'name': 'Pagi'},
                  'work_location': {'name': 'Kantor'},
                  'clocked_in_at': '2026-12-03T02:00:00Z',
                  'clocked_out_at': completed ? '2026-12-03T10:00:00Z' : null,
                }
              : null,
          'candidate_work_date': '2026-12-03',
          'timezone': 'Asia/Jakarta',
          'can_clock_in': !clockedIn && !completed,
          'can_clock_out': clockedIn,
          'reason': completed ? 'completed' : null,
          'clock_in_opens_at': opensAt?.toUtc().toIso8601String(),
          'clock_in_closes_at': closesAt?.toUtc().toIso8601String(),
          'clock_out_on_time_from': clockedIn
              ? onTimeFrom?.toUtc().toIso8601String()
              : null,
        },
      });
    }
    if (!storage.pending.contains('tenant-1:employee-1')) {
      throw StateError('Marker must be saved before transmission.');
    }
    final bytes = <int>[];
    await for (final chunk in requestStream!) {
      bytes.addAll(chunk);
    }
    bodies.add(latin1.decode(bytes));
    final outcome = outcomes.isEmpty ? 200 : outcomes.removeAt(0);
    if (outcome == 0) {
      throw DioException(
        requestOptions: options,
        type: DioExceptionType.receiveTimeout,
      );
    }
    if (outcome == 422) {
      return _json({'code': 'OUTSIDE_GEOFENCE'}, status: 422);
    }
    if (outcome == 4222) {
      return _json({'code': 'CLOCK_IN_REASON_REQUIRED'}, status: 422);
    }
    if (outcome == 4221) {
      return _json({'code': 'EARLY_DEPARTURE_REASON_REQUIRED'}, status: 422);
    }
    if (outcome == 429) return _json({}, status: 429);
    if (outcome == 409) {
      return _json({'code': 'OCCURRENCE_ALREADY_EXISTS'}, status: 409);
    }
    if (outcome == 201) return _json({'data': {}}, status: 201);
    clockedIn = options.path.endsWith('clock-in');
    completed = !clockedIn;
    return _json({
      'data': {
        'id': 'record-1',
        'status': clockedIn ? 'clocked_in' : 'completed',
      },
    });
  }

  ResponseBody _json(Object body, {int status = 200}) =>
      ResponseBody.fromString(
        jsonEncode(body),
        status,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );

  @override
  void close({bool force = false}) {}
}

final _location = DeviceLocation(
  const GeoPoint(-6.2, 106.8),
  12,
  capturedAt: DateTime.utc(2026, 12, 3, 2),
  isMocked: false,
);

final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jRZkAAAAASUVORK5CYII=',
);

class _Camera extends AttendanceCamera {
  @override
  Future<void> cleanLostCapture() async {}

  @override
  Future<AttendanceSelfie?> capture() async => AttendanceSelfie(_png, 'png');
}

class _Location extends DeviceLocationService {
  @override
  Future<DeviceLocation> currentLocation() async => _location;
}

class _DeniedLocation extends DeviceLocationService {
  @override
  Future<DeviceLocation> currentLocation() async =>
      throw const LocationPickerException('Izin lokasi ditolak.');
}

void main() {
  late _Storage storage;
  late _Adapter adapter;
  late Dio dio;
  late AttendanceClockRepository repository;

  setUp(() {
    storage = _Storage();
    adapter = _Adapter(storage);
    dio = Dio()..httpClientAdapter = adapter;
    dio.interceptors.add(ApiInterceptors(storage));
    repository = AttendanceClockRepository(dio, storage);
  });

  AttendanceClockAttempt attempt(
    AttendanceClockSession session, [
    AttendanceClockAction action = AttendanceClockAction.clockIn,
  ]) => AttendanceClockAttempt(
    session: session,
    action: action,
    location: _location,
    selfie: Uint8List.fromList([0xff, 0xd8, 0xff, 0xd9]),
    mimeSubtype: 'jpeg',
  );

  test(
    'timeout retries identical command and key with a durable marker',
    () async {
      final session = await repository.prepare('tenant-1');
      final command = attempt(session);
      adapter.outcomes.addAll([0, 200]);
      await expectLater(
        repository.send(command),
        throwsA(isA<AttendanceClockException>()),
      );
      expect(command.isPending, isTrue);
      expect(storage.pending, contains('tenant-1:employee-1'));
      expect((await repository.prepare('tenant-1')).pending, isTrue);
      await expectLater(
        repository.send(attempt(session)),
        throwsA(isA<AttendanceClockException>()),
      );
      await repository.send(command);
      expect(storage.pending, isEmpty);
      final commands = adapter.requests
          .where((r) => r.method == 'POST')
          .toList();
      expect(commands.length, 2);
      expect(
        commands[0].headers['Idempotency-Key'],
        commands[1].headers['Idempotency-Key'],
      );
      expect(
        commands.every((r) => r.headers['X-Tenant-ID'] == 'tenant-1'),
        isTrue,
      );
      expect(
        commands.every(
          (r) => r.headers['Authorization'] == 'Bearer token-original',
        ),
        isTrue,
      );
      for (final body in adapter.bodies) {
        expect(body, contains('name="latitude"\r\n\r\n-6.2'));
        expect(
          body,
          contains('name="captured_at"\r\n\r\n2026-12-03T02:00:00.000Z'),
        );
        expect(body, contains('content-type: image/jpeg'));
      }
    },
  );

  test(
    'definitive rejection clears marker but rejection after timeout does not',
    () async {
      final session = await repository.prepare('tenant-1');
      adapter.outcomes.add(422);
      await expectLater(
        repository.send(attempt(session)),
        throwsA(isA<AttendanceClockException>()),
      );
      expect(storage.pending, isEmpty);
      final uncertain = attempt(session);
      adapter.outcomes.addAll([0, 422]);
      await expectLater(
        repository.send(uncertain),
        throwsA(isA<AttendanceClockException>()),
      );
      await expectLater(
        repository.send(uncertain),
        throwsA(isA<AttendanceClockException>()),
      );
      expect(storage.pending, isNotEmpty);
      expect(uncertain.isPending, isTrue);
    },
  );

  test(
    'outside reason is retained with the same key on uncertain retry',
    () async {
      final session = await repository.prepare('tenant-1');
      final command = attempt(session).withOutsideReason('  Tugas luar  ');
      adapter.outcomes.addAll([0, 200]);
      await expectLater(
        repository.send(command),
        throwsA(isA<AttendanceClockException>()),
      );
      await repository.send(command);
      final commands = adapter.requests
          .where((r) => r.method == 'POST')
          .toList();
      expect(
        commands[0].headers['Idempotency-Key'],
        commands[1].headers['Idempotency-Key'],
      );
      expect(
        adapter.bodies,
        everyElement(
          contains('name="outside_geofence_reason"\r\n\r\nTugas luar'),
        ),
      );
      expect(storage.pending, isEmpty);
    },
  );

  test(
    'malformed success remains pending and session changes cannot submit',
    () async {
      final session = await repository.prepare('tenant-1');
      final command = attempt(session, AttendanceClockAction.clockOut);
      adapter.outcomes.add(201);
      await expectLater(
        repository.send(command),
        throwsA(isA<AttendanceClockException>()),
      );
      expect(storage.pending, isNotEmpty);
      expect(adapter.requests.last.path, '/attendance/me/clock-out');
      storage.token = 'different-token';
      await expectLater(
        repository.send(command),
        throwsA(isA<AttendanceClockException>()),
      );
      expect(adapter.requests.where((r) => r.method == 'POST').length, 1);
      expect(storage.pending, isNotEmpty);
    },
  );

  test(
    'request keeps original authorization if session changes during send',
    () async {
      final session = await repository.prepare('tenant-1');
      storage.switchTokenOnMark = true;
      await repository.send(attempt(session));
      expect(
        adapter.requests.last.headers['Authorization'],
        'Bearer token-original',
      );
    },
  );

  test('missing GPS accuracy prevents creation of a command', () async {
    final session = await repository.prepare('tenant-1');
    expect(
      () => AttendanceClockAttempt(
        session: session,
        action: AttendanceClockAction.clockIn,
        location: DeviceLocation(
          const GeoPoint(-6.2, 106.8),
          null,
          capturedAt: DateTime.utc(2026, 12, 3),
        ),
        selfie: _png,
        mimeSubtype: 'png',
      ),
      throwsA(isA<AttendanceClockException>()),
    );
    expect(storage.pending, isEmpty);
    expect(adapter.requests.where((r) => r.method == 'POST'), isEmpty);
  });

  testWidgets('clock-in captures selfie and GPS and reloads server status', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: employeeAttendance(
            tenantId: 'tenant-1',
            todayRepository: EmployeeDashboardRepository(dio),
            clockRepository: repository,
            camera: _Camera(),
            locationService: _Location(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final clockIn = find.widgetWithText(FilledButton, 'Absensi Masuk');
    expect(tester.widget<FilledButton>(clockIn).onPressed, isNotNull);
    await tester.ensureVisible(clockIn);
    await tester.tap(clockIn);
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Lanjut'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Periksa selfie'), findsOneWidget);
    await tester.tap(find.text('Gunakan selfie'));
    await tester.pumpAndSettle();
    expect(adapter.requests.where((r) => r.method == 'POST'), isEmpty);
    await tester.tap(find.text('Kirim absensi'));
    await tester.pumpAndSettle();
    expect(find.text('Sudah absensi masuk'), findsOneWidget);
    expect(
      find.textContaining('Absensi masuk berhasil dikirim'),
      findsOneWidget,
    );
    expect(find.text('Absensi tercatat'), findsOneWidget);
    expect(find.textContaining('Masuk: '), findsOneWidget);
    expect(find.textContaining('Pulang: '), findsNothing);
    expect(storage.pending, isEmpty);
    expect(
      tester
          .widget<OutlinedButton>(
            find.widgetWithText(OutlinedButton, 'Absensi Pulang'),
          )
          .onPressed,
      isNotNull,
    );
    final clockOut = find.widgetWithText(OutlinedButton, 'Absensi Pulang');
    await tester.ensureVisible(clockOut);
    await tester.tap(clockOut);
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Lanjut'));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Gunakan selfie'));
    await tester.pumpAndSettle();
    expect(adapter.requests.where((r) => r.method == 'POST'), hasLength(1));
    await tester.tap(find.text('Kirim absensi'));
    await tester.pumpAndSettle();
    expect(find.text('Absensi selesai'), findsOneWidget);
    expect(
      find.textContaining('Absensi pulang berhasil dikirim'),
      findsOneWidget,
    );
    expect(find.textContaining('Masuk: '), findsOneWidget);
    expect(find.textContaining('Pulang: '), findsOneWidget);
    final commands = adapter.requests.where((r) => r.method == 'POST').toList();
    expect(commands.last.path, '/attendance/me/clock-out');
    expect(
      commands.first.headers['Idempotency-Key'],
      isNot(commands.last.headers['Idempotency-Key']),
    );
  });

  testWidgets('denied GPS never sends an attendance command', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: employeeAttendance(
            tenantId: 'tenant-1',
            todayRepository: EmployeeDashboardRepository(dio),
            clockRepository: repository,
            camera: _Camera(),
            locationService: _DeniedLocation(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final button = find.widgetWithText(FilledButton, 'Absensi Masuk');
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Lanjut'));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Gunakan selfie'));
    await tester.pumpAndSettle();
    expect(find.text('Izin lokasi ditolak.'), findsOneWidget);
    expect(adapter.requests.where((r) => r.method == 'POST'), isEmpty);
    expect(storage.pending, isEmpty);
  });

  testWidgets('outside geofence requires a reason before a new command', (
    tester,
  ) async {
    adapter.outcomes.addAll([422, 200]);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: employeeAttendance(
            tenantId: 'tenant-1',
            todayRepository: EmployeeDashboardRepository(dio),
            clockRepository: repository,
            camera: _Camera(),
            locationService: _Location(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final button = find.widgetWithText(FilledButton, 'Absensi Masuk');
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Lanjut'));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Gunakan selfie'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kirim absensi'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Absensi di luar area'), findsOneWidget);
    await tester.tap(find.text('Kirim absensi'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Alasan wajib diisi.'), findsOneWidget);
    expect(adapter.requests.where((r) => r.method == 'POST').length, 1);
    await tester.enterText(find.byType(TextFormField), 'Tugas luar kantor');
    await tester.tap(find.text('Kirim absensi'));
    await tester.pumpAndSettle();
    final commands = adapter.requests.where((r) => r.method == 'POST').toList();
    expect(commands.length, 2);
    expect(
      commands[0].headers['Idempotency-Key'],
      isNot(commands[1].headers['Idempotency-Key']),
    );
    expect(
      adapter.bodies.last,
      contains('name="outside_geofence_reason"\r\n\r\nTugas luar kantor'),
    );
    expect(find.text('Sudah absensi masuk'), findsOneWidget);
    expect(storage.pending, isEmpty);
  });

  Future<void> openAttendance(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: employeeAttendance(
            tenantId: 'tenant-1',
            todayRepository: EmployeeDashboardRepository(dio),
            clockRepository: repository,
            camera: _Camera(),
            locationService: _Location(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tapClockOut(WidgetTester tester) async {
    final button = find.widgetWithText(OutlinedButton, 'Absensi Pulang');
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pump(const Duration(seconds: 1));
  }

  Future<void> sendSelfieAndLocation(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Lanjut'));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Gunakan selfie'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kirim absensi'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('clock-out before the end of work asks for a reason first', (
    tester,
  ) async {
    adapter
      ..clockedIn = true
      ..onTimeFrom = DateTime.now().add(const Duration(hours: 2));
    await openAttendance(tester);

    await tapClockOut(tester);
    expect(find.text('Belum jam pulang'), findsOneWidget);
    await tester.tap(find.text('Lanjut'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Alasan wajib diisi.'), findsOneWidget);
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();
    expect(adapter.requests.where((r) => r.method == 'POST'), isEmpty);

    await tapClockOut(tester);
    await tester.enterText(find.byType(TextFormField), ' Sakit ');
    await tester.tap(find.text('Lanjut'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Selfie dan lokasi absensi'), findsOneWidget);
    await sendSelfieAndLocation(tester);
    await tester.pumpAndSettle();

    expect(adapter.bodies, hasLength(1));
    expect(
      adapter.bodies.single,
      contains('name="early_departure_reason"\r\n\r\nSakit\r\n'),
    );
    expect(find.text('Absensi selesai'), findsOneWidget);
  });

  testWidgets('clock-out after the end of work does not ask for a reason', (
    tester,
  ) async {
    adapter
      ..clockedIn = true
      ..onTimeFrom = DateTime.now().subtract(const Duration(minutes: 1));
    await openAttendance(tester);
    await tapClockOut(tester);
    expect(find.text('Belum jam pulang'), findsNothing);
    await sendSelfieAndLocation(tester);
    await tester.pumpAndSettle();
    expect(adapter.bodies.single, isNot(contains('early_departure_reason')));
    expect(find.text('Absensi selesai'), findsOneWidget);
  });

  testWidgets('server can still require both reasons, one after the other', (
    tester,
  ) async {
    adapter
      ..clockedIn = true
      ..outcomes.addAll([422, 4221, 200]);
    await openAttendance(tester);
    await tapClockOut(tester);
    await sendSelfieAndLocation(tester);
    await tester.enterText(find.byType(TextFormField), 'Tugas luar');
    await tester.tap(find.text('Kirim absensi'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Belum jam pulang'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), 'Sakit');
    await tester.tap(find.text('Kirim absensi'));
    await tester.pumpAndSettle();

    expect(adapter.bodies, hasLength(3));
    expect(adapter.bodies.last, contains('Tugas luar'));
    expect(adapter.bodies.last, contains('Sakit'));
    expect(find.text('Absensi selesai'), findsOneWidget);
    expect(storage.pending, isEmpty);
  });

  Future<void> tapClockIn(WidgetTester tester) async {
    final button = find.widgetWithText(FilledButton, 'Absensi Masuk');
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('clock-in outside the window asks for a reason first', (
    tester,
  ) async {
    final now = DateTime.now();
    adapter
      ..opensAt = now.subtract(const Duration(hours: 7))
      ..closesAt = now.subtract(const Duration(hours: 2));
    await openAttendance(tester);
    await tapClockIn(tester);
    expect(find.text('Di luar jam absensi masuk'), findsOneWidget);
    await tester.tap(find.text('Lanjut'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Alasan wajib diisi.'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), 'Ban bocor');
    await tester.tap(find.text('Lanjut'));
    await tester.pump(const Duration(seconds: 1));
    await sendSelfieAndLocation(tester);
    await tester.pumpAndSettle();
    expect(
      adapter.bodies.single,
      contains('name="outside_window_reason"\r\n\r\nBan bocor\r\n'),
    );
    expect(find.text('Sudah absensi masuk'), findsOneWidget);
  });

  testWidgets('clock-in inside the window asks only when the server does', (
    tester,
  ) async {
    final now = DateTime.now();
    adapter
      ..opensAt = now.subtract(const Duration(hours: 1))
      ..closesAt = now.add(const Duration(hours: 1))
      ..outcomes.addAll([4222, 200]);
    await openAttendance(tester);
    await tapClockIn(tester);
    expect(find.text('Di luar jam absensi masuk'), findsNothing);
    await sendSelfieAndLocation(tester);
    expect(find.text('Di luar jam absensi masuk'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), 'Ban bocor');
    await tester.tap(find.text('Kirim absensi'));
    await tester.pumpAndSettle();
    expect(adapter.bodies, hasLength(2));
    expect(adapter.bodies.first, isNot(contains('outside_window_reason')));
    expect(adapter.bodies.last, contains('Ban bocor'));
    expect(find.text('Sudah absensi masuk'), findsOneWidget);
  });

  testWidgets('explains why clock-out is unavailable before clock-in', (
    tester,
  ) async {
    const hint = 'Absensi pulang bisa ditekan setelah absensi masuk tercatat.';
    await openAttendance(tester);
    expect(find.text(hint), findsOneWidget);

    adapter.clockedIn = true;
    await tester.tap(find.text('Muat ulang status'));
    await tester.pumpAndSettle();
    expect(find.text(hint), findsNothing);
  });

  testWidgets('recorded punches remain visible when the screen is reopened', (
    tester,
  ) async {
    adapter.completed = true;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: employeeAttendance(
            tenantId: 'tenant-1',
            todayRepository: EmployeeDashboardRepository(dio),
            clockRepository: repository,
            camera: _Camera(),
            locationService: _Location(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Absensi selesai'), findsOneWidget);
    expect(find.textContaining('Masuk: '), findsOneWidget);
    expect(find.textContaining('Pulang: '), findsOneWidget);
    expect(adapter.requests.where((r) => r.method == 'POST'), isEmpty);
  });

  test('rate limited command stays retryable and is not uncertain', () async {
    final session = await repository.prepare('tenant-1');
    final command = attempt(session);
    adapter.outcomes.addAll([429, 422]);
    await expectLater(
      repository.send(command),
      throwsA(
        isA<AttendanceClockException>().having(
          (error) => error.message,
          'message',
          contains('server sedang sibuk'),
        ),
      ),
    );
    expect(command.isPending, isTrue);
    expect(storage.pending, isNotEmpty);
    await expectLater(
      repository.send(command),
      throwsA(isA<AttendanceOutsideGeofenceException>()),
    );
    expect(command.isPending, isFalse);
    expect(storage.pending, isEmpty);
  });

  test('recovery keeps the marker when the session has changed', () async {
    storage.pending.add('tenant-1:employee-1');
    final session = await repository.prepare('tenant-1');
    storage.token = 'different-token';
    await expectLater(
      repository.recover(session),
      throwsA(isA<AttendanceClockException>()),
    );
    expect(storage.pending, isNotEmpty);
  });

  test('late arrival of the lost command does not record twice', () async {
    storage.pending.add('tenant-1:employee-1');
    final session = await repository.prepare('tenant-1');
    expect((await repository.recover(session)).canClockIn, isTrue);
    adapter.outcomes.add(409);
    await expectLater(
      repository.send(attempt(session.recovered)),
      throwsA(
        isA<AttendanceClockException>().having(
          (error) => error.message,
          'message',
          contains('sudah tercatat'),
        ),
      ),
    );
    expect(storage.pending, isEmpty);
  });

  Future<void> openScreen(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: employeeAttendance(
            tenantId: 'tenant-1',
            todayRepository: EmployeeDashboardRepository(dio),
            clockRepository: repository,
            camera: _Camera(),
            locationService: _Location(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  bool clockInEnabled(WidgetTester tester) =>
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Absensi Masuk'),
          )
          .onPressed !=
      null;

  bool clockOutEnabled(WidgetTester tester) =>
      tester
          .widget<OutlinedButton>(
            find.widgetWithText(OutlinedButton, 'Absensi Pulang'),
          )
          .onPressed !=
      null;

  testWidgets('restart recovers an attendance the server never received', (
    tester,
  ) async {
    storage.pending.add('tenant-1:employee-1');
    await openScreen(tester);
    expect(storage.pending, isEmpty);
    expect(clockInEnabled(tester), isTrue);
    expect(find.textContaining('sudah diperiksa ke server'), findsOneWidget);
    expect(adapter.requests.where((r) => r.method == 'POST'), isEmpty);
  });

  testWidgets('restart recognizes an attendance the server already recorded', (
    tester,
  ) async {
    storage.pending.add('tenant-1:employee-1');
    adapter.clockedIn = true;
    await openScreen(tester);
    expect(storage.pending, isEmpty);
    expect(clockInEnabled(tester), isFalse);
    expect(clockOutEnabled(tester), isTrue);
    expect(find.text('Sudah absensi masuk'), findsOneWidget);
    expect(adapter.requests.where((r) => r.method == 'POST'), isEmpty);
  });

  testWidgets('pending attendance stays blocked until status can be read', (
    tester,
  ) async {
    storage.pending.add('tenant-1:employee-1');
    adapter.statusUnavailable = true;
    await openScreen(tester);
    expect(storage.pending, isNotEmpty);
    expect(clockInEnabled(tester), isFalse);
    expect(
      find.textContaining('Hasil absensi sebelumnya belum pasti'),
      findsOneWidget,
    );
    adapter.statusUnavailable = false;
    final check = find.text('Periksa status ke server');
    await tester.ensureVisible(check);
    await tester.tap(check);
    await tester.pumpAndSettle();
    expect(storage.pending, isEmpty);
    expect(clockInEnabled(tester), isTrue);
    expect(check, findsNothing);
    expect(adapter.requests.where((r) => r.method == 'POST'), isEmpty);
  });

  testWidgets('uncertain result can be checked without closing the app', (
    tester,
  ) async {
    adapter.outcomes.add(0);
    await openScreen(tester);
    final clockIn = find.widgetWithText(FilledButton, 'Absensi Masuk');
    await tester.ensureVisible(clockIn);
    await tester.tap(clockIn);
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Lanjut'));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Gunakan selfie'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kirim absensi'));
    await tester.pumpAndSettle();
    expect(find.text('Ulangi pengiriman yang sama'), findsOneWidget);
    expect(clockInEnabled(tester), isFalse);
    adapter.clockedIn = true;
    final check = find.text('Periksa status ke server');
    await tester.ensureVisible(check);
    await tester.tap(check);
    await tester.pumpAndSettle();
    expect(find.text('Ulangi pengiriman yang sama'), findsNothing);
    expect(clockInEnabled(tester), isFalse);
    expect(clockOutEnabled(tester), isTrue);
    expect(storage.pending, isEmpty);
    expect(adapter.requests.where((r) => r.method == 'POST').length, 1);
  });
}

import 'dart:convert';

import 'package:absensi/features/attendance_admin/data/admin_attendance_configuration_repository.dart';
import 'package:absensi/features/attendance_admin/presentation/admin_attendance_configuration_screen.dart';
import 'package:absensi/features/tenant/models/tenant_model.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  const tenant = TenantModel(id: 'tenant-1', name: 'Perusahaan', role: 'hr');

  testWidgets('lokasi hasil timeout dapat dilengkapi tanpa POST ulang', (
    tester,
  ) async {
    final adapter = _SetupAdapter()
      ..timeoutLocation = true
      ..rejectTimezone = true;
    final repository = AdminAttendanceConfigurationRepository(
      Dio()..httpClientAdapter = adapter,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: AdminAttendanceConfigurationScreen(
          tenant: tenant,
          appBar: AppBar(),
          bottomNavigationBar: const SizedBox.shrink(),
          repository: repository,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Atur pengaturan'));
    await tester.tap(find.text('Atur pengaturan'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Tambah lokasi'));
    await tester.tap(find.text('Tambah lokasi'));
    await tester.pumpAndSettle();

    Future<void> enter(String label, String value) async {
      final field = find.widgetWithText(TextFormField, label);
      await tester.ensureVisible(field);
      await tester.enterText(field, value);
    }

    await enter('Kode', 'KTR');
    await enter('Nama', 'Kantor');
    await enter('Latitude', '-6.2');
    await enter('Longitude', '106.8');
    await enter('Radius geofence (meter)', '100');
    tester.testTextInput.hide();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Simpan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Hasil penyimpanan belum pasti'),
      findsOneWidget,
    );
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Simpan'))
          .onPressed,
      isNull,
    );
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Atur zona waktu'));
    await tester.tap(find.text('Atur zona waktu'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kantor (KTR)').last);
    await tester.pumpAndSettle();
    await enter('Zona waktu IANA (contoh: Asia/Jakarta)', 'Asia/Jakarta');
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('timezone: Zona waktu ditolak.'),
      findsOneWidget,
    );
    adapter.rejectTimezone = false;
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(find.text('Kantor (KTR)'), findsOneWidget);
    expect(
      adapter.requests
          .where((r) => r.method == 'POST' && r.path == '/work-locations')
          .length,
      1,
    );
    final put = adapter.requests.lastWhere((r) => r.method == 'PUT');
    expect(put.data, {'timezone': 'Asia/Jakarta'});
    expect(
      adapter.requests.every((r) => r.headers['X-Tenant-ID'] == tenant.id),
      isTrue,
    );
  });

  testWidgets('penyiapan hingga default tersimpan dan dimuat kembali', (
    tester,
  ) async {
    final adapter = _SetupAdapter();
    await tester.pumpWidget(
      MaterialApp(
        home: AdminAttendanceConfigurationScreen(
          tenant: tenant,
          appBar: AppBar(),
          bottomNavigationBar: const SizedBox.shrink(),
          repository: AdminAttendanceConfigurationRepository(
            Dio()..httpClientAdapter = adapter,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Atur pengaturan'));
    await tester.tap(find.text('Atur pengaturan'));
    await tester.pumpAndSettle();
    Future<void> enter(String label, String value) async {
      final field = find.widgetWithText(TextFormField, label);
      await tester.ensureVisible(field);
      await tester.enterText(field, value);
    }

    await tester.ensureVisible(find.text('Tambah lokasi'));
    await tester.tap(find.text('Tambah lokasi'));
    await tester.pumpAndSettle();
    await enter('Kode', 'KTR');
    await enter('Nama', 'Kantor');
    await enter('Latitude', '-6.2');
    await enter('Longitude', '106.8');
    await enter('Radius geofence (meter)', '100');
    tester.testTextInput.hide();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Simpan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Atur zona waktu'));
    await tester.tap(find.text('Atur zona waktu'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kantor (KTR)').last);
    await tester.pumpAndSettle();
    await enter('Zona waktu IANA (contoh: Asia/Jakarta)', 'Asia/Jakarta');
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Tambah shift'));
    await tester.tap(find.text('Tambah shift'));
    await tester.pumpAndSettle();

    await enter('Kode', 'PAGI');
    await enter('Nama', 'Pagi');
    await enter('Jam masuk (HH:mm)', '08:00');
    await enter('Jam pulang (HH:mm)', '17:00');
    await enter('Toleransi terlambat (menit)', '5');
    await enter('Toleransi pulang awal (menit)', '0');
    tester.testTextInput.hide();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Simpan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Tambah jadwal'));
    await tester.tap(find.text('Tambah jadwal'));
    await tester.pumpAndSettle();
    await enter('Kode', 'REG');
    await enter('Nama', 'Reguler');
    tester.testTextInput.hide();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pagi').last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Senin'));
    await tester.tap(find.text('Senin'));
    await tester.ensureVisible(find.text('Simpan'));
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(find.text('Reguler (REG)'), findsOneWidget);
    final request = adapter.requests.singleWhere(
      (r) => r.path == '/attendance/schedules' && r.method == 'POST',
    );
    final days = (request.data as Map<String, dynamic>)['days'] as List;
    expect(days.first, {
      'day_of_week': 1,
      'is_working_day': true,
      'shift_id': 'shift-1',
    });
    expect(days.last, {
      'day_of_week': 7,
      'is_working_day': false,
      'shift_id': null,
    });
    await tester.ensureVisible(find.text('Tetapkan pengaturan'));
    await tester.tap(find.text('Tetapkan pengaturan'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Pengaturan kerja berhasil disimpan'),
      findsOneWidget,
    );
    final saved = adapter.requests.singleWhere(
      (r) =>
          r.path == '/attendance/default-configurations' && r.method == 'POST',
    );
    expect(saved.data, {
      'work_location_id': 'location-1',
      'work_schedule_id': 'schedule-1',
    });
    expect(adapter.defaultSaved, isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(
      MaterialApp(
        home: AdminAttendanceConfigurationScreen(
          tenant: tenant,
          appBar: AppBar(),
          bottomNavigationBar: const SizedBox.shrink(),
          repository: AdminAttendanceConfigurationRepository(
            Dio()..httpClientAdapter = adapter,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Kantor (KTR)'), findsOneWidget);
    expect(find.text('Reguler'), findsOneWidget);
  });

  test('shift dan jadwal dikirim sesuai kontrak tujuh hari', () async {
    final adapter = _SetupAdapter();
    final repository = AdminAttendanceConfigurationRepository(
      Dio()..httpClientAdapter = adapter,
    );
    await repository.createFixedShift(
      tenantId: tenant.id,
      code: 'PAGI',
      name: 'Pagi',
      startTime: '08:00',
      endTime: '17:00',
      endsNextDay: false,
      lateGraceMinutes: 5,
      earlyDepartureGraceMinutes: 0,
    );
    await repository.createSchedule(
      tenantId: tenant.id,
      code: 'REG',
      name: 'Reguler',
      shiftId: 'shift-1',
      workingDays: {1, 3, 5},
    );
    expect(adapter.requests.first.data, {
      'code': 'PAGI',
      'name': 'Pagi',
      'kind': 'fixed',
      'start_time': '08:00',
      'end_time': '17:00',
      'ends_next_day': false,
      'late_grace_minutes': 5,
      'early_departure_grace_minutes': 0,
      'breaks': <Object>[],
    });
    final schedule = adapter.requests.last.data as Map<String, dynamic>;
    expect(schedule['days'], [
      for (var day = 1; day <= 7; day++)
        {
          'day_of_week': day,
          'is_working_day': {1, 3, 5}.contains(day),
          'shift_id': {1, 3, 5}.contains(day) ? 'shift-1' : null,
        },
    ]);
    expect(
      adapter.requests.every((r) => r.headers['X-Tenant-ID'] == tenant.id),
      isTrue,
    );
  });

  testWidgets(
    'simpan sukses tetapi gagal dimuat ulang tidak dianggap sinkron',
    (tester) async {
      final adapter = _SetupAdapter()..failReadAfterSave = true;
      await tester.runAsync(() => _prepareChoices(adapter, tenant.id));
      await tester.pumpWidget(_configurationPage(adapter, tenant));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Atur pengaturan'));
      await tester.tap(find.text('Atur pengaturan'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Tetapkan pengaturan'));
      await tester.tap(find.text('Tetapkan pengaturan'));
      await tester.pumpAndSettle();
      expect(find.textContaining('data terbaru gagal dimuat'), findsOneWidget);
      expect(
        find.textContaining('Pengaturan kerja berhasil disimpan'),
        findsNothing,
      );
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Tetapkan pengaturan'),
            )
            .onPressed,
        isNull,
      );
      await tester.ensureVisible(find.text('Coba lagi'));
      await tester.tap(find.text('Coba lagi'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Pengaturan kerja berhasil disimpan'),
        findsOneWidget,
      );
      expect(
        adapter.requests
            .where(
              (r) =>
                  r.method == 'POST' &&
                  r.path == '/attendance/default-configurations',
            )
            .length,
        1,
      );
    },
  );

  testWidgets(
    'timeout default tidak dikirim ulang sebelum hasilnya diketahui',
    (tester) async {
      final adapter = _SetupAdapter()..timeoutDefault = true;
      await tester.runAsync(() => _prepareChoices(adapter, tenant.id));
      await tester.pumpWidget(_configurationPage(adapter, tenant));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Atur pengaturan'));
      await tester.tap(find.text('Atur pengaturan'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Tetapkan pengaturan'));
      await tester.tap(find.text('Tetapkan pengaturan'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Hasil penyimpanan belum pasti'),
        findsOneWidget,
      );
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Tetapkan pengaturan'),
            )
            .onPressed,
        isNull,
      );
      await tester.ensureVisible(find.text('Coba lagi'));
      await tester.tap(find.text('Coba lagi'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Hasil penyimpanan belum pasti'),
        findsOneWidget,
      );
      adapter.defaultSaved = true;
      await tester.tap(find.text('Coba lagi'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Pengaturan kerja berhasil disimpan'),
        findsOneWidget,
      );
      expect(
        adapter.requests
            .where(
              (r) =>
                  r.method == 'POST' &&
                  r.path == '/attendance/default-configurations',
            )
            .length,
        1,
      );
    },
  );

  testWidgets(
    'versi yang lebih jauh tetap tersimpan saat ringkasan menampilkan versi terdekat',
    (tester) async {
      final adapter = _SetupAdapter()..showEarlierUpcoming = true;
      await tester.runAsync(() => _prepareChoices(adapter, tenant.id));
      await tester.pumpWidget(_configurationPage(adapter, tenant));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Ubah pengaturan'));
      await tester.tap(find.text('Ubah pengaturan'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Simpan perubahan'));
      await tester.tap(find.text('Simpan perubahan'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Ringkasan menampilkan perubahan terdekat'),
        findsOneWidget,
      );
      expect(adapter.defaultSaved, isTrue);
      expect(
        adapter.requests
            .where(
              (r) =>
                  r.method == 'POST' &&
                  r.path == '/attendance/default-configurations',
            )
            .length,
        1,
      );
    },
  );

  testWidgets('versi terdekat yang sama tidak membuktikan hasil timeout', (
    tester,
  ) async {
    final adapter = _SetupAdapter()
      ..showEarlierUpcoming = true
      ..earlierMatchesSelection = true
      ..timeoutDefault = true;
    await tester.runAsync(() => _prepareChoices(adapter, tenant.id));
    await tester.pumpWidget(_configurationPage(adapter, tenant));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Ubah pengaturan'));
    await tester.tap(find.text('Ubah pengaturan'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Simpan perubahan'));
    await tester.tap(find.text('Simpan perubahan'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Hasil penyimpanan belum pasti'),
      findsOneWidget,
    );
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Simpan perubahan'),
          )
          .onPressed,
      isNull,
    );
    expect(
      adapter.requests
          .where(
            (r) =>
                r.method == 'POST' &&
                r.path == '/attendance/default-configurations',
          )
          .length,
      1,
    );
  });
}

Widget _configurationPage(_SetupAdapter adapter, TenantModel tenant) =>
    MaterialApp(
      home: AdminAttendanceConfigurationScreen(
        tenant: tenant,
        appBar: AppBar(),
        bottomNavigationBar: const SizedBox.shrink(),
        repository: AdminAttendanceConfigurationRepository(
          Dio()..httpClientAdapter = adapter,
        ),
      ),
    );

Future<void> _prepareChoices(_SetupAdapter adapter, String tenantId) async {
  adapter.hasLocation = true;
  adapter.hasTimezone = true;
  final repository = AdminAttendanceConfigurationRepository(
    Dio()..httpClientAdapter = adapter,
  );
  await repository.createFixedShift(
    tenantId: tenantId,
    code: 'PAGI',
    name: 'Pagi',
    startTime: '08:00',
    endTime: '17:00',
    endsNextDay: false,
    lateGraceMinutes: 5,
    earlyDepartureGraceMinutes: 0,
  );
  await repository.createSchedule(
    tenantId: tenantId,
    code: 'REG',
    name: 'Reguler',
    shiftId: 'shift-1',
    workingDays: {1},
  );
  adapter.requests.clear();
}

class _SetupAdapter implements HttpClientAdapter {
  final requests = <RequestOptions>[];
  bool timeoutLocation = false;
  bool hasLocation = false;
  bool hasTimezone = false;
  bool rejectTimezone = false;
  bool defaultSaved = false;
  bool timeoutDefault = false;
  bool failReadAfterSave = false;
  bool failNextDefaultRead = false;
  bool showEarlierUpcoming = false;
  bool earlierMatchesSelection = false;
  Map<String, dynamic>? shift;
  Map<String, dynamic>? schedule;

  Map<String, dynamic> get location => {
    'id': 'location-1',
    'code': 'KTR',
    'name': 'Kantor',
    'address': null,
    'latitude': -6.2,
    'longitude': 106.8,
    'geofence_radius_meters': 100,
    'is_active': true,
  };

  Map<String, dynamic> get version => {
    'id': 'default-1',
    'effective_from': '2026-01-01',
    'company_timezone': 'Asia/Jakarta',
    'work_location': location,
    'work_schedule': schedule,
  };

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    Object body;
    var status = 200;
    if (options.path == '/attendance/default-configurations' &&
        options.method == 'POST') {
      if (timeoutDefault) {
        throw DioException(
          requestOptions: options,
          type: DioExceptionType.receiveTimeout,
        );
      }
      defaultSaved = true;
      failNextDefaultRead = failReadAfterSave;
      body = {'data': version};
    } else if (options.path == '/attendance/default-configurations') {
      if (failNextDefaultRead) {
        failNextDefaultRead = false;
        throw DioException(
          requestOptions: options,
          type: DioExceptionType.connectionError,
        );
      }
      body = {
        'data': {
          'active': defaultSaved && !showEarlierUpcoming ? version : null,
          'upcoming': showEarlierUpcoming
              ? {
                  ...version,
                  'id': 'earlier-default',
                  'work_location': earlierMatchesSelection
                      ? location
                      : {...location, 'id': 'other-location'},
                }
              : null,
          'next_effective_from': showEarlierUpcoming ? '2026-01-03' : null,
        },
      };
    } else if (options.path == '/work-locations' && options.method == 'POST') {
      hasLocation = true;
      if (timeoutLocation) {
        throw DioException(
          requestOptions: options,
          type: DioExceptionType.receiveTimeout,
        );
      }
      body = {'data': location};
    } else if (options.path == '/work-locations') {
      body = {
        'data': [if (hasLocation) location],
        'meta': {'current_page': 1, 'last_page': 1},
      };
    } else if (options.path == '/attendance/locations/location-1/settings') {
      if (options.method == 'PUT' && rejectTimezone) {
        status = 422;
        body = {
          'errors': {
            'timezone': ['Zona waktu ditolak.'],
          },
        };
      } else if (options.method == 'PUT' || hasTimezone) {
        hasTimezone = true;
        body = {
          'data': {
            'work_location_id': 'location-1',
            'timezone': 'Asia/Jakarta',
          },
        };
      } else {
        status = 404;
        body = {'message': 'Not found'};
      }
    } else if (options.path == '/attendance/shifts' &&
        options.method == 'POST') {
      shift = {
        'id': 'shift-1',
        'name': 'Pagi',
        'kind': 'fixed',
        'start_time': '08:00',
        'end_time': '17:00',
        'late_grace_minutes': 5,
        'early_departure_grace_minutes': 0,
        'is_active': true,
      };
      body = {'data': shift};
    } else if (options.path == '/attendance/schedules' &&
        options.method == 'POST') {
      final data = options.data as Map<String, dynamic>;
      schedule = {
        'id': 'schedule-1',
        'code': data['code'],
        'name': data['name'],
        'is_active': true,
        'days': data['days'],
      };
      body = {'data': schedule};
    } else if (options.path == '/attendance/shifts') {
      body = {
        'data': [if (shift != null) shift],
        'meta': {'current_page': 1, 'last_page': 1},
      };
    } else if (options.path == '/attendance/schedules') {
      body = {
        'data': [if (schedule != null) schedule],
        'meta': {'current_page': 1, 'last_page': 1},
      };
    } else {
      status = 404;
      body = {'message': 'Not found'};
    }
    return ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

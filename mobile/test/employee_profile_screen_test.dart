import 'dart:async';
import 'dart:convert';

import 'package:absensi/core/network/api_interceptors.dart';
import 'package:absensi/core/storage/secure_storage.dart';
import 'package:absensi/core/theme/app_theme.dart';
import 'package:absensi/features/auth/models/user_model.dart';
import 'package:absensi/features/attendance_admin/data/admin_attendance_configuration_repository.dart';
import 'package:absensi/features/attendance_admin/presentation/employee_schedule_assignment_screen.dart';
import 'package:absensi/features/employee/data/employee_list_repository.dart';
import 'package:absensi/features/employee/data/employee_profile_repository.dart';
import 'package:absensi/features/employee/presentation/employee_profile_screen.dart';
import 'package:absensi/features/employee/presentation/employee_edit_screen.dart';
import 'package:absensi/features/tenant/models/tenant_model.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:absensi/core/theme/app_icons.dart';

import 'support/test_app.dart';

class _Adapter implements HttpClientAdapter {
  final requests = <RequestOptions>[];
  bool denyProfile = false;
  bool denyHistory = false;
  bool hasPhoto = false;
  bool denyPhoto = false;
  bool denyRecords = false;
  bool malformedRecords = false;
  bool noAssignment = false;
  bool denyLocationDetails = false;
  bool denySchedules = false;
  bool emptySchedules = false;
  int locationReads = 0;
  final locationWaits = <String, Completer<void>>{};
  bool denyEdit = false;
  bool uncertainEdit = false;
  String firstName = 'Arief';
  String email = 'arief@example.test';
  final recordWaits = <String, Completer<void>>{};
  final additionalLocations = <Map<String, Object?>>[];
  bool openOccurrence = false;

  Map<String, Object?> get assignment => {
    'id': 'assignment',
    'department_id': 'd1',
    'position_id': 'p1',
    'work_location_id': 'w1',
    'effective_from': '2023-01-10',
    'effective_to': null,
  };

  Map<String, Object?> get employee => {
    'id': 'e1',
    'employee_number': 'KRY-1',
    'first_name': firstName,
    'last_name': 'Saputra',
    'display_name': null,
    'email': email,
    'phone': '123',
    'status': 'active',
    'join_date': '2023-01-10',
    'has_profile_photo': hasPhoto,
    'current_assignment': noAssignment ? null : assignment,
  };

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? stream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final path = options.path;
    if (path == '/employees/e1' && options.method == 'PATCH') {
      if (uncertainEdit) {
        throw DioException(
          requestOptions: options,
          type: DioExceptionType.receiveTimeout,
        );
      }
      if (denyEdit) return _json({'message': 'denied'}, 403);
      final changes = options.data as Map<String, String?>;
      if (changes['first_name'] != null) firstName = changes['first_name']!;
      if (changes['email'] != null) email = changes['email']!;
      return _json({'data': employee}, 200);
    }
    if ((path == '/employees/e1' && denyProfile) ||
        (path.endsWith('/assignments') && denyHistory) ||
        ((path.endsWith('/contracts') || path.endsWith('/documents')) &&
            denyRecords) ||
        (path.endsWith('/photo') && denyPhoto)) {
      return _json({'message': 'denied'}, 403);
    }
    if (path == '/employees') {
      return _json({
        'data': [employee],
        'meta': {'current_page': 1, 'last_page': 1, 'total': 1},
      }, 200);
    }
    if (path == '/employees/e1') return _json({'data': employee}, 200);
    if (path == '/employees/e1/assignments') {
      return _json({
        'data': [assignment],
      }, 200);
    }
    if (path == '/attendance/employees/e1/schedule-assignments') {
      if (denySchedules) return _json({'message': 'denied'}, 403);
      final page = options.queryParameters['page'] as int;
      return _json({
        'data': emptySchedules
            ? []
            : [
                {
                  'employee_id': 'e1',
                  'work_schedule_name': 'Jadwal $page',
                  'effective_from': '2026-01-01',
                  'effective_to': null,
                },
              ],
        'meta': {'current_page': page, 'last_page': emptySchedules ? 1 : 2},
      }, 200);
    }
    if (path.startsWith('/attendance/employees/e1/additional-locations')) {
      if (options.method == 'POST') {
        final data = options.data as Map<String, Object?>;
        additionalLocations.add({
          'id': 'extra',
          'work_location_name': 'Gudang',
          'effective_from': data['effective_from'],
          'effective_to': data['effective_to'],
        });
        return _json({'data': additionalLocations.last}, 201);
      }
      if (options.method == 'DELETE') {
        if (openOccurrence) {
          return _json({'code': 'OPEN_OCCURRENCE_EXISTS'}, 409);
        }
        additionalLocations.clear();
        return ResponseBody.fromString('', 204);
      }
      return _json({'data': additionalLocations}, 200);
    }
    if (path == '/work-locations') {
      return _json({
        'data': [
          {'id': 'w2', 'name': 'Gudang', 'geofence_radius_meters': 50},
          {'id': 'w3', 'name': 'Tanpa radius', 'geofence_radius_meters': null},
        ],
        'meta': {'current_page': 1, 'last_page': 1},
      }, 200);
    }
    if (path == '/employees/e1/contracts' ||
        path == '/employees/e1/documents') {
      final tenant = options.headers['X-Tenant-ID'] as String;
      if (recordWaits[tenant] case final wait?) await wait.future;
      if (malformedRecords) return _json({'data': 'invalid'}, 200);
      return _json({
        'data': path.endsWith('/contracts')
            ? [
                {
                  'contract_number': '$tenant-C1',
                  'contract_type': 'permanent',
                  'start_date': '2023-01-10',
                  'end_date': null,
                  'status': 'active',
                  'notes': 'Example note',
                },
              ]
            : [
                {
                  'id': 'doc-1',
                  'title': '$tenant Certificate',
                  'document_type': 'supporting',
                  'original_filename': 'certificate.pdf',
                },
              ],
      }, 200);
    }
    if (path == '/employees/e1/documents/doc-1/link') {
      return _json({
        'data': {'url': 'https://hris.example.test/berkas/1?signature=x'},
      }, 200);
    }
    if (path == '/employees/e1/photo') {
      return ResponseBody.fromBytes([1, 2, 3], 200);
    }
    if (path == '/work-locations/w1') {
      locationReads++;
      final tenant = options.headers['X-Tenant-ID'] as String;
      if (locationReads > 1) {
        if (locationWaits[tenant] case final wait?) await wait.future;
      }
      if (denyLocationDetails && locationReads > 1) {
        return _json({'message': 'denied'}, 403);
      }
      return _json({
        'data': {
          'id': 'w1',
          'name': 'Kantor Pusat',
          'address': locationWaits.isEmpty ? 'Alamat kantor' : 'Alamat $tenant',
          'geofence_radius_meters': 100,
          'is_active': true,
        },
      }, 200);
    }
    final resource = switch (path) {
      '/departments/d1' => ('d1', 'Teknologi Informasi'),
      '/positions/p1' => ('p1', 'Staff IT'),
      _ => throw StateError('Unexpected path $path'),
    };
    return _json({
      'data': {'id': resource.$1, 'name': resource.$2},
    }, 200);
  }

  ResponseBody _json(Object body, int status) => ResponseBody.fromString(
    jsonEncode(body),
    status,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
  @override
  void close({bool force = false}) {}
}

class _Storage extends SecureStorage {
  @override
  Future<String?> getToken() async => 'test-token';

  @override
  Future<String?> getTenantId() async => 'other-tenant';
}

const _tenant = TenantModel(id: 'tenant-a', name: 'Perusahaan', role: 'hr');

FakeApi _scheduleApi() => FakeApi({
  '/attendance/schedules': {
    'data': [
      {
        'id': 'night',
        'code': 'MLM',
        'name': 'Jadwal Malam',
        'is_active': true,
        'days': [
          for (var day = 1; day <= 7; day++)
            {
              'day_of_week': day,
              'is_working_day': false,
              'shift_template_id': null,
            },
        ],
      },
    ],
    'meta': {'current_page': 1, 'last_page': 1},
  },
});

Future<void> _openOthers(WidgetTester tester) async {
  await tester.ensureVisible(find.text('Lainnya'));
  await tester.tap(find.text('Lainnya'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('additional location is added and removed', (tester) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final adapter = _Adapter();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: EmployeeProfileScreen(
          tenant: _tenant,
          employeeId: 'e1',
          repository: EmployeeProfileRepository(
            Dio()..httpClientAdapter = adapter,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Tambah Lokasi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Simpan lokasi'));
    await tester.pumpAndSettle();
    expect(find.text('Pilih lokasi.'), findsOneWidget);
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    expect(find.text('Tanpa radius'), findsNothing);
    await tester.tap(find.text('Gudang').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Simpan lokasi'));
    await tester.pumpAndSettle();

    final post = adapter.requests.singleWhere((r) => r.method == 'POST');
    expect(post.headers['X-Tenant-ID'], _tenant.id);
    expect((post.data as Map)['work_location_id'], 'w2');
    expect((post.data as Map)['effective_to'], isNull);
    expect(find.text('Gudang'), findsOneWidget);
    expect(find.textContaining('tanpa tanggal akhir'), findsOneWidget);

    Future<void> remove() async {
      await tester.tap(find.text('Hapus'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hapus').last);
      await tester.pumpAndSettle();
    }

    adapter.openOccurrence = true;
    await remove();
    expect(find.textContaining('absensi berjalan'), findsOneWidget);
    expect(find.text('Gudang'), findsOneWidget);
    adapter.openOccurrence = false;
    await remove();
    expect(find.text('Gudang'), findsNothing);
  });

  testWidgets('location tab shows the current server assignment', (
    tester,
  ) async {
    final adapter = _Adapter();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: EmployeeProfileScreen(
          tenant: _tenant,
          employeeId: 'e1',
          repository: EmployeeProfileRepository(
            Dio()..httpClientAdapter = adapter,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Penugasan Lokasi'), findsOneWidget);
    expect(find.text('Kantor Pusat'), findsOneWidget);
    expect(find.text('Alamat kantor'), findsOneWidget);
    expect(find.text('Radius: 100 m'), findsOneWidget);
    expect(find.textContaining('10 Jan 2023'), findsOneWidget);
    expect(
      find.textContaining('kelayakan absensi ditentukan server'),
      findsOneWidget,
    );
    expect(find.text('Belum ada lokasi tambahan.'), findsOneWidget);
    expect(
      adapter.requests
          .where((r) => r.path == '/work-locations/w1')
          .every((r) => r.headers['X-Tenant-ID'] == _tenant.id),
      isTrue,
    );
    await tester.tap(find.text('Data Diri'));
    await tester.pumpAndSettle();
    expect(find.text('Informasi Karyawan'), findsOneWidget);
    expect(find.text('Arief Saputra'), findsOneWidget);
    await tester.tap(find.text('Penugasan Lokasi'));
    await tester.pumpAndSettle();
    expect(find.text('Kantor Pusat'), findsOneWidget);
    expect(find.text('Arief Saputra'), findsOneWidget);
  });

  testWidgets('location errors can be retried and absence is explicit', (
    tester,
  ) async {
    final adapter = _Adapter()..denyLocationDetails = true;
    final repository = EmployeeProfileRepository(
      Dio()..httpClientAdapter = adapter,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: EmployeeProfileScreen(
          tenant: _tenant,
          employeeId: 'e1',
          repository: repository,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('tidak memiliki izin'), findsOneWidget);
    adapter.denyLocationDetails = false;
    await tester.ensureVisible(find.text('Coba lagi'));
    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();
    expect(find.text('Kantor Pusat'), findsOneWidget);

    adapter.noAssignment = true;
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(
      MaterialApp(
        home: EmployeeProfileScreen(
          tenant: _tenant,
          employeeId: 'e1',
          repository: repository,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('Belum ada lokasi pada penugasan saat ini.'),
      findsOneWidget,
    );
  });

  testWidgets('contact actions and schedule history use actual data', (
    tester,
  ) async {
    final adapter = _Adapter();
    final opened = <Uri>[];
    await tester.pumpWidget(
      MaterialApp(
        home: EmployeeProfileScreen(
          tenant: _tenant,
          employeeId: 'e1',
          repository: EmployeeProfileRepository(
            Dio()..httpClientAdapter = adapter,
          ),
          launchUri: (uri) async {
            opened.add(uri);
            return uri.scheme == 'tel';
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Telepon'));
    await tester.tap(find.text('Email'));
    await tester.pumpAndSettle();
    expect(opened.map((uri) => uri.toString()), [
      'tel:123',
      'mailto:arief@example.test',
    ]);
    expect(
      find.text('Aplikasi untuk membuka kontak tidak tersedia.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Jadwal'));
    await tester.pumpAndSettle();
    expect(find.text('Jadwal 1'), findsOneWidget);
    await tester.ensureVisible(find.text('Berikutnya'));
    await tester.tap(find.text('Berikutnya'));
    await tester.pumpAndSettle();
    expect(find.text('Jadwal 2'), findsOneWidget);
    expect(adapter.requests.last.headers['X-Tenant-ID'], _tenant.id);
  });

  testWidgets('schedule errors are retryable and empty history is explicit', (
    tester,
  ) async {
    final adapter = _Adapter()..denySchedules = true;
    await tester.pumpWidget(
      MaterialApp(
        home: EmployeeProfileScreen(
          tenant: _tenant,
          employeeId: 'e1',
          repository: EmployeeProfileRepository(
            Dio()..httpClientAdapter = adapter,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Jadwal'));
    await tester.pumpAndSettle();
    expect(find.textContaining('tidak memiliki izin'), findsOneWidget);
    adapter.denySchedules = false;
    adapter.emptySchedules = true;
    await tester.ensureVisible(find.text('Coba lagi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();
    expect(find.text('Belum ada penugasan jadwal.'), findsOneWidget);
  });

  testWidgets('profile overview places the four action tiles in one row', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final adapter = _Adapter();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: EmployeeProfileScreen(
          tenant: _tenant,
          employeeId: 'e1',
          repository: EmployeeProfileRepository(
            Dio()..httpClientAdapter = adapter,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final telepon = find.text('Telepon');
    final email = find.text('Email').first;
    final jadwal = find.text('Jadwal');
    final edit = find.text('Edit');
    final top = tester.getTopLeft(telepon).dy;
    expect(tester.getTopLeft(email).dy, top);
    expect(tester.getTopLeft(jadwal).dy, top);
    expect(tester.getTopLeft(edit).dy, top);
    expect(find.text('Lokasi Penugasan'), findsOneWidget);
    final editTile = find
        .ancestor(of: edit, matching: find.byType(InkWell))
        .first;
    expect(tester.widget<InkWell>(editTile).onTap, isNull);
  });

  testWidgets('list opens profile and server assignment history', (
    tester,
  ) async {
    final adapter = _Adapter();
    final dio = Dio()..httpClientAdapter = adapter;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: mainNavigation(
          user: const UserModel(name: 'Admin', email: 'admin@example.test'),
          tenant: _tenant,
          employeeListRepository: EmployeeListRepository(dio),
          employeeProfileRepository: EmployeeProfileRepository(dio),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(NavigationDestination).at(1));
    await tester.pumpAndSettle();
    expect(find.text('KRY-1'), findsNothing);
    expect(find.text('arief@example.test'), findsNothing);
    expect(find.text('Beri jadwal khusus'), findsNothing);
    await tester.tap(find.text('Arief Saputra'));
    await tester.pumpAndSettle();
    expect(find.byType(EmployeeProfileScreen), findsOneWidget);
    await tester.tap(find.text('Data Diri'));
    await tester.pumpAndSettle();
    expect(find.text('KRY-1'), findsOneWidget);
    expect(find.text('Staff IT'), findsWidgets);
    expect(find.text('Teknologi Informasi'), findsOneWidget);
    await _openOthers(tester);
    await tester.tap(find.text('Penugasan'));
    await tester.pumpAndSettle();
    expect(find.text('Penugasan Saat Ini'), findsOneWidget);
    expect(find.text('Kantor Pusat'), findsOneWidget);
    expect(find.text('Riwayat Penugasan'), findsOneWidget);
    expect(find.textContaining('Tanpa tanggal akhir'), findsOneWidget);
    expect(
      adapter.requests.every((r) => r.headers['X-Tenant-ID'] == 'tenant-a'),
      isTrue,
    );
    expect(
      adapter.requests.where((r) => r.path.endsWith('/assignments')),
      hasLength(1),
    );
    await tester.tap(find.text('Kontrak'));
    await tester.pumpAndSettle();
    expect(find.text('tenant-a-C1'), findsOneWidget);
    expect(find.text('Example note'), findsOneWidget);
    await tester.tap(find.text('Dokumen'));
    await tester.pumpAndSettle();
    expect(find.text('tenant-a Certificate'), findsOneWidget);
    expect(find.text('certificate.pdf'), findsOneWidget);
    expect(find.textContaining('Hanya owner'), findsOneWidget);
    expect(
      adapter.requests
          .where(
            (r) =>
                r.path.endsWith('/contracts') || r.path.endsWith('/documents'),
          )
          .every((r) => r.headers['X-Tenant-ID'] == 'tenant-a'),
      isTrue,
    );
  });

  testWidgets('owner opens an employee document', (tester) async {
    final adapter = _Adapter();
    final opened = <Uri>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: EmployeeProfileScreen(
          tenant: const TenantModel(
            id: 'tenant-a',
            name: 'Perusahaan',
            role: 'owner',
          ),
          employeeId: 'e1',
          repository: EmployeeProfileRepository(
            Dio()..httpClientAdapter = adapter,
          ),
          openLink: (link) async {
            opened.add(link);
            return true;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _openOthers(tester);
    await tester.tap(find.text('Dokumen'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Buka dokumen'));
    await tester.tap(find.text('Buka dokumen'));
    await tester.pumpAndSettle();
    expect(opened.single.path, '/berkas/1');
    expect(adapter.requests.last.method, 'POST');
  });

  testWidgets('card arrow opens profile and assigns a schedule', (
    tester,
  ) async {
    final adapter = _Adapter();
    final schedules = _scheduleApi();
    final dio = Dio()..httpClientAdapter = adapter;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: mainNavigation(
          user: const UserModel(name: 'Admin', email: 'admin@example.test'),
          tenant: _tenant,
          employeeListRepository: EmployeeListRepository(dio),
          employeeProfileRepository: EmployeeProfileRepository(dio),
          adminAttendanceConfigurationRepository:
              AdminAttendanceConfigurationRepository(schedules.dio()),
        ),
      ),
    );
    await tester.tap(find.byType(NavigationDestination).at(1));
    await tester.pumpAndSettle();
    final arrow = find.byIcon(AppIcons.chevronRightRounded).first;
    await tester.ensureVisible(arrow);
    await tester.tap(arrow);
    await tester.pumpAndSettle();
    expect(find.byType(EmployeeProfileScreen), findsOneWidget);
    expect(adapter.requests.any((r) => r.path == '/employees/e1'), isTrue);
    await _openOthers(tester);
    await tester.tap(find.text('Jadwal'));
    await tester.pumpAndSettle();
    final loads = adapter.requests.length;
    await tester.ensureVisible(find.text('Beri jadwal khusus'));
    await tester.tap(find.text('Beri jadwal khusus'));
    await tester.pumpAndSettle();
    expect(find.byType(EmployeeScheduleAssignmentScreen), findsOneWidget);
    expect(find.textContaining('Arief Saputra (KRY-1)'), findsOneWidget);

    await tester.ensureVisible(find.text('Simpan penugasan'));
    await tester.tap(find.text('Simpan penugasan'));
    await tester.pumpAndSettle();
    expect(find.text('Pilih jadwal.'), findsOneWidget);
    expect(schedules.writes, isEmpty);

    await tester.ensureVisible(find.byType(DropdownButtonFormField<String>));
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Jadwal Malam (MLM)').last);
    await tester.pumpAndSettle();
    schedules.writeFailure = (
      422,
      {
        'errors': {
          'effective_from': [
            'The schedule assignment overlaps an existing effective date range.',
          ],
        },
      },
    );
    await tester.ensureVisible(find.text('Simpan penugasan'));
    await tester.tap(find.text('Simpan penugasan'));
    await tester.pumpAndSettle();
    expect(find.textContaining('bertabrakan'), findsOneWidget);

    schedules.writeFailure = null;
    await tester.ensureVisible(find.text('Simpan penugasan'));
    await tester.tap(find.text('Simpan penugasan'));
    await tester.pumpAndSettle();
    final sent = schedules.requests.last;
    expect(sent.path, '/attendance/employees/e1/schedule-assignments');
    expect(sent.headers['X-Tenant-ID'], _tenant.id);
    expect(sent.data, {
      'work_schedule_id': 'night',
      'effective_from': DateTime.now().toIso8601String().substring(0, 10),
      'effective_to': null,
    });
    expect(find.byType(EmployeeProfileScreen), findsOneWidget);
    expect(adapter.requests.length, greaterThan(loads));
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Arief Saputra'), findsOneWidget);
  });

  testWidgets('schedule assignment fits enlarged text', (tester) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final adapter = _Adapter();
    final schedules = _scheduleApi();
    final dio = Dio()..httpClientAdapter = adapter;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.5)),
          child: mainNavigation(
            user: const UserModel(name: 'Admin', email: 'admin@example.test'),
            tenant: _tenant,
            employeeListRepository: EmployeeListRepository(dio),
            employeeProfileRepository: EmployeeProfileRepository(dio),
            adminAttendanceConfigurationRepository:
                AdminAttendanceConfigurationRepository(schedules.dio()),
          ),
        ),
      ),
    );
    await tester.tap(find.byType(NavigationDestination).at(1));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Arief Saputra'));
    await tester.tap(find.text('Arief Saputra'));
    await tester.pumpAndSettle();
    await _openOthers(tester);
    await tester.tap(find.text('Jadwal'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Beri jadwal khusus'));
    await tester.tap(find.text('Beri jadwal khusus'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Simpan penugasan'));
    await tester.pump();
    expect(tester.takeException(), isNull);
    await tester.tap(find.byIcon(AppIcons.homeOutlined));
    await tester.pumpAndSettle();
    expect(find.byType(EmployeeScheduleAssignmentScreen), findsNothing);
    expect(find.byType(EmployeeProfileScreen), findsNothing);
  });

  testWidgets('contract list reports errors and retries', (tester) async {
    final adapter = _Adapter()..denyRecords = true;
    await tester.pumpWidget(
      MaterialApp(
        home: EmployeeProfileScreen(
          tenant: _tenant,
          employeeId: 'e1',
          repository: EmployeeProfileRepository(
            Dio()..httpClientAdapter = adapter,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _openOthers(tester);
    await tester.tap(find.text('Kontrak'));
    await tester.pumpAndSettle();
    expect(find.textContaining('tidak memiliki izin'), findsOneWidget);
    adapter.denyRecords = false;
    adapter.malformedRecords = true;
    await tester.ensureVisible(find.text('Coba lagi'));
    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();
    expect(find.text('Respons data karyawan tidak valid.'), findsOneWidget);
    adapter.malformedRecords = false;
    await tester.ensureVisible(find.text('Coba lagi'));
    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();
    expect(find.text('tenant-a-C1'), findsOneWidget);
  });

  testWidgets('old tenant contract response is ignored', (tester) async {
    final adapter = _Adapter()..recordWaits['tenant-a'] = Completer<void>();
    final repository = EmployeeProfileRepository(
      Dio()..httpClientAdapter = adapter,
    );
    Widget screen(TenantModel tenant) => MaterialApp(
      home: EmployeeProfileScreen(
        tenant: tenant,
        employeeId: 'e1',
        repository: repository,
      ),
    );
    await tester.pumpWidget(screen(_tenant));
    await tester.pumpAndSettle();
    await _openOthers(tester);
    await tester.tap(find.text('Kontrak'));
    await tester.pump();
    await tester.pumpWidget(
      screen(const TenantModel(id: 'tenant-b', name: 'Other', role: 'hr')),
    );
    await tester.pumpAndSettle();
    await _openOthers(tester);
    await tester.tap(find.text('Kontrak'));
    await tester.pumpAndSettle();
    expect(find.text('tenant-b-C1'), findsOneWidget);
    adapter.recordWaits['tenant-a']!.complete();
    await tester.pumpAndSettle();
    expect(find.text('tenant-a-C1'), findsNothing);
    expect(find.text('tenant-b-C1'), findsOneWidget);
  });

  testWidgets('profile and assignment authorization errors are explicit', (
    tester,
  ) async {
    final adapter = _Adapter()..denyProfile = true;
    final repository = EmployeeProfileRepository(
      Dio()..httpClientAdapter = adapter,
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: EmployeeProfileScreen(
          tenant: _tenant,
          employeeId: 'e1',
          repository: repository,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('tidak memiliki izin'), findsOneWidget);
    adapter.denyProfile = false;
    adapter.denyHistory = true;
    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();
    await _openOthers(tester);
    await tester.tap(find.text('Penugasan'));
    await tester.pumpAndSettle();
    expect(find.textContaining('tidak memiliki izin'), findsOneWidget);
    adapter.denyHistory = false;
    await tester.ensureVisible(find.text('Coba lagi'));
    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Tanpa tanggal akhir'), findsWidgets);
  });

  test(
    'photo request uses authenticated client with explicit tenant and bytes',
    () async {
      final adapter = _Adapter();
      final dio = Dio()..httpClientAdapter = adapter;
      dio.interceptors.add(ApiInterceptors(_Storage()));
      final repository = EmployeeProfileRepository(dio);
      final bytes = await repository.photo('tenant-a', 'e1');
      expect(bytes, [1, 2, 3]);
      expect(adapter.requests.single.headers['X-Tenant-ID'], 'tenant-a');
      expect(
        adapter.requests.single.headers['Authorization'],
        'Bearer test-token',
      );
      expect(adapter.requests.single.responseType, ResponseType.bytes);
    },
  );

  testWidgets('stale location response is not shown for another tenant', (
    tester,
  ) async {
    final adapter = _Adapter()..locationWaits['tenant-a'] = Completer<void>();
    final repository = EmployeeProfileRepository(
      Dio()..httpClientAdapter = adapter,
    );
    Widget screen(TenantModel tenant) => MaterialApp(
      home: EmployeeProfileScreen(
        tenant: tenant,
        employeeId: 'e1',
        repository: repository,
      ),
    );
    await tester.pumpWidget(screen(_tenant));
    for (var i = 0; i < 100 && adapter.locationReads < 2; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(adapter.locationReads, 2);
    await tester.pumpWidget(
      screen(const TenantModel(id: 'tenant-b', name: 'Other', role: 'hr')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Alamat tenant-b'), findsOneWidget);
    adapter.locationWaits['tenant-a']!.complete();
    await tester.pumpAndSettle();
    expect(find.text('Alamat tenant-a'), findsNothing);
    expect(find.text('Alamat tenant-b'), findsOneWidget);
  });

  testWidgets('owner can edit a profile and reload server data', (
    tester,
  ) async {
    final adapter = _Adapter();
    var refreshed = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: EmployeeProfileScreen(
          tenant: const TenantModel(
            id: 'tenant-a',
            name: 'Perusahaan',
            role: 'owner',
          ),
          employeeId: 'e1',
          repository: EmployeeProfileRepository(
            Dio()..httpClientAdapter = adapter,
          ),
          onProfileUpdated: () => refreshed = true,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    expect(find.byType(EmployeeEditScreen), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nama depan'),
      'Budi',
    );
    await tester.ensureVisible(find.text('Simpan perubahan'));
    await tester.tap(find.text('Simpan perubahan'));
    await tester.pumpAndSettle();
    final request = adapter.requests.singleWhere((r) => r.method == 'PATCH');
    expect(request.headers['X-Tenant-ID'], 'tenant-a');
    expect(request.data, {'first_name': 'Budi'});
    expect(find.byType(EmployeeEditScreen), findsNothing);
    expect(find.text('Budi Saputra'), findsOneWidget);
    expect(refreshed, isTrue);
  });

  testWidgets('uncertain edit cannot be resubmitted before refreshing', (
    tester,
  ) async {
    final adapter = _Adapter()..uncertainEdit = true;
    await tester.pumpWidget(
      MaterialApp(
        home: EmployeeProfileScreen(
          tenant: const TenantModel(
            id: 'tenant-a',
            name: 'Perusahaan',
            role: 'owner',
          ),
          employeeId: 'e1',
          repository: EmployeeProfileRepository(
            Dio()..httpClientAdapter = adapter,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nama depan'),
      'Budi',
    );
    await tester.ensureVisible(find.text('Simpan perubahan'));
    await tester.tap(find.text('Simpan perubahan'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Hasil penyimpanan belum diketahui'),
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
    expect(adapter.requests.where((r) => r.method == 'PATCH'), hasLength(1));
  });

  testWidgets('owner edit reports backend authorization failure', (
    tester,
  ) async {
    final adapter = _Adapter()..denyEdit = true;
    await tester.pumpWidget(
      MaterialApp(
        home: EmployeeProfileScreen(
          tenant: const TenantModel(
            id: 'tenant-a',
            name: 'Perusahaan',
            role: 'owner',
          ),
          employeeId: 'e1',
          repository: EmployeeProfileRepository(
            Dio()..httpClientAdapter = adapter,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nama depan'),
      'Budi',
    );
    await tester.ensureVisible(find.text('Simpan perubahan'));
    await tester.tap(find.text('Simpan perubahan'));
    await tester.pumpAndSettle();
    expect(
      find.text('Anda tidak memiliki izin mengubah profil.'),
      findsOneWidget,
    );
    expect(find.byType(EmployeeEditScreen), findsOneWidget);
  });

  testWidgets('photo download failure is visible and retryable', (
    tester,
  ) async {
    final adapter = _Adapter()
      ..hasPhoto = true
      ..denyPhoto = true;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: EmployeeProfileScreen(
          tenant: _tenant,
          employeeId: 'e1',
          repository: EmployeeProfileRepository(
            Dio()..httpClientAdapter = adapter,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byTooltip('Foto gagal dimuat. Coba lagi.'), findsOneWidget);
    expect(
      adapter.requests.where((r) => r.path.endsWith('/photo')),
      hasLength(1),
    );
  });

  testWidgets('profile and assignments fit a small screen with enlarged text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final adapter = _Adapter();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.5)),
          child: EmployeeProfileScreen(
            tenant: _tenant,
            employeeId: 'e1',
            repository: EmployeeProfileRepository(
              Dio()..httpClientAdapter = adapter,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _openOthers(tester);
    await tester.tap(find.text('Penugasan'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Riwayat Penugasan'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}

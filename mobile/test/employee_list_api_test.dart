import 'dart:async';
import 'dart:convert';

import 'package:absensi/core/network/api_interceptors.dart';
import 'package:absensi/core/storage/secure_storage.dart';
import 'package:absensi/core/theme/app_theme.dart';
import 'package:absensi/core/widgets/app_loading.dart';
import 'package:absensi/features/auth/models/user_model.dart';
import 'package:absensi/features/employee/data/employee_creation_repository.dart';
import 'package:absensi/features/employee/data/employee_list_repository.dart';
import 'package:absensi/features/employee/presentation/employee_list_screen.dart';
import 'package:absensi/features/tenant/models/tenant_model.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:absensi/core/theme/app_icons.dart';

import 'support/test_app.dart';

class _Storage extends SecureStorage {
  @override
  Future<String?> getToken() async => 'test-token';

  @override
  Future<String?> getTenantId() async => 'other-tenant';
}

class _Adapter implements HttpClientAdapter {
  final requests = <RequestOptions>[];
  int status = 200;
  bool malformed = false;
  final Map<String, Completer<void>> waits = {};

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final tenant = options.headers['X-Tenant-ID'] as String;
    if (waits[tenant] case final wait?) await wait.future;
    if (options.method == 'POST') {
      return _response({
        'data': {'id': 'new'},
      }, 201);
    }
    if (status != 200) return _response({'message': 'denied'}, status);
    if (malformed) return _response({'data': []}, 200);
    final page = options.queryParameters['page'] as int;
    final search = options.queryParameters['search'];
    final items = search == 'missing'
        ? <Object>[]
        : [
            {
              'id': '$tenant-$page',
              'employee_number': 'EMP-$page',
              'first_name': '$tenant page $page',
              'last_name': null,
              'display_name': null,
              'email': 'employee@example.test',
              'status': 'active',
              'has_profile_photo': false,
            },
          ];
    return _response({
      'data': items,
      'meta': {
        'current_page': page,
        'last_page': search == 'missing' ? 1 : 2,
        'total': search == 'missing' ? 0 : 2,
      },
    }, 200);
  }

  ResponseBody _response(Object body, int status) => ResponseBody.fromString(
    jsonEncode(body),
    status,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );

  @override
  void close({bool force = false}) {}
}

Dio _dio(_Adapter adapter) {
  final dio = Dio()..httpClientAdapter = adapter;
  dio.interceptors.add(ApiInterceptors(_Storage()));
  return dio;
}

Widget _screen(EmployeeListRepository repository, String tenantId) {
  return MaterialApp(
    theme: AppTheme.light,
    home: Scaffold(
      body: EmployeeListScreen(
        tenant: TenantModel(id: tenantId, name: tenantId, role: 'hr'),
        repository: repository,
      ),
    ),
  );
}

void main() {
  testWidgets('filter menu uses supported status and server count', (
    tester,
  ) async {
    final adapter = _Adapter();
    await tester.pumpWidget(
      _screen(EmployeeListRepository(_dio(adapter)), 'a'),
    );
    await tester.pumpAndSettle();
    expect(find.text(' (2)'), findsOneWidget);
    await tester.tap(find.byTooltip('Filter karyawan'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(PopupMenuItem<String>),
        matching: find.text('Aktif'),
      ),
    );
    await tester.pumpAndSettle();
    expect(adapter.requests.last.queryParameters['status'], 'active');
    expect(find.text(' (2)'), findsOneWidget);
  });

  testWidgets(
    'active employee summary resets search and applies active filter',
    (tester) async {
      final adapter = _Adapter();
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: mainNavigation(
            user: const UserModel(name: 'Admin', email: 'admin@example.test'),
            tenant: const TenantModel(id: 'a', name: 'Tenant A', role: 'hr'),
            employeeListRepository: EmployeeListRepository(_dio(adapter)),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byType(NavigationDestination).at(1));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'missing');
      await tester.tap(find.byTooltip('Cari'));
      await tester.pumpAndSettle();
      expect(adapter.requests.last.queryParameters['search'], 'missing');

      await tester.tap(find.byIcon(AppIcons.homeOutlined));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Karyawan Aktif'));
      await tester.tap(find.text('Karyawan Aktif'));
      await tester.pumpAndSettle();
      expect(adapter.requests.last.headers['X-Tenant-ID'], 'a');
      expect(adapter.requests.last.queryParameters, {
        'page': 1,
        'per_page': 20,
        'status': 'active',
      });
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        '',
      );
      expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Aktif'))
            .selected,
        isTrue,
      );
      expect(find.text('a page 1'), findsOneWidget);

      await tester.tap(find.byIcon(AppIcons.homeOutlined));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Karyawan Aktif'));
      await tester.tap(find.text('Karyawan Aktif'));
      await tester.pumpAndSettle();
      expect(adapter.requests.last.queryParameters['status'], 'active');
      expect(
        adapter.requests.where((r) => r.queryParameters['status'] == 'active'),
        hasLength(2),
      );
    },
  );

  testWidgets(
    'loads selected tenant, paginates, searches and shows empty state',
    (tester) async {
      final adapter = _Adapter();
      await tester.pumpWidget(
        _screen(EmployeeListRepository(_dio(adapter)), 'a'),
      );
      await tester.pumpAndSettle();
      expect(find.text('a page 1'), findsOneWidget);
      expect(find.text('EMP-1'), findsNothing);
      expect(find.text('employee@example.test'), findsNothing);
      expect(find.text('Aktif'), findsWidgets);
      expect(adapter.requests.first.headers['X-Tenant-ID'], 'a');
      expect(adapter.requests.first.queryParameters, {
        'page': 1,
        'per_page': 20,
      });
      await tester.ensureVisible(find.byTooltip('Berikutnya'));
      await tester.tap(find.byTooltip('Berikutnya'));
      await tester.pumpAndSettle();
      expect(find.text('a page 2'), findsOneWidget);
      expect(adapter.requests.last.queryParameters['page'], 2);
      await tester.ensureVisible(find.text('Aktif').first);
      await tester.tap(find.text('Aktif').first);
      await tester.pumpAndSettle();
      expect(adapter.requests.last.queryParameters['status'], 'active');
      expect(adapter.requests.last.queryParameters['page'], 1);
      await tester.ensureVisible(find.widgetWithText(ChoiceChip, 'Nonaktif'));
      await tester.tap(find.widgetWithText(ChoiceChip, 'Nonaktif'));
      await tester.pumpAndSettle();
      expect(adapter.requests.last.queryParameters['status'], 'inactive');

      await tester.tap(find.byTooltip('Filter karyawan'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mengundurkan diri'));
      await tester.pumpAndSettle();
      expect(adapter.requests.last.queryParameters['status'], 'resigned');
      expect(
        find.widgetWithText(ChoiceChip, 'Mengundurkan diri'),
        findsOneWidget,
      );
      await tester.enterText(find.byType(TextField), 'missing');
      await tester.tap(find.byTooltip('Cari'));
      await tester.pumpAndSettle();
      expect(adapter.requests.last.queryParameters['search'], 'missing');
      expect(adapter.requests.last.queryParameters['page'], 1);
      expect(find.textContaining('Tidak ada karyawan'), findsOneWidget);
    },
  );

  testWidgets('tenant change clears old data and ignores stale response', (
    tester,
  ) async {
    final adapter = _Adapter()..waits['a'] = Completer<void>();
    final repository = EmployeeListRepository(_dio(adapter));
    await tester.pumpWidget(_screen(repository, 'a'));
    await tester.pump();
    expect(find.byType(AppSkeleton), findsOneWidget);
    await tester.pumpWidget(_screen(repository, 'b'));
    await tester.pumpAndSettle();
    expect(find.text('b page 1'), findsOneWidget);
    adapter.waits['a']!.complete();
    await tester.pumpAndSettle();
    expect(find.text('a page 1'), findsNothing);
    expect(find.text('b page 1'), findsOneWidget);
    expect(adapter.requests.map((r) => r.headers['X-Tenant-ID']), ['a', 'b']);
  });

  testWidgets('forbidden and invalid responses show errors and retry', (
    tester,
  ) async {
    final adapter = _Adapter()..status = 403;
    await tester.pumpWidget(
      _screen(EmployeeListRepository(_dio(adapter)), 'a'),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('tidak memiliki izin'), findsOneWidget);
    adapter.status = 200;
    adapter.malformed = true;
    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();
    expect(find.text('Respons daftar karyawan tidak valid.'), findsOneWidget);
    adapter.malformed = false;
    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();
    expect(find.text('a page 1'), findsOneWidget);
  });

  testWidgets('returning from employee creation reloads list', (tester) async {
    final adapter = _Adapter();
    final dio = _dio(adapter);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: mainNavigation(
          user: const UserModel(name: 'Admin', email: 'admin@example.test'),
          tenant: const TenantModel(id: 'a', name: 'Tenant A', role: 'hr'),
          employeeListRepository: EmployeeListRepository(dio),
          employeeCreationRepository: EmployeeCreationRepository(dio),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(NavigationDestination).at(1));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Tambah karyawan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tambah satu'));
    await tester.pumpAndSettle();
    for (final entry in {
      'Nomor karyawan': 'emp-new',
      'Nama depan': 'Ayu',
      'Email karyawan': 'ayu@example.test',
      'Tanggal bergabung': '2026-02-01',
    }.entries) {
      await tester.ensureVisible(find.widgetWithText(TextFormField, entry.key));
      await tester.enterText(
        find.widgetWithText(TextFormField, entry.key),
        entry.value,
      );
    }
    await tester.ensureVisible(find.text('Simpan karyawan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Simpan karyawan'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Karyawan tersimpan.'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(
      adapter.requests.where(
        (r) => r.method == 'GET' && r.path == '/employees',
      ),
      hasLength(2),
    );
    expect(find.text('a page 1'), findsOneWidget);
  });

  testWidgets('list fits small screen with enlarged text', (tester) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repository = EmployeeListRepository(_dio(_Adapter()));
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.5)),
          child: Scaffold(
            body: EmployeeListScreen(
              tenant: const TenantModel(id: 'a', name: 'A', role: 'hr'),
              repository: repository,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byTooltip('Berikutnya'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}

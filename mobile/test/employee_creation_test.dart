import 'dart:async';
import 'dart:convert';

import 'package:absensi/core/network/api_interceptors.dart';
import 'package:absensi/core/storage/secure_storage.dart';
import 'package:absensi/core/theme/app_theme.dart';
import 'package:absensi/app/navigation/main_navigation_screen.dart';
import 'package:absensi/features/auth/models/user_model.dart';
import 'package:absensi/features/employee/data/employee_creation_repository.dart';
import 'package:absensi/features/employee/presentation/employee_add_screen.dart';
import 'package:absensi/features/tenant/models/tenant_model.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:absensi/core/theme/app_icons.dart';

class _Storage extends SecureStorage {
  @override
  Future<String?> getToken() async => 'test-token';

  @override
  Future<String?> getTenantId() async => 'another-tenant';
}

class _Adapter implements HttpClientAdapter {
  final requests = <RequestOptions>[];
  int status = 201;
  Object body = const {
    'data': {'id': 'employee-id'},
  };
  bool timeout = false;
  Completer<void>? wait;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    if (wait != null) await wait!.future;
    if (timeout) {
      throw DioException(
        requestOptions: options,
        type: DioExceptionType.receiveTimeout,
      );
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

const _tenant = TenantModel(id: 'selected-tenant', name: 'Contoh', role: 'hr');

Future<void> _open(WidgetTester tester, _Adapter adapter) async {
  final dio = Dio()..httpClientAdapter = adapter;
  dio.interceptors.add(ApiInterceptors(_Storage()));
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: EmployeeAddScreen(
        method: EmployeeAddMethod.single,
        tenant: _tenant,
        appBar: AppBar(),
        bottomNavigationBar: const SizedBox.shrink(),
        repository: EmployeeCreationRepository(dio),
      ),
    ),
  );
}

Future<void> _fill(WidgetTester tester) async {
  for (final entry in {
    'Nomor karyawan': 'emp-1',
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
}

Future<void> _submit(WidgetTester tester) async {
  await tester.ensureVisible(find.text('Simpan karyawan'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Simpan karyawan'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('HR navigation opens the connected single-employee form', (
    tester,
  ) async {
    final adapter = _Adapter()..wait = Completer<void>();
    final dio = Dio()..httpClientAdapter = adapter;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: MainNavigationScreen(
          user: const UserModel(name: 'Admin', email: 'admin@example.test'),
          tenant: _tenant,
          employeeCreationRepository: EmployeeCreationRepository(dio),
        ),
      ),
    );
    await tester.tap(find.byType(NavigationDestination).at(1));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Tambah karyawan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tambah satu'));
    await tester.pumpAndSettle();
    expect(find.textContaining('belum membuat akun karyawan'), findsOneWidget);
    await _fill(tester);
    await _submit(tester);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(EmployeeAddScreen), findsOneWidget);
    await tester.tap(find.byIcon(AppIcons.homeOutlined), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.byType(EmployeeAddScreen), findsOneWidget);
    adapter.wait!.complete();
    await tester.pumpAndSettle();
    expect(find.textContaining('Karyawan tersimpan.'), findsOneWidget);
    expect(adapter.requests.single.path, '/employees');
  });

  testWidgets('validates input and submits exactly once for selected tenant', (
    tester,
  ) async {
    final adapter = _Adapter()..wait = Completer<void>();
    await _open(tester, adapter);
    await _submit(tester);
    expect(adapter.requests, isEmpty);
    expect(find.textContaining('Nama depan wajib'), findsOneWidget);

    await _fill(tester);
    await _submit(tester);
    expect(adapter.requests, hasLength(1));
    expect(find.text('Menyimpan...'), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    final request = adapter.requests.single;
    expect(request.method, 'POST');
    expect(request.path, '/employees');
    expect(request.headers['X-Tenant-ID'], 'selected-tenant');
    expect(request.data, {
      'employee_number': 'emp-1',
      'first_name': 'Ayu',
      'email': 'ayu@example.test',
      'join_date': '2026-02-01',
    });
    adapter.wait!.complete();
    await tester.pumpAndSettle();
    expect(find.textContaining('Karyawan tersimpan.'), findsOneWidget);
    expect(find.textContaining('Undangan belum dikirim'), findsOneWidget);
    expect(adapter.requests, hasLength(1));
  });

  for (final status in [403, 422]) {
    testWidgets('shows rejection $status without claiming success', (
      tester,
    ) async {
      final adapter = _Adapter()..status = status;
      await _open(tester, adapter);
      await _fill(tester);
      await _submit(tester);
      await tester.pumpAndSettle();
      expect(
        find.textContaining(
          status == 403 ? 'tidak memiliki izin' : 'Data ditolak',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('Karyawan tersimpan.'), findsNothing);
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNotNull,
      );
    });
  }

  testWidgets('timeout blocks retry and instructs owner verification', (
    tester,
  ) async {
    final adapter = _Adapter()..timeout = true;
    await _open(tester, adapter);
    await _fill(tester);
    await _submit(tester);
    await tester.pumpAndSettle();
    expect(find.textContaining('Jangan kirim ulang'), findsOneWidget);
    expect(find.textContaining('periksa daftar karyawan'), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    expect(adapter.requests, hasLength(1));
  });

  testWidgets('invalid success response is treated as uncertain', (
    tester,
  ) async {
    final adapter = _Adapter()..body = {'data': {}};
    await _open(tester, adapter);
    await _fill(tester);
    await _submit(tester);
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Respons penyimpanan tidak valid'),
      findsOneWidget,
    );
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
  });

  testWidgets('form fits a small screen with enlarged text', (tester) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final adapter = _Adapter();
    final dio = Dio()..httpClientAdapter = adapter;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.5)),
          child: EmployeeAddScreen(
            method: EmployeeAddMethod.single,
            tenant: _tenant,
            appBar: AppBar(),
            bottomNavigationBar: const SizedBox.shrink(),
            repository: EmployeeCreationRepository(dio),
          ),
        ),
      ),
    );
    await _fill(tester);
    await _submit(tester);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.textContaining('Karyawan tersimpan.'), findsOneWidget);
  });
}

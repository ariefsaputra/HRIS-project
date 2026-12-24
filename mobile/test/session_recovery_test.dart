import 'dart:convert';

import 'package:absensi/app/app.dart';
import 'package:absensi/core/storage/secure_storage.dart';
import 'package:absensi/features/auth/presentation/login_screen.dart';
import 'package:absensi/features/auth/providers/auth_providers.dart';
import 'package:absensi/features/dashboard/presentation/employee_dashboard_screen.dart';
import 'package:absensi/features/tenant/presentation/tenant_selection_screen.dart';
import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _Server implements HttpClientAdapter {
  List<Map<String, Object?>> tenants;
  bool expired = false;
  bool canClockIn = false;
  final calls = <String>[];

  _Server(this.tenants);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls.add(options.path);
    final (status, body) = _answer(options);
    return ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  (int, Object) _answer(RequestOptions options) {
    if (options.path == '/auth/login') {
      return (401, {'message': 'Invalid credentials.'});
    }
    if (expired) return (401, {'message': 'Unauthenticated.'});
    return switch (options.path) {
      '/auth/me' => (
        200,
        {
          'data': {'name': 'Andi', 'email': 'andi@example.test'},
        },
      ),
      '/tenants' => (200, {'data': tenants}),
      '/tenants/current' => (
        200,
        {
          'data': tenants.firstWhere(
            (tenant) => tenant['id'] == options.headers['X-Tenant-ID'],
          ),
        },
      ),
      '/attendance/me/today' => (
        200,
        {
          'data': {
            'occurrence': null,
            'candidate_work_date': '2026-12-25',
            'timezone': 'Asia/Jakarta',
            'can_clock_in': canClockIn,
            'can_clock_out': false,
            'reason': canClockIn ? null : 'outside_window',
          },
        },
      ),
      '/attendance/me/profile' => (
        200,
        {
          'data': {'id': 'employee-a'},
        },
      ),
      '/attendance/me/records' => (
        200,
        {
          'data': <Object>[],
          'meta': {'current_page': 1, 'last_page': 1},
        },
      ),
      _ => (404, {'message': 'Not found.'}),
    };
  }

  @override
  void close({bool force = false}) {}
}

Map<String, Object?> _tenant(String id) => {
  'id': id,
  'name': 'PT $id',
  'role': 'employee',
};

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 40; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _start(WidgetTester tester, _Server server) async {
  tester.view.physicalSize = const Size(420, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const ProviderScope(child: OrvantaApp()));
  final container = ProviderScope.containerOf(
    tester.element(find.byType(OrvantaApp)),
  );
  container.read(apiClientProvider).dio.httpClientAdapter = server;
  await _settle(tester);
}

void _leaveAndReturn(WidgetTester tester) {
  for (final state in [
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
    AppLifecycleState.hidden,
    AppLifecycleState.inactive,
    AppLifecycleState.resumed,
  ]) {
    tester.binding.handleAppLifecycleStateChanged(state);
  }
}

Future<void> _loadFont(String family, List<String> files) {
  final loader = FontLoader(family);
  for (final file in files) {
    loader.addFont(rootBundle.load('assets/fonts/$file'));
  }
  return loader.load();
}

void main() {
  // Lebar huruf bawaan tes membuat layar pembuka meluap.
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await _loadFont('PlusJakartaSans', [
      'plus_jakarta_sans/PlusJakartaSans-Regular.ttf',
      'plus_jakarta_sans/PlusJakartaSans-Bold.ttf',
    ]);
    await _loadFont('Inter', [
      'inter/Inter-Regular.ttf',
      'inter/Inter-Bold.ttf',
    ]);
  });

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({'auth_token': 'token-a'});
  });

  testWidgets('employee of two companies picks one and enters the app', (
    tester,
  ) async {
    await _start(tester, _Server([_tenant('a'), _tenant('b')]));
    expect(find.byType(TenantSelectionScreen), findsOneWidget);

    await tester.tap(find.text('PT b'));
    await _settle(tester);

    expect(find.byType(EmployeeDashboardScreen), findsOneWidget);
    expect(await SecureStorage().getTenantId(), 'b');
  });

  testWidgets('company selection offers logout', (tester) async {
    await _start(tester, _Server([_tenant('a'), _tenant('b')]));

    await tester.tap(find.text('Keluar'));
    await _settle(tester);

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(await SecureStorage().getToken(), isNull);
  });

  testWidgets('account without a company sees the reason once and can logout', (
    tester,
  ) async {
    final server = _Server([]);
    await _start(tester, server);

    expect(find.textContaining('belum terhubung ke perusahaan'), findsOne);
    expect(server.calls.where((path) => path == '/tenants'), hasLength(1));

    await tester.tap(find.text('Keluar'));
    await _settle(tester);
    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testWidgets('expired session closes open dialogs and returns to login', (
    tester,
  ) async {
    final server = _Server([_tenant('a')]);
    await _start(tester, server);
    showDialog<void>(
      context: tester.element(find.byType(EmployeeDashboardScreen)),
      builder: (_) => const AlertDialog(title: Text('Dialog lama')),
    );
    await _settle(tester);

    server.expired = true;
    _leaveAndReturn(tester);
    await _settle(tester);

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.text('Dialog lama'), findsNothing);
    expect(find.text('Sesi berakhir. Silakan masuk kembali.'), findsOneWidget);
    expect(await SecureStorage().getToken(), isNull);
  });

  testWidgets('returning to the app refreshes the attendance status', (
    tester,
  ) async {
    final server = _Server([_tenant('a')]);
    await _start(tester, server);
    expect(find.text('Di luar waktu absensi masuk'), findsWidgets);

    server.canClockIn = true;
    _leaveAndReturn(tester);
    await _settle(tester);

    expect(find.text('Absensi masuk tersedia'), findsOneWidget);
    await tester.tap(find.byType(NavigationDestination).at(1));
    await _settle(tester);
    expect(find.text('Absensi masuk tersedia'), findsOneWidget);
  });

  testWidgets('dashboard shortcut opens the attendance history', (
    tester,
  ) async {
    await _start(tester, _Server([_tenant('a')]));

    await tester.tap(find.text('Riwayat Absensi'));
    await _settle(tester);

    expect(find.text('Belum ada riwayat absensi.'), findsOneWidget);
  });

  testWidgets('login failure and date picker are shown in Indonesian', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({});
    await _start(tester, _Server([]));
    await tester.enterText(find.byType(TextFormField).first, 'a@example.test');
    await tester.enterText(find.byType(TextFormField).last, 'salah');
    await tester.tap(find.text('Masuk'));
    await _settle(tester);
    expect(find.textContaining('kata sandi salah'), findsOneWidget);
    expect(find.text('Invalid credentials.'), findsNothing);

    showDatePicker(
      context: tester.element(find.byType(LoginScreen)),
      initialDate: DateTime(2026, 12, 25),
      firstDate: DateTime(2026),
      lastDate: DateTime(2027),
    );
    await _settle(tester);
    expect(find.text('Desember 2026'), findsOneWidget);
  });

  test(
    'a session that is not remembered never reaches the device storage',
    () async {
      FlutterSecureStorage.setMockInitialValues({'auth_token': 'old'});
      final storage = SecureStorage();

      await storage.saveToken('temporary', remember: false);
      expect(await storage.getToken(), 'temporary');
      expect(await SecureStorage().getToken(), isNull);

      await storage.saveToken('remembered');
      expect(await SecureStorage().getToken(), 'remembered');

      await storage.clearSession();
      expect(await storage.getToken(), isNull);
    },
  );
}

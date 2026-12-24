import 'dart:async';
import 'dart:convert';

import 'package:absensi/core/network/api_interceptors.dart';
import 'package:absensi/core/storage/secure_storage.dart';
import 'package:absensi/features/auth/models/user_model.dart';
import 'package:absensi/features/dashboard/data/employee_dashboard_repository.dart';
import 'package:absensi/features/dashboard/presentation/employee_dashboard_screen.dart';
import 'package:absensi/features/tenant/models/tenant_model.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _Storage extends SecureStorage {
  @override
  Future<String?> getToken() async => 'test-token';

  @override
  Future<String?> getTenantId() async => 'other-tenant';
}

class _Adapter implements HttpClientAdapter {
  final requests = <RequestOptions>[];
  final responses = <Completer<ResponseBody>>[];
  final _waiters = <int, Completer<void>>{};

  Future<void> waitForRequest(int index) {
    if (requests.length > index) return Future.value();
    return (_waiters[index] ??= Completer<void>()).future;
  }

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) {
    requests.add(options);
    _waiters.remove(requests.length - 1)?.complete();
    final response = Completer<ResponseBody>();
    responses.add(response);
    return response.future;
  }

  void respond(int index, Object data, {int status = 200}) {
    responses[index].complete(
      ResponseBody.fromString(
        jsonEncode(data),
        status,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      ),
    );
  }

  @override
  void close({bool force = false}) {}
}

Map<String, Object?> _today({
  String? reason,
  bool canClockIn = false,
  bool canClockOut = false,
  Map<String, Object?>? occurrence,
  String? workDate = '2026-12-01',
}) => {
  'data': {
    'occurrence': occurrence,
    'candidate_work_date': workDate,
    'timezone': 'Asia/Jakarta',
    'can_clock_in': canClockIn,
    'can_clock_out': canClockOut,
    'reason': reason,
  },
};

void main() {
  late _Adapter adapter;
  late EmployeeDashboardRepository repository;

  setUp(() {
    adapter = _Adapter();
    final dio = Dio()..httpClientAdapter = adapter;
    dio.interceptors.add(ApiInterceptors(_Storage()));
    repository = EmployeeDashboardRepository(dio);
  });

  test('uses the selected tenant and validates the server response', () async {
    final result = repository.today('tenant-a');
    await adapter.waitForRequest(0);
    expect(adapter.requests.single.path, '/attendance/me/today');
    expect(adapter.requests.single.headers['X-Tenant-ID'], 'tenant-a');
    expect(
      adapter.requests.single.headers['Authorization'],
      'Bearer test-token',
    );
    adapter.respond(0, _today(canClockIn: true));
    expect((await result).canClockIn, isTrue);

    final malformed = repository.today('tenant-a');
    await adapter.waitForRequest(1);
    adapter.respond(1, {
      'data': {'can_clock_in': true},
    });
    await expectLater(malformed, throwsFormatException);
  });

  testWidgets('loads server data, handles errors and retries', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: EmployeeDashboardScreen(
            user: const UserModel(name: 'Karyawan', email: 'user@example.test'),
            tenant: const TenantModel(
              id: 'tenant-a',
              name: 'A',
              role: 'employee',
            ),
            repository: repository,
            onAccountPressed: () {},
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Memuat status absensi...'), findsOneWidget);
    adapter.respond(0, {'code': 'EMPLOYEE_NOT_LINKED'}, status: 404);
    await tester.pumpAndSettle();
    expect(find.text('Akun belum terhubung ke data karyawan.'), findsOneWidget);

    await tester.tap(find.text('Coba lagi'));
    await tester.pump(const Duration(milliseconds: 100));
    adapter.respond(
      1,
      _today(
        canClockOut: true,
        occurrence: {
          'status': 'clocked_in',
          'shift': {'name': 'Shift Malam'},
          'work_location': {'name': 'Kantor'},
          'clocked_in_at': '2026-12-01T14:00:00Z',
          'clocked_out_at': null,
        },
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Shift Malam'), findsOneWidget);
    expect(
      find.text('Tanggal kerja: 2026-12-01 (Asia/Jakarta)'),
      findsOneWidget,
    );
    expect(find.text('Sudah absensi masuk'), findsOneWidget);
    expect(find.text('Absensi tercatat'), findsOneWidget);
    expect(find.textContaining('Masuk: '), findsOneWidget);
    expect(find.textContaining('Pulang: '), findsNothing);
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Absensi Pulang'),
          )
          .onPressed,
      isNull,
    );
  });

  testWidgets('does not infer absence when the server returns no schedule', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: EmployeeDashboardScreen(
            user: const UserModel(name: 'Karyawan', email: 'user@example.test'),
            tenant: const TenantModel(
              id: 'tenant-a',
              name: 'A',
              role: 'employee',
            ),
            repository: repository,
            onAccountPressed: () {},
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    adapter.respond(0, _today(reason: 'not_scheduled', workDate: null));
    await tester.pumpAndSettle();
    expect(find.text('Tidak ada jadwal kerja'), findsOneWidget);
    expect(
      find.text('Tanggal kerja belum tersedia dari server.'),
      findsOneWidget,
    );
    expect(find.text('Belum Absensi'), findsNothing);
    expect(find.text('Absensi tercatat'), findsNothing);
  });

  testWidgets('tenant changes discard an earlier in-flight response', (
    tester,
  ) async {
    Widget screen(String tenantId) => MaterialApp(
      home: Scaffold(
        body: EmployeeDashboardScreen(
          user: const UserModel(name: 'Karyawan', email: 'user@example.test'),
          tenant: TenantModel(id: tenantId, name: tenantId, role: 'employee'),
          repository: repository,
          onAccountPressed: () {},
        ),
      ),
    );

    await tester.pumpWidget(screen('tenant-a'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpWidget(screen('tenant-b'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(adapter.requests.last.headers['X-Tenant-ID'], 'tenant-b');
    adapter.respond(1, _today(reason: 'completed'));
    await tester.pumpAndSettle();
    expect(find.text('Absensi selesai'), findsOneWidget);

    adapter.respond(0, _today(reason: 'not_scheduled'));
    await tester.pumpAndSettle();
    expect(find.text('Absensi selesai'), findsOneWidget);
    expect(find.text('Tidak ada jadwal kerja'), findsNothing);
  });
}

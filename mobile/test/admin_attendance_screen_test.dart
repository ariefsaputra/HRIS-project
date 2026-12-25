import 'dart:async';
import 'dart:convert';

import 'package:absensi/core/theme/app_theme.dart';
import 'package:absensi/features/attendance/presentation/employee_attendance_screen.dart';
import 'package:absensi/features/attendance_admin/presentation/admin_attendance_screen.dart';
import 'package:absensi/features/attendance_admin/data/admin_attendance_repository.dart';
import 'package:absensi/features/auth/models/user_model.dart';
import 'package:absensi/features/dashboard/presentation/admin_dashboard_screen.dart';
import 'package:absensi/features/tenant/models/tenant_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:absensi/core/theme/app_icons.dart';

import 'support/test_app.dart';

void main() {
  const tenant = TenantModel(id: '1', name: 'Perusahaan Contoh', role: 'hr');
  const user = UserModel(name: 'Admin', email: 'admin@example.test');

  testWidgets('HR loads recorded attendance for the selected date and tenant', (
    tester,
  ) async {
    final adapter = _AttendanceAdapter();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: mainNavigation(
          user: user,
          tenant: tenant,
          adminAttendanceRepository: AdminAttendanceRepository(
            Dio()..httpClientAdapter = adapter,
          ),
        ),
      ),
    );
    await tester.tap(find.byType(NavigationDestination).at(2));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pilih tanggal'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.edit_outlined));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '11/12/2026');
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(adapter.requests.map((request) => request.path), [
      '/attendance/records',
      '/reports/attendance/daily',
    ]);
    expect(
      adapter.requests.every((r) => r.headers['X-Tenant-ID'] == tenant.id),
      isTrue,
    );
    expect(adapter.requests.first.queryParameters, {
      'from': '2026-11-12',
      'to': '2026-11-12',
      'page': 1,
      'per_page': 20,
    });
    expect(find.text('Employee One'), findsOneWidget);
    expect(find.text('Clock-in tercatat: 2'), findsOneWidget);
    expect(find.text('Terlambat: 1'), findsOneWidget);
    await tester.ensureVisible(find.text('Berikutnya'));
    await tester.tap(find.text('Berikutnya'));
    await tester.pumpAndSettle();
    expect(adapter.requests[2].queryParameters['page'], 2);
    expect(
      find.text('Tidak ada clock-in tercatat pada tanggal ini.'),
      findsOneWidget,
    );
    expect(
      find.textContaining('Data kosong tidak menunjukkan ketidakhadiran.'),
      findsOneWidget,
    );
  });

  testWidgets('attendance displays authorization errors and retries', (
    tester,
  ) async {
    final adapter = _AttendanceAdapter()..status = 403;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AdminAttendanceScreen(
            tenant: tenant,
            repository: AdminAttendanceRepository(
              Dio()..httpClientAdapter = adapter,
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Pilih tanggal'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.edit_outlined));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '11/12/2026');
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(
      find.text('Anda tidak memiliki izin melihat absensi.'),
      findsOneWidget,
    );
    adapter.status = 200;
    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();
    expect(find.text('Employee One'), findsOneWidget);
  });

  testWidgets('attendance clears and ignores a stale tenant response', (
    tester,
  ) async {
    final adapter = _AttendanceAdapter()..waits['a'] = Completer<void>();
    final repository = AdminAttendanceRepository(
      Dio()..httpClientAdapter = adapter,
    );
    Widget screen(String id) => MaterialApp(
      home: Scaffold(
        body: AdminAttendanceScreen(
          tenant: TenantModel(id: id, name: id, role: 'hr'),
          repository: repository,
        ),
      ),
    );
    await tester.pumpWidget(screen('a'));
    await tester.tap(find.text('Pilih tanggal'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.edit_outlined));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '11/12/2026');
    await tester.tap(find.text('OK'));
    await tester.pump();
    await tester.pumpWidget(screen('b'));
    adapter.waits['a']!.complete();
    await tester.pumpAndSettle();
    expect(find.text('Employee One'), findsNothing);
    expect(find.text('Pilih tanggal untuk memuat absensi.'), findsOneWidget);
    expect(adapter.requests, hasLength(1));
  });

  testWidgets('HR can open attendance from tab and dashboard', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: mainNavigation(user: user, tenant: tenant),
      ),
    );

    await tester.tap(find.byType(NavigationDestination).at(2));
    await tester.pumpAndSettle();
    expect(find.byType(AdminAttendanceScreen), findsOneWidget);
    expect(find.text('Pilih tanggal untuk memuat absensi.'), findsOneWidget);
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      2,
    );

    await tester.tap(find.byIcon(AppIcons.homeOutlined));
    await tester.pumpAndSettle();
    final shortcut = find.descendant(
      of: find.byType(AdminDashboardScreen),
      matching: find.text('Absensi'),
    );
    await tester.ensureVisible(shortcut);
    await tester.tap(shortcut);
    await tester.pumpAndSettle();
    expect(find.byType(AdminAttendanceScreen), findsOneWidget);
  });

  testWidgets('employee role does not see the HR attendance screen', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: mainNavigation(
          user: user,
          tenant: TenantModel(id: '1', name: 'Perusahaan', role: 'employee'),
        ),
      ),
    );

    await tester.tap(find.byType(NavigationDestination).at(1));
    await tester.pumpAndSettle();
    expect(find.byType(AdminAttendanceScreen), findsNothing);
    expect(find.byType(EmployeeAttendanceScreen), findsOneWidget);
  });

  testWidgets('attendance screen fits small screens with enlarged text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.5)),
          child: Scaffold(
            body: AdminAttendanceScreen(
              tenant: tenant,
              repository: AdminAttendanceRepository(FakeApi().dio()),
            ),
          ),
        ),
      ),
    );

    await tester.ensureVisible(
      find.text('Pilih tanggal untuk memuat absensi.'),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}

class _AttendanceAdapter implements HttpClientAdapter {
  final requests = <RequestOptions>[];
  final waits = <String, Completer<void>>{};
  int status = 200;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final tenant = options.headers['X-Tenant-ID'] as String;
    if (waits[tenant] case final wait?) await wait.future;
    final page = options.queryParameters['page'];
    final body = status != 200
        ? {'message': 'denied'}
        : options.path == '/reports/attendance/daily'
        ? {
            'data': {'records': 2, 'late': 1},
          }
        : {
            'data': page == 1
                ? [
                    {
                      'employee': {
                        'name': 'Employee One',
                        'employee_number': 'EMP-1',
                      },
                      'work_date': '2026-11-12',
                      'status': 'clocked_in',
                      'arrival_status': 'late',
                    },
                  ]
                : [],
            'meta': {'current_page': page, 'last_page': 2, 'total': 2},
          };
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

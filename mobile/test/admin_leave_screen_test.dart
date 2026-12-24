import 'dart:async';
import 'dart:convert';

import 'package:absensi/app/navigation/main_navigation_screen.dart';
import 'package:absensi/app/navigation/widgets/global_bottom_navigation.dart';
import 'package:absensi/core/theme/app_theme.dart';
import 'package:absensi/features/auth/models/user_model.dart';
import 'package:absensi/features/leave/presentation/admin_leave_screen.dart';
import 'package:absensi/features/leave/data/admin_leave_repository.dart';
import 'package:absensi/features/profile/presentation/account_screen.dart';
import 'package:absensi/features/tenant/models/tenant_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:absensi/core/theme/app_icons.dart';

void main() {
  const tenant = TenantModel(id: '1', name: 'Perusahaan Contoh', role: 'hr');
  const user = UserModel(name: 'Admin', email: 'admin@example.test');

  testWidgets('HR reads paginated leave requests without approval actions', (
    tester,
  ) async {
    final adapter = _LeaveAdapter();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: MainNavigationScreen(
          user: user,
          tenant: tenant,
          adminLeaveRepository: AdminLeaveRepository(
            Dio()..httpClientAdapter = adapter,
          ),
        ),
      ),
    );
    await tester.ensureVisible(find.text('Cuti'));
    await tester.tap(find.text('Cuti'));
    await tester.pumpAndSettle();
    expect(adapter.requests.single.path, '/leave/requests');
    expect(adapter.requests.single.headers['X-Tenant-ID'], tenant.id);
    expect(find.text('1 employee 1'), findsOneWidget);
    expect(find.textContaining('EMP-1 · Annual'), findsOneWidget);
    expect(find.textContaining('Persetujuan tidak tersedia'), findsOneWidget);
    await tester.ensureVisible(find.text('Berikutnya'));
    await tester.tap(find.text('Berikutnya'));
    await tester.pumpAndSettle();
    expect(adapter.requests.last.queryParameters['page'], 2);
    expect(find.text('1 employee 2'), findsOneWidget);
  });

  testWidgets('leave handles forbidden and invalid responses and retry', (
    tester,
  ) async {
    final adapter = _LeaveAdapter()..status = 403;
    await tester.pumpWidget(
      MaterialApp(
        home: AdminLeaveScreen(
          tenant: tenant,
          repository: AdminLeaveRepository(Dio()..httpClientAdapter = adapter),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Anda tidak memiliki izin melihat cuti.'), findsOneWidget);
    adapter.status = 200;
    adapter.malformed = true;
    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();
    expect(find.text('Respons cuti tidak valid.'), findsOneWidget);
    adapter.malformed = false;
    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();
    expect(find.text('1 employee 1'), findsOneWidget);
  });

  testWidgets('leave ignores a stale tenant response', (tester) async {
    final adapter = _LeaveAdapter()..waits['a'] = Completer<void>();
    final repository = AdminLeaveRepository(Dio()..httpClientAdapter = adapter);
    Widget screen(String id) => MaterialApp(
      home: AdminLeaveScreen(
        tenant: TenantModel(id: id, name: id, role: 'hr'),
        repository: repository,
      ),
    );
    await tester.pumpWidget(screen('a'));
    await tester.pump();
    await tester.pumpWidget(screen('b'));
    await tester.pumpAndSettle();
    expect(find.text('b employee 1'), findsOneWidget);
    adapter.waits['a']!.complete();
    await tester.pumpAndSettle();
    expect(find.text('a employee 1'), findsNothing);
    expect(find.text('b employee 1'), findsOneWidget);
  });

  testWidgets('HR can open leave screen and return to dashboard', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const MainNavigationScreen(user: user, tenant: tenant),
      ),
    );

    await tester.ensureVisible(find.text('Cuti'));
    await tester.tap(find.text('Cuti'));
    await tester.pumpAndSettle();

    expect(find.byType(AdminLeaveScreen), findsOneWidget);
    expect(find.text(tenant.name), findsOneWidget);
    expect(find.text('Data cuti belum terhubung'), findsOneWidget);
    expect(find.byType(GlobalBottomNavigation), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(AdminLeaveScreen), findsNothing);
    expect(find.text('Menu Utama'), findsOneWidget);
  });

  testWidgets('bottom navigation works from leave screen', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const MainNavigationScreen(user: user, tenant: tenant),
      ),
    );

    await tester.ensureVisible(find.text('Cuti'));
    await tester.tap(find.text('Cuti'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(NavigationDestination).at(1));
    await tester.pumpAndSettle();

    expect(find.byType(AdminLeaveScreen), findsNothing);
    expect(find.text('Cari karyawan'), findsOneWidget);
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      1,
    );
  });

  testWidgets('leave opens notifications and account from navigation', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const MainNavigationScreen(user: user, tenant: tenant),
      ),
    );

    await tester.ensureVisible(find.text('Cuti'));
    await tester.tap(find.text('Cuti'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Notifikasi'));
    await tester.pumpAndSettle();
    expect(find.text('Notifikasi belum terhubung'), findsOneWidget);

    await tester.tap(find.byTooltip('Notifikasi'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(AppIcons.personOutlineRounded));
    await tester.pumpAndSettle();
    expect(find.byType(AdminLeaveScreen), findsNothing);
    expect(find.byType(AccountScreen), findsOneWidget);
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      4,
    );
  });

  testWidgets('employee role does not see HR leave menu', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: MainNavigationScreen(
          user: user,
          tenant: TenantModel(id: '1', name: 'Perusahaan', role: 'employee'),
        ),
      ),
    );

    expect(find.byType(AdminLeaveScreen), findsNothing);
    expect(find.text('Cuti'), findsNothing);
  });

  testWidgets('leave screen fits small screens with enlarged text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(1.5)),
          child: AdminLeaveScreen(tenant: tenant),
        ),
      ),
    );

    await tester.ensureVisible(find.text('Data cuti belum terhubung'));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}

class _LeaveAdapter implements HttpClientAdapter {
  final requests = <RequestOptions>[];
  final waits = <String, Completer<void>>{};
  int status = 200;
  bool malformed = false;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final tenant = options.headers['X-Tenant-ID'] as String;
    if (waits[tenant] case final wait?) await wait.future;
    final page = options.queryParameters['page'] as int;
    final body = status != 200
        ? {'message': 'denied'}
        : malformed
        ? {'data': []}
        : {
            'data': [
              {
                'employee': {
                  'name': '$tenant employee $page',
                  'employee_number': 'EMP-$page',
                },
                'leave_type': {'name': 'Annual'},
                'start_date': '2026-12-01',
                'end_date': '2026-12-02',
                'status': 'pending',
              },
            ],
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

import 'dart:async';
import 'dart:convert';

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

import 'support/test_app.dart';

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
        home: mainNavigation(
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
    expect(find.text('EMP-1'), findsOneWidget);
    expect(find.text('Menunggu'), findsOneWidget);
    expect(find.text('Annual\n01/12/2026 – 02/12/2026'), findsOneWidget);
    expect(find.textContaining('Keputusan hanya untuk owner'), findsOneWidget);
    expect(find.text('Setujui'), findsNothing);
    await tester.ensureVisible(find.text('Berikutnya'));
    await tester.tap(find.text('Berikutnya'));
    await tester.pumpAndSettle();
    expect(adapter.requests.last.queryParameters['page'], 2);
    expect(find.text('1 employee 2'), findsOneWidget);
  });

  testWidgets('owner approves and rejects a leave request', (tester) async {
    final adapter = _LeaveAdapter();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: AdminLeaveScreen(
          tenant: const TenantModel(id: '1', name: 'Contoh', role: 'owner'),
          repository: AdminLeaveRepository(Dio()..httpClientAdapter = adapter),
        ),
      ),
    );
    Future<void> tap(String text) async {
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text(text));
      await tester.pumpAndSettle();
      await tester.tap(find.text(text));
      await tester.pumpAndSettle();
    }

    await tap('Setujui');
    expect(adapter.requests, hasLength(1));
    await tap('Ya, setujui');
    final approval = adapter.requests[1];
    expect(approval.path, '/leave/requests/leave-1/decision');
    expect(approval.headers['X-Tenant-ID'], '1');
    expect(approval.data, {'decision': 'approve'});
    expect(adapter.requests, hasLength(3));

    await tap('Tolak');
    await tap('Ya, tolak');
    expect(find.text('Alasan wajib diisi.'), findsOneWidget);
    expect(adapter.requests, hasLength(3));
    await tester.enterText(find.byType(TextField), ' Jadwal penuh ');
    adapter.decisionCode = 'LEAVE_REQUEST_NOT_PENDING';
    await tap('Ya, tolak');
    expect(adapter.requests[3].data, {
      'decision': 'reject',
      'reason': 'Jadwal penuh',
    });
    expect(find.textContaining('sudah diputuskan'), findsOneWidget);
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
        home: mainNavigation(user: user, tenant: tenant),
      ),
    );

    await tester.ensureVisible(find.text('Cuti'));
    await tester.tap(find.text('Cuti'));
    await tester.pumpAndSettle();

    expect(find.byType(AdminLeaveScreen), findsOneWidget);
    expect(find.text(tenant.name), findsOneWidget);
    expect(find.text('Coba lagi'), findsOneWidget);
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
        home: mainNavigation(user: user, tenant: tenant),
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
        home: mainNavigation(user: user, tenant: tenant),
      ),
    );

    await tester.ensureVisible(find.text('Cuti'));
    await tester.tap(find.text('Cuti'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Notifikasi'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Notifikasi tidak dapat dimuat'),
      findsOneWidget,
    );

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
      MaterialApp(
        home: mainNavigation(
          user: user,
          tenant: TenantModel(id: '1', name: 'Perusahaan', role: 'employee'),
        ),
      ),
    );

    expect(find.byType(AdminLeaveScreen), findsNothing);
    expect(find.text('Cuti'), findsNothing);
    await tester.pumpAndSettle();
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
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.5)),
          child: AdminLeaveScreen(
            tenant: tenant,
            repository: AdminLeaveRepository(FakeApi().dio()),
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Coba lagi'));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}

class _LeaveAdapter implements HttpClientAdapter {
  final requests = <RequestOptions>[];
  final waits = <String, Completer<void>>{};
  int status = 200;
  bool malformed = false;
  String? decisionCode;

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
      return ResponseBody.fromString(
        jsonEncode({'code': decisionCode}),
        decisionCode == null ? 200 : 409,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    }
    final page = options.queryParameters['page'] as int;
    final body = status != 200
        ? {'message': 'denied'}
        : malformed
        ? {'data': []}
        : {
            'data': [
              {
                'id': 'leave-$page',
                'reason': 'Acara keluarga',
                'can_decide': true,
                'current_approval_step': 1,
                'approval_steps': [
                  {'step_order': 1, 'status': 'pending'},
                ],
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

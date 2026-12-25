import 'dart:async';

import 'package:absensi/core/theme/app_theme.dart';
import 'package:absensi/features/auth/models/user_model.dart';
import 'package:absensi/features/dashboard/presentation/admin_dashboard_screen.dart';
import 'package:absensi/features/dashboard/data/dashboard_repository.dart';
import 'package:absensi/features/reports/presentation/admin_reports_screen.dart';
import 'package:absensi/features/tenant/models/tenant_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:absensi/core/theme/app_icons.dart';

import 'support/test_app.dart';

void main() {
  const tenant = TenantModel(id: '1', name: 'Perusahaan Contoh', role: 'hr');
  const user = UserModel(name: 'Admin', email: 'admin@example.test');

  testWidgets('reports load selected period and retry authorization errors', (
    tester,
  ) async {
    final repository = _ReportsRepository()..forbidden = true;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: mainNavigation(
          user: user,
          tenant: tenant,
          dashboardRepository: repository,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(AppIcons.barChartOutlined));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pilih periode laporan'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.edit_outlined));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), '01/02/2026');
    await tester.enterText(find.byType(TextField).at(1), '02/03/2026');
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(
      find.text('Anda tidak memiliki izin melihat laporan.'),
      findsOneWidget,
    );
    repository.forbidden = false;
    await tester.ensureVisible(find.text('Coba lagi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();
    expect(repository.tenantId, tenant.id);
    expect(repository.range!.start, DateTime(2026, 1, 2));
    expect(repository.range!.end, DateTime(2026, 2, 3));
    expect(find.text('17'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.text('4'), findsOneWidget);
    expect(
      find.textContaining('Cuti berdasarkan tanggal mulai'),
      findsOneWidget,
    );
  });

  testWidgets('reports clear old tenant data and ignore stale results', (
    tester,
  ) async {
    final repository = _ReportsRepository()
      ..pending = Completer<DashboardReport>();
    Widget screen(String id) => MaterialApp(
      home: Scaffold(
        body: AdminReportsScreen(
          tenant: TenantModel(id: id, name: id, role: 'hr'),
          repository: repository,
        ),
      ),
    );
    await tester.pumpWidget(screen('a'));
    await tester.tap(find.text('Pilih periode laporan'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.edit_outlined));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), '01/02/2026');
    await tester.enterText(find.byType(TextField).at(1), '02/03/2026');
    await tester.tap(find.text('OK'));
    await tester.pump();
    await tester.pumpWidget(screen('b'));
    repository.pending!.complete(
      const DashboardReport(
        recordedAttendance: 17,
        pendingLeave: 3,
        publishedPayslips: 4,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('17'), findsNothing);
    expect(find.text('Pilih periode untuk memuat laporan.'), findsOneWidget);
  });

  testWidgets('HR can open reports from tab and dashboard', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: mainNavigation(user: user, tenant: tenant),
      ),
    );

    await tester.tap(find.byIcon(AppIcons.barChartOutlined));
    await tester.pumpAndSettle();
    expect(find.byType(AdminReportsScreen), findsOneWidget);
    expect(find.text(tenant.name), findsOneWidget);
    expect(find.text('Pilih periode untuk memuat laporan.'), findsOneWidget);
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      3,
    );

    await tester.tap(find.byIcon(AppIcons.homeOutlined));
    await tester.pumpAndSettle();
    final shortcut = find.descendant(
      of: find.byType(AdminDashboardScreen),
      matching: find.text('Laporan'),
    );
    await tester.ensureVisible(shortcut);
    await tester.tap(shortcut);
    await tester.pumpAndSettle();
    expect(find.byType(AdminReportsScreen), findsOneWidget);
  });

  testWidgets('employee role does not see HR reports', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: mainNavigation(
          user: user,
          tenant: TenantModel(id: '1', name: 'Perusahaan', role: 'employee'),
        ),
      ),
    );

    expect(find.byType(AdminReportsScreen), findsNothing);
    expect(find.text('Laporan'), findsNothing);
    await tester.pumpAndSettle();
  });

  testWidgets('reports screen fits small screens with enlarged text', (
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
            body: AdminReportsScreen(
              tenant: tenant,
              repository: DashboardRepository(FakeApi().dio()),
            ),
          ),
        ),
      ),
    );

    await tester.ensureVisible(
      find.text('Pilih periode untuk memuat laporan.'),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}

class _ReportsRepository extends DashboardRepository {
  _ReportsRepository() : super(Dio());

  bool forbidden = false;
  String? tenantId;
  DateTimeRange? range;
  Completer<DashboardReport>? pending;

  @override
  Future<int> activeEmployees(String tenantId) async => 1;

  @override
  Future<DashboardReport> report(String tenantId, DateTimeRange range) {
    this.tenantId = tenantId;
    this.range = range;
    if (forbidden) {
      final options = RequestOptions(path: '/reports/leave');
      return Future.error(
        DioException(
          requestOptions: options,
          response: Response(requestOptions: options, statusCode: 403),
        ),
      );
    }
    return pending?.future ??
        Future.value(
          const DashboardReport(
            recordedAttendance: 17,
            pendingLeave: 3,
            publishedPayslips: 4,
          ),
        );
  }
}

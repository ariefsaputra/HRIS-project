import 'dart:async';

import 'package:dio/dio.dart';
import 'package:absensi/app/navigation/main_navigation_screen.dart';
import 'package:absensi/features/attendance_admin/presentation/admin_attendance_screen.dart';
import 'package:absensi/features/auth/models/user_model.dart';
import 'package:absensi/features/dashboard/data/dashboard_repository.dart';
import 'package:absensi/features/dashboard/presentation/admin_dashboard_screen.dart';
import 'package:absensi/features/dashboard/presentation/admin_feature_preview_screen.dart';
import 'package:absensi/features/employee/presentation/employee_list_screen.dart';
import 'package:absensi/features/leave/presentation/admin_leave_screen.dart';
import 'package:absensi/features/tenant/models/tenant_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:absensi/core/theme/app_icons.dart';

void main() {
  const tenant = TenantModel(
    id: 'tenant-1',
    name: 'Perusahaan Contoh',
    role: 'hr',
  );

  for (final (label, screen, isSubpage) in [
    ('Karyawan Aktif', EmployeeListScreen, false),
    ('Absensi Tercatat', AdminAttendanceScreen, false),
    ('Cuti Menunggu', AdminLeaveScreen, true),
    ('Payslip Terbit', AdminFeaturePreviewScreen, true),
  ]) {
    testWidgets('$label opens its screen and returns to dashboard', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: MainNavigationScreen(
            user: UserModel(name: 'Admin', email: 'admin@example.test'),
            tenant: tenant,
          ),
        ),
      );
      final card = find
          .ancestor(of: find.text(label), matching: find.byType(InkWell))
          .first;
      await tester.ensureVisible(card);
      await tester.tapAt(tester.getTopLeft(card) + const Offset(12, 12));
      await tester.pumpAndSettle();
      expect(find.byType(screen), findsOneWidget);
      if (label == 'Payslip Terbit') {
        expect(
          tester
              .widget<AdminFeaturePreviewScreen>(
                find.byType(AdminFeaturePreviewScreen),
              )
              .page,
          AdminPreviewPage.payroll,
        );
        expect(
          find.text('Tampilan ini belum terhubung ke sistem.'),
          findsOneWidget,
        );
      }
      if (isSubpage) {
        await tester.pageBack();
      } else {
        await tester.tap(find.byIcon(AppIcons.homeOutlined));
      }
      await tester.pumpAndSettle();
      expect(find.byType(AdminDashboardScreen), findsOneWidget);
    });
  }

  testWidgets('summary cards are disabled without navigation callbacks', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: AdminDashboardScreen(tenant: tenant)),
      ),
    );
    for (final label in [
      'Karyawan Aktif',
      'Absensi Tercatat',
      'Cuti Menunggu',
      'Payslip Terbit',
    ]) {
      final card = find
          .ancestor(of: find.text(label), matching: find.byType(InkWell))
          .first;
      expect(tester.widget<InkWell>(card).onTap, isNull);
    }
  });

  testWidgets('dashboard shows unavailable data and keeps menu feedback', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: AdminDashboardScreen(tenant: tenant)),
      ),
    );

    expect(find.text('Admin HR'), findsOneWidget);
    expect(find.text('Layanan ringkasan belum tersedia.'), findsOneWidget);
    expect(find.text('Belum ada API aktivitas dashboard.'), findsOneWidget);
    expect(find.text('128'), findsNothing);

    await tester.ensureVisible(find.text('Karyawan'));
    await tester.tap(find.text('Karyawan'));
    await tester.pump();

    expect(find.text('Menu Karyawan belum diimplementasikan.'), findsOneWidget);
  });

  testWidgets('pull down shows the refresh indicator', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AdminDashboardScreen(
            tenant: tenant,
            onRefresh: () =>
                Future<void>.delayed(const Duration(milliseconds: 1200)),
          ),
        ),
      ),
    );

    await tester.fling(find.text('Admin HR'), const Offset(0, 300), 1000);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(RefreshProgressIndicator), findsOneWidget);

    await tester.pumpAndSettle();
    expect(find.byType(RefreshProgressIndicator), findsNothing);
  });

  testWidgets('dashboard fits a small screen with enlarged text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.5)),
          child: const Scaffold(body: AdminDashboardScreen(tenant: tenant)),
        ),
      ),
    );

    await tester.ensureVisible(find.text('Aktivitas Terkini'));
    await tester.pump();

    expect(find.text('Aktivitas Terkini'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('dashboard clears stale values when tenant changes', (
    tester,
  ) async {
    final repository = _PendingRepository();
    Future<void> render(String id) => tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AdminDashboardScreen(
            tenant: TenantModel(id: id, name: 'Perusahaan', role: 'hr'),
            repository: repository,
          ),
        ),
      ),
    );

    await render('tenant-a');
    await tester.pump();
    await render('tenant-b');
    repository.requests['tenant-b']!.complete(7);
    await tester.pumpAndSettle();
    expect(find.text('7'), findsOneWidget);
    repository.requests['tenant-a']!.complete(42);
    await tester.pumpAndSettle();
    expect(find.text('42'), findsNothing);
    expect(find.text('7'), findsOneWidget);
  });

  testWidgets('dashboard displays authorization errors and allows retry', (
    tester,
  ) async {
    final repository = _ForbiddenRepository();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AdminDashboardScreen(tenant: tenant, repository: repository),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('Anda tidak memiliki izin untuk melihat ringkasan.'),
      findsOneWidget,
    );
    await tester.ensureVisible(find.text('Coba lagi'));
    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();
    expect(repository.calls, 2);
  });

  testWidgets('selected period loads report values', (tester) async {
    final repository = _ReportRepository();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AdminDashboardScreen(tenant: tenant, repository: repository),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Pilih periode untuk memuat laporan.'), findsOneWidget);
    await tester.ensureVisible(find.text('Pilih periode laporan'));
    await tester.tap(find.text('Pilih periode laporan'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.edit_outlined));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), '01/02/2026');
    await tester.enterText(find.byType(TextField).at(1), '02/03/2026');
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(repository.range?.start, DateTime(2026, 1, 2));
    expect(repository.range?.end, DateTime(2026, 2, 3));
    expect(find.text('17'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.text('4'), findsOneWidget);
  });
}

class _PendingRepository extends DashboardRepository {
  _PendingRepository() : super(Dio());

  final requests = <String, Completer<int>>{};

  @override
  Future<int> activeEmployees(String tenantId) {
    return (requests[tenantId] = Completer<int>()).future;
  }
}

class _ForbiddenRepository extends DashboardRepository {
  _ForbiddenRepository() : super(Dio());

  int calls = 0;

  @override
  Future<int> activeEmployees(String tenantId) async {
    calls++;
    final options = RequestOptions(path: '/reports/employees/active');
    throw DioException(
      requestOptions: options,
      response: Response(requestOptions: options, statusCode: 403),
    );
  }
}

class _ReportRepository extends DashboardRepository {
  _ReportRepository() : super(Dio());

  DateTimeRange? range;

  @override
  Future<int> activeEmployees(String tenantId) async => 8;

  @override
  Future<DashboardReport> report(
    String tenantId,
    DateTimeRange selected,
  ) async {
    range = selected;
    return const DashboardReport(
      recordedAttendance: 17,
      pendingLeave: 3,
      publishedPayslips: 4,
    );
  }
}

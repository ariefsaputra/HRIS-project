import 'package:absensi/app/navigation/widgets/global_app_bar.dart';
import 'package:absensi/core/theme/app_colors.dart';
import 'package:absensi/core/theme/app_theme.dart';
import 'package:absensi/features/attendance/presentation/attendance_history_screen.dart';
import 'package:absensi/features/attendance/presentation/employee_attendance_screen.dart';
import 'package:absensi/features/attendance/presentation/employee_schedule_screen.dart';
import 'package:absensi/features/attendance_admin/presentation/admin_attendance_screen.dart';
import 'package:absensi/features/auth/models/user_model.dart';
import 'package:absensi/features/tenant/models/tenant_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/test_app.dart';

void main() {
  const user = UserModel(name: 'Karyawan', email: 'employee@example.test');
  const employeeTenant = TenantModel(
    id: 'tenant-1',
    name: 'Perusahaan',
    role: 'employee',
  );

  testWidgets('attendance has a centered title and returns to the dashboard', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: mainNavigation(user: user, tenant: employeeTenant),
      ),
    );

    final appBar = find.descendant(
      of: find.byType(GlobalAppBar),
      matching: find.byType(AppBar),
    );
    expect(tester.widget<AppBar>(appBar).backgroundColor, AppColors.primary);

    await tester.tap(find.byType(NavigationDestination).at(1));
    await tester.pumpAndSettle();
    expect(tester.widget<AppBar>(appBar).backgroundColor, AppColors.primary);
    expect(tester.widget<AppBar>(appBar).centerTitle, isTrue);
    expect(
      find.descendant(
        of: find.byType(GlobalAppBar),
        matching: find.text('Absensi'),
      ),
      findsOneWidget,
    );
    expect(find.byType(BackButton), findsOneWidget);
    expect(find.byTooltip('Notifikasi'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(GlobalAppBar),
        matching: find.text(employeeTenant.name),
      ),
      findsOneWidget,
    );
  });

  testWidgets(
    'employee can open attendance without fabricated data or actions',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: mainNavigation(user: user, tenant: employeeTenant),
        ),
      );

      await tester.tap(find.byType(NavigationDestination).at(1));
      await tester.pumpAndSettle();
      expect(find.byType(EmployeeAttendanceScreen), findsOneWidget);
      expect(find.byType(AdminAttendanceScreen), findsNothing);
      expect(find.text('Coba lagi'), findsOneWidget);
      expect(find.textContaining('radius'), findsNothing);
      for (final finder in [
        find.widgetWithText(FilledButton, 'Absensi Masuk'),
        find.widgetWithText(OutlinedButton, 'Absensi Pulang'),
      ]) {
        expect(tester.widget<ButtonStyleButton>(finder).onPressed, isNull);
      }

      await tester.ensureVisible(find.text('Jadwal dan Rekap Bulanan'));
      await tester.tap(find.text('Jadwal dan Rekap Bulanan'));
      await tester.pumpAndSettle();
      expect(find.byType(EmployeeScheduleScreen), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      for (final menu in ['Riwayat Absensi', 'Pengajuan Koreksi Absensi']) {
        await tester.ensureVisible(find.text(menu));
        await tester.tap(find.text(menu));
        await tester.pumpAndSettle();
        expect(find.byType(AttendanceHistoryScreen), findsOneWidget);
        await tester.tap(
          find.descendant(
            of: find.byType(AttendanceHistoryScreen),
            matching: find.byType(BackButton),
          ),
        );
        await tester.pumpAndSettle();
      }
      expect(find.text('Belum Absensi'), findsNothing);
    },
  );

  testWidgets('attendance screen fits a small screen with enlarged text', (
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
          child: Scaffold(body: employeeAttendance()),
        ),
      ),
    );
    await tester.ensureVisible(find.text('Jadwal dan Rekap Bulanan'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('other roles retain their existing attendance screen', (
    tester,
  ) async {
    for (final role in ['owner', 'hr', 'other']) {
      await tester.pumpWidget(
        MaterialApp(
          key: ValueKey(role),
          home: mainNavigation(
            user: user,
            tenant: TenantModel(id: 'tenant-1', name: 'Perusahaan', role: role),
          ),
        ),
      );
      await tester.tap(
        find.byType(NavigationDestination).at(role == 'other' ? 1 : 2),
      );
      await tester.pumpAndSettle();
      expect(find.byType(EmployeeAttendanceScreen), findsNothing);
      if (role == 'other') {
        expect(
          find.textContaining('Peran akun Anda belum bisa'),
          findsOneWidget,
        );
      } else {
        expect(find.byType(AdminAttendanceScreen), findsOneWidget);
      }
    }
  });
}

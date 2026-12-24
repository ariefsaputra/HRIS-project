import 'package:absensi/app/navigation/main_navigation_screen.dart';
import 'package:absensi/app/navigation/widgets/global_app_bar.dart';
import 'package:absensi/core/theme/app_colors.dart';
import 'package:absensi/core/theme/app_theme.dart';
import 'package:absensi/features/attendance/presentation/employee_attendance_screen.dart';
import 'package:absensi/features/attendance_admin/presentation/admin_attendance_screen.dart';
import 'package:absensi/features/auth/models/user_model.dart';
import 'package:absensi/features/tenant/models/tenant_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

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
        home: const MainNavigationScreen(user: user, tenant: employeeTenant),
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
          home: const MainNavigationScreen(user: user, tenant: employeeTenant),
        ),
      );

      await tester.tap(find.byType(NavigationDestination).at(1));
      await tester.pumpAndSettle();
      expect(find.byType(EmployeeAttendanceScreen), findsOneWidget);
      expect(find.byType(AdminAttendanceScreen), findsNothing);
      expect(find.text('Jadwal belum tersedia'), findsOneWidget);
      expect(find.text('Lokasi kerja'), findsOneWidget);
      expect(find.textContaining('radius'), findsNothing);
      await tester.ensureVisible(find.text('Status absensi belum tersedia'));
      await tester.pumpAndSettle();
      expect(find.text('Status absensi belum tersedia'), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Absensi Masuk'),
            )
            .onPressed,
        isNull,
      );
      expect(
        tester
            .widget<OutlinedButton>(
              find.widgetWithText(OutlinedButton, 'Absensi Pulang'),
            )
            .onPressed,
        isNull,
      );
      await tester.ensureVisible(find.text('Riwayat Absensi'));
      await tester.pumpAndSettle();
      final history = tester.widget<ListTile>(
        find.widgetWithText(ListTile, 'Riwayat Absensi'),
      );
      expect(history.enabled, isFalse);
      expect(
        find.text('Koreksi dan rekap bulanan belum tersedia.'),
        findsOneWidget,
      );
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
        home: const MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(1.5)),
          child: Scaffold(body: EmployeeAttendanceScreen()),
        ),
      ),
    );
    await tester.ensureVisible(
      find.text('Koreksi dan rekap bulanan belum tersedia.'),
    );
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
          home: MainNavigationScreen(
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
        expect(find.text('Halaman Absensi'), findsOneWidget);
      } else {
        expect(find.byType(AdminAttendanceScreen), findsOneWidget);
      }
    }
  });
}

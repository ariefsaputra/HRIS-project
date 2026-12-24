import 'package:absensi/app/navigation/main_navigation_screen.dart';
import 'package:absensi/core/theme/app_theme.dart';
import 'package:absensi/features/auth/models/user_model.dart';
import 'package:absensi/features/dashboard/presentation/employee_dashboard_screen.dart';
import 'package:absensi/features/profile/presentation/account_screen.dart';
import 'package:absensi/features/tenant/models/tenant_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  const user = UserModel(name: 'Nama Karyawan', email: 'user@example.test');
  const tenant = TenantModel(
    id: 'tenant-1',
    name: 'Perusahaan Contoh',
    role: 'employee',
  );

  testWidgets(
    'employee dashboard uses account data and disables unavailable actions',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const MainNavigationScreen(user: user, tenant: tenant),
        ),
      );

      expect(find.byType(EmployeeDashboardScreen), findsOneWidget);
      expect(find.text(user.name), findsOneWidget);
      expect(find.text(tenant.name), findsOneWidget);
      expect(find.text('Status absensi belum tersedia'), findsOneWidget);
      expect(find.text('Koneksi absensi belum disiapkan.'), findsOneWidget);
      expect(find.text('Belum Absensi'), findsNothing);

      final leaveTile = find.ancestor(
        of: find.text('Pengajuan Cuti'),
        matching: find.byType(InkWell),
      );
      expect(tester.widget<InkWell>(leaveTile).onTap, isNull);

      await tester.ensureVisible(find.text('Akun Saya'));
      await tester.tap(find.text('Akun Saya'));
      await tester.pumpAndSettle();
      expect(find.byType(AccountScreen), findsOneWidget);
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        2,
      );
    },
  );

  testWidgets('dashboard fits a narrow screen with larger text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(1.5)),
          child: child!,
        ),
        home: const MainNavigationScreen(
          user: UserModel(
            name: 'Nama Karyawan Sangat Panjang untuk Simulasi Tampilan',
            email: 'user@example.test',
          ),
          tenant: tenant,
        ),
      ),
    );

    await tester.ensureVisible(find.text('Informasi belum tersedia'));
    await tester.pumpAndSettle();
    expect(find.text('Informasi belum tersedia'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('other roles do not receive the employee dashboard', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: MainNavigationScreen(
          user: user,
          tenant: TenantModel(id: 'tenant-1', name: 'Perusahaan'),
        ),
      ),
    );
    expect(find.byType(EmployeeDashboardScreen), findsNothing);
  });
}

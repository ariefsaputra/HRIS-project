import 'package:absensi/core/theme/app_theme.dart';
import 'package:absensi/features/auth/models/user_model.dart';
import 'package:absensi/features/dashboard/presentation/employee_dashboard_screen.dart';
import 'package:absensi/features/profile/presentation/account_screen.dart';
import 'package:absensi/features/tenant/models/tenant_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/test_app.dart';

void main() {
  const user = UserModel(name: 'Nama Karyawan', email: 'user@example.test');
  const tenant = TenantModel(
    id: 'tenant-1',
    name: 'Perusahaan Contoh',
    role: 'employee',
  );

  testWidgets(
    'employee dashboard uses account data and reports a failed connection',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: mainNavigation(user: user, tenant: tenant),
        ),
      );

      await tester.pumpAndSettle();
      expect(find.byType(EmployeeDashboardScreen), findsOneWidget);
      expect(find.text(user.name), findsOneWidget);
      expect(find.text(tenant.name), findsOneWidget);
      expect(find.text('Coba lagi'), findsOneWidget);
      expect(find.text('Informasi tidak dapat dimuat'), findsOneWidget);
      expect(find.text('Belum Absensi'), findsNothing);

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
        home: mainNavigation(
          user: UserModel(
            name: 'Nama Karyawan Sangat Panjang untuk Simulasi Tampilan',
            email: 'user@example.test',
          ),
          tenant: tenant,
        ),
      ),
    );

    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Informasi tidak dapat dimuat'));
    await tester.pumpAndSettle();
    expect(find.text('Informasi tidak dapat dimuat'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('other roles do not receive the employee dashboard', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: mainNavigation(
          user: user,
          tenant: TenantModel(id: 'tenant-1', name: 'Perusahaan'),
        ),
      ),
    );
    expect(find.byType(EmployeeDashboardScreen), findsNothing);
    expect(
      find.textContaining('Peran akun Anda belum bisa memakai aplikasi'),
      findsOneWidget,
    );
    await tester.pumpAndSettle();
  });
}

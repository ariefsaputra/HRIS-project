import 'package:absensi/app/navigation/main_navigation_screen.dart';
import 'package:absensi/app/navigation/widgets/app_navigation_drawer.dart';
import 'package:absensi/core/theme/app_theme.dart';
import 'package:absensi/features/auth/models/user_model.dart';
import 'package:absensi/features/dashboard/presentation/admin_feature_preview_screen.dart';
import 'package:absensi/features/leave/presentation/admin_leave_screen.dart';
import 'package:absensi/features/organization/presentation/organization_screen.dart';
import 'package:absensi/features/profile/presentation/account_screen.dart';
import 'package:absensi/features/tenant/models/tenant_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  const user = UserModel(name: 'Pengguna', email: 'user@example.test');
  const tenant = TenantModel(id: '1', name: 'Perusahaan Contoh', role: 'hr');

  Future<void> openMenu(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Menu'));
    await tester.pumpAndSettle();
  }

  Future<void> selectMenu(WidgetTester tester, String label) async {
    final item = find.descendant(
      of: find.byType(AppNavigationDrawer),
      matching: find.text(label),
    );
    await tester.scrollUntilVisible(
      item,
      160,
      scrollable: find.descendant(
        of: find.byType(AppNavigationDrawer),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(item);
    await tester.pumpAndSettle();
  }

  testWidgets('drawer opens and navigates to existing tabs', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const MainNavigationScreen(user: user, tenant: tenant),
      ),
    );

    await openMenu(tester);
    expect(find.text(user.email), findsOneWidget);
    expect(find.text(tenant.name), findsWidgets);
    await selectMenu(tester, 'Karyawan');
    expect(find.text('Cari karyawan'), findsOneWidget);
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      1,
    );

    await openMenu(tester);
    await selectMenu(tester, 'Akun');
    expect(find.byType(AccountScreen), findsOneWidget);
  });

  for (final entry in {
    'Organisasi': OrganizationScreen,
    'Cuti': AdminLeaveScreen,
    'Lembur': AdminFeaturePreviewScreen,
    'Payroll': AdminFeaturePreviewScreen,
    'Pengaturan': AdminFeaturePreviewScreen,
  }.entries) {
    testWidgets('HR drawer opens ${entry.key} and can return', (tester) async {
      const headings = {
        'Organisasi': 'Struktur organisasi',
        'Cuti': 'Pengajuan cuti',
        'Lembur': 'Lembur karyawan',
        'Payroll': 'Payroll perusahaan',
        'Pengaturan': 'Pengaturan Kerja',
      };
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const MainNavigationScreen(user: user, tenant: tenant),
        ),
      );

      await openMenu(tester);
      await selectMenu(tester, entry.key);
      expect(find.byType(entry.value), findsOneWidget);
      expect(find.text(headings[entry.key]!), findsOneWidget);
      expect(find.byTooltip('Notifikasi'), findsOneWidget);
      expect(find.byType(NavigationBar), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Menu Utama'), findsOneWidget);
    });
  }

  testWidgets('drawer close button returns to the current screen', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: MainNavigationScreen(user: user, tenant: tenant),
      ),
    );

    await openMenu(tester);
    await tester.tap(find.byTooltip('Tutup menu'));
    await tester.pumpAndSettle();
    expect(find.byType(AppNavigationDrawer), findsNothing);
    expect(find.text('Menu Utama'), findsOneWidget);
  });

  testWidgets('employee drawer only offers employee navigation', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: MainNavigationScreen(
          user: user,
          tenant: TenantModel(id: '1', name: 'Perusahaan', role: 'employee'),
        ),
      ),
    );

    await openMenu(tester);
    for (final label in [
      'Karyawan',
      'Organisasi',
      'Cuti',
      'Lembur',
      'Payroll',
      'Laporan',
      'Pengaturan',
    ]) {
      expect(
        find.descendant(
          of: find.byType(AppNavigationDrawer),
          matching: find.text(label),
        ),
        findsNothing,
      );
    }
    await selectMenu(tester, 'Akun');
    expect(find.byType(AccountScreen), findsOneWidget);
  });

  testWidgets('drawer fits small screens with enlarged text', (tester) async {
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
            name: 'Nama Pengguna yang Cukup Panjang',
            email: 'pengguna.yang.panjang@example.test',
          ),
          tenant: TenantModel(
            id: '1',
            name: 'Perusahaan dengan Nama yang Panjang',
            role: 'hr',
          ),
        ),
      ),
    );

    await openMenu(tester);
    await tester.scrollUntilVisible(
      find.descendant(
        of: find.byType(AppNavigationDrawer),
        matching: find.text('Pengaturan'),
      ),
      160,
      scrollable: find.descendant(
        of: find.byType(AppNavigationDrawer),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}

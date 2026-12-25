import 'package:absensi/app/navigation/main_navigation_screen.dart';
import 'package:absensi/app/navigation/widgets/app_navigation_drawer.dart';
import 'package:absensi/app/navigation/widgets/global_app_bar.dart';
import 'package:absensi/core/theme/app_colors.dart';
import 'package:absensi/core/theme/app_theme.dart';
import 'package:absensi/features/auth/models/user_model.dart';
import 'package:absensi/features/profile/presentation/account_screen.dart';
import 'package:absensi/features/profile/presentation/employee_account_screen.dart';
import 'package:absensi/features/tenant/models/tenant_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:absensi/core/theme/app_icons.dart';

void main() {
  const user = UserModel(name: 'Pengguna Contoh', email: 'user@example.test');

  testWidgets('logout asks for confirmation before calling onLogout', (
    tester,
  ) async {
    var logoutCalls = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AccountScreen(
            user: user,
            tenant: const TenantModel(id: '1', name: 'PT Contoh', role: 'hr'),
            onLogout: () async => logoutCalls++,
          ),
        ),
      ),
    );

    await tester.ensureVisible(find.text('Keluar'));
    await tester.tap(find.text('Keluar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();
    expect(logoutCalls, 0);

    await tester.tap(find.text('Keluar'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Keluar'));
    await tester.pumpAndSettle();
    expect(logoutCalls, 1);
  });

  testWidgets('employee account shows real details and unavailable menus', (
    tester,
  ) async {
    var logoutCalls = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: AccountScreen(
            user: user,
            tenant: const TenantModel(
              id: '1',
              name: 'Perusahaan Contoh',
              role: 'employee',
            ),
            onLogout: () async => logoutCalls++,
          ),
        ),
      ),
    );
    expect(find.byType(EmployeeAccountScreen), findsOneWidget);
    expect(find.text(user.name), findsOneWidget);
    expect(find.text(user.email), findsOneWidget);
    expect(find.text('Perusahaan Contoh'), findsOneWidget);
    expect(find.textContaining('NIK:'), findsNothing);
    for (final title in [
      'Profil Saya',
      'Ubah Kata Sandi',
      'Notifikasi',
      'Pengaturan',
      'Tentang Aplikasi',
    ]) {
      final menu = tester.widget<ListTile>(
        find.widgetWithText(ListTile, title),
      );
      final available = title == 'Ubah Kata Sandi';
      expect(menu.enabled, available);
      expect(menu.onTap, available ? isNotNull : isNull);
    }
    expect(find.text('Menu yang redup belum tersedia.'), findsOneWidget);

    await tester.ensureVisible(find.text('Keluar'));
    await tester.tap(find.text('Keluar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();
    expect(logoutCalls, 0);

    await tester.tap(find.text('Keluar'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(FilledButton, 'Keluar'),
      ),
    );
    await tester.pumpAndSettle();
    expect(logoutCalls, 1);
  });

  testWidgets('employee account fits small screens with enlarged text', (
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
          child: Scaffold(
            body: AccountScreen(
              user: UserModel(
                name: 'Nama Karyawan Sangat Panjang untuk Simulasi Tampilan',
                email: 'pengguna.yang.panjang@example.test',
              ),
              tenant: TenantModel(
                id: '1',
                name: 'Perusahaan dengan Nama yang Panjang',
                role: 'employee',
              ),
            ),
          ),
        ),
      ),
    );
    await tester.ensureVisible(find.text('Tentang Aplikasi'));
    await tester.pumpAndSettle();
    expect(find.text('Keluar'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  for (final role in ['hr', 'employee']) {
    testWidgets('$role can open account from bottom navigation and menu', (
      tester,
    ) async {
      final tenant = TenantModel(
        id: '1',
        name: 'Perusahaan Contoh',
        role: role,
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: MainNavigationScreen(user: user, tenant: tenant),
        ),
      );

      await tester.tap(
        find.byType(NavigationDestination).at(role == 'hr' ? 4 : 2),
      );
      await tester.pumpAndSettle();
      expect(find.byType(AccountScreen), findsOneWidget);
      expect(find.text(user.name), findsOneWidget);
      expect(find.text(user.email), findsOneWidget);
      expect(find.text(tenant.name), findsNWidgets(role == 'hr' ? 2 : 1));
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        role == 'hr' ? 4 : 2,
      );

      await tester.tap(find.byIcon(AppIcons.homeOutlined));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Menu'));
      await tester.pumpAndSettle();
      final accountItem = find.descendant(
        of: find.byType(AppNavigationDrawer),
        matching: find.text('Akun'),
      );
      await tester.scrollUntilVisible(
        accountItem,
        160,
        scrollable: find.descendant(
          of: find.byType(AppNavigationDrawer),
          matching: find.byType(Scrollable),
        ),
      );
      await tester.tap(accountItem);
      await tester.pumpAndSettle();
      expect(find.byType(AccountScreen), findsOneWidget);
    });
  }

  testWidgets('employee account header returns to the dashboard', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const MainNavigationScreen(
          user: user,
          tenant: TenantModel(id: '1', name: 'Perusahaan', role: 'employee'),
        ),
      ),
    );
    await tester.tap(find.byType(NavigationDestination).at(2));
    await tester.pumpAndSettle();
    final appBar = find.descendant(
      of: find.byType(GlobalAppBar),
      matching: find.byType(AppBar),
    );
    expect(tester.widget<AppBar>(appBar).backgroundColor, AppColors.primary);
    expect(tester.widget<AppBar>(appBar).centerTitle, isTrue);
    expect(
      find.descendant(of: appBar, matching: find.text('Akun')),
      findsOneWidget,
    );
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      0,
    );
  });

  testWidgets(
    'account fits a small screen with enlarged text and long values',
    (tester) async {
      tester.view.physicalSize = const Size(320, 480);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(1.5)),
            child: Scaffold(
              body: AccountScreen(
                user: UserModel(
                  name: 'Nama Pengguna yang Cukup Panjang',
                  email: 'pengguna.yang.panjang@example.test',
                ),
                tenant: TenantModel(
                  id: '1',
                  name: 'Perusahaan dengan Nama yang Panjang',
                ),
              ),
            ),
          ),
        ),
      );

      await tester.ensureVisible(
        find.text('Perusahaan dengan Nama yang Panjang'),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
    },
  );
}

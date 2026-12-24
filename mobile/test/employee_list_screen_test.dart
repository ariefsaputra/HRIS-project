import 'package:absensi/app/navigation/main_navigation_screen.dart';
import 'package:absensi/core/theme/app_theme.dart';
import 'package:absensi/features/auth/models/user_model.dart';
import 'package:absensi/features/dashboard/presentation/admin_dashboard_screen.dart';
import 'package:absensi/features/employee/presentation/employee_add_screen.dart';
import 'package:absensi/features/employee/presentation/employee_list_screen.dart';
import 'package:absensi/features/profile/presentation/account_screen.dart';
import 'package:absensi/features/tenant/models/tenant_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:absensi/core/theme/app_icons.dart';

Future<void> openAddMethod(
  WidgetTester tester,
  EmployeeAddMethod method,
) async {
  await tester.ensureVisible(find.byTooltip('Tambah karyawan'));
  await tester.tap(find.byTooltip('Tambah karyawan'));
  await tester.pumpAndSettle();
  expect(find.text('Tambah satu'), findsOneWidget);
  expect(find.text('Upload batch'), findsOneWidget);
  await tester.ensureVisible(find.text(method.title));
  await tester.tap(find.text(method.title));
  await tester.pumpAndSettle();
}

void main() {
  const tenant = TenantModel(id: '1', name: 'Perusahaan Contoh', role: 'hr');
  const user = UserModel(name: 'Admin', email: 'admin@example.test');

  testWidgets('HR can open the employee screen from tab and dashboard', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const MainNavigationScreen(user: user, tenant: tenant),
      ),
    );

    await tester.tap(find.byType(NavigationDestination).at(1));
    await tester.pumpAndSettle();
    expect(find.byType(EmployeeListScreen), findsOneWidget);
    expect(find.text('Data karyawan belum terhubung'), findsOneWidget);
    expect(tester.widget<TextField>(find.byType(TextField)).enabled, isFalse);
    expect(find.text('Tambah satu'), findsNothing);
    expect(find.text('Upload batch'), findsNothing);

    await tester.tap(find.byTooltip('Tambah karyawan'));
    await tester.pumpAndSettle();
    expect(find.text('Tambah satu'), findsOneWidget);
    expect(find.text('Upload batch'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(EmployeeAddScreen), findsNothing);
    expect(find.text('Tambah satu'), findsNothing);

    await tester.tap(find.byIcon(AppIcons.homeOutlined));
    await tester.pumpAndSettle();
    final employeeShortcut = find.descendant(
      of: find.byType(AdminDashboardScreen),
      matching: find.text('Karyawan'),
    );
    await tester.ensureVisible(employeeShortcut);
    await tester.tap(employeeShortcut);
    await tester.pumpAndSettle();
    expect(find.byType(EmployeeListScreen), findsOneWidget);
  });

  testWidgets('employee role does not see HR employee navigation', (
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

    expect(find.byType(EmployeeListScreen), findsNothing);
    expect(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Karyawan'),
      ),
      findsNothing,
    );
    expect(find.text('Tambah satu'), findsNothing);
    expect(find.text('Upload batch'), findsNothing);
  });

  for (final method in EmployeeAddMethod.values) {
    testWidgets(
      '${method.title} preview is available without submitting data',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: const MainNavigationScreen(user: user, tenant: tenant),
          ),
        );
        await tester.tap(find.byType(NavigationDestination).at(1));
        await tester.pumpAndSettle();
        await openAddMethod(tester, method);

        expect(find.byType(EmployeeAddScreen), findsOneWidget);
        expect(find.textContaining('Pratinjau saja.'), findsOneWidget);
        expect(find.textContaining(tenant.name), findsOneWidget);
        expect(find.byTooltip('Notifikasi'), findsOneWidget);
        expect(find.byType(NavigationBar), findsOneWidget);
        expect(
          tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
          isNull,
        );
        if (method == EmployeeAddMethod.single) {
          expect(find.byType(TextField), findsNWidgets(2));
          for (final field in tester.widgetList<TextField>(
            find.byType(TextField),
          )) {
            expect(field.enabled, isFalse);
          }
        } else {
          expect(find.text('Belum ada berkas dipilih'), findsOneWidget);
          for (final button in tester.widgetList<OutlinedButton>(
            find.byType(OutlinedButton),
          )) {
            expect(button.onPressed, isNull);
          }
          expect(find.byType(OutlinedButton), findsNWidgets(2));
        }

        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(find.byType(EmployeeAddScreen), findsNothing);
        expect(find.byType(EmployeeListScreen), findsOneWidget);

        await openAddMethod(tester, method);
        await tester.tap(find.byIcon(AppIcons.personOutlineRounded));
        await tester.pumpAndSettle();
        expect(find.byType(EmployeeAddScreen), findsNothing);
        expect(find.byType(AccountScreen), findsOneWidget);
      },
    );

    testWidgets('${method.title} retains bottom navigation on small screens', (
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
            child: MainNavigationScreen(user: user, tenant: tenant),
          ),
        ),
      );
      await tester.tap(find.byType(NavigationDestination).at(1));
      await tester.pumpAndSettle();
      await openAddMethod(tester, method);
      await tester.ensureVisible(
        find
            .text(
              method == EmployeeAddMethod.single
                  ? 'Simpan karyawan'
                  : 'Upload karyawan',
            )
            .last,
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.tap(find.byIcon(AppIcons.homeOutlined));
      await tester.pumpAndSettle();
      expect(find.byType(EmployeeAddScreen), findsNothing);
      expect(find.byType(AdminDashboardScreen), findsOneWidget);
    });
  }

  testWidgets('employee screen fits a small screen with enlarged text', (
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
          child: Scaffold(body: EmployeeListScreen(tenant: tenant)),
        ),
      ),
    );

    await tester.ensureVisible(find.text('Data karyawan belum terhubung'));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}

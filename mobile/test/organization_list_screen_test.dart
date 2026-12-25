import 'package:absensi/core/theme/app_theme.dart';
import 'package:absensi/features/auth/models/user_model.dart';
import 'package:absensi/features/organization/data/organization_repository.dart';
import 'package:absensi/features/organization/presentation/organization_list_screen.dart';
import 'package:absensi/features/organization/presentation/organization_screen.dart';
import 'package:absensi/features/profile/presentation/account_screen.dart';
import 'package:absensi/features/tenant/models/tenant_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:absensi/core/theme/app_icons.dart';

import 'support/test_app.dart';

void main() {
  const tenant = TenantModel(id: '1', name: 'Perusahaan Contoh', role: 'hr');
  const user = UserModel(name: 'Admin', email: 'admin@example.test');

  for (final category in OrganizationCategory.values) {
    testWidgets('${category.title} opens from organization and returns', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: mainNavigation(user: user, tenant: tenant),
        ),
      );

      await tester.ensureVisible(find.text('Organisasi'));
      await tester.tap(find.text('Organisasi'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text(category.title));
      await tester.tap(find.text(category.title));
      await tester.pumpAndSettle();

      expect(find.byType(OrganizationListScreen), findsOneWidget);
      expect(find.text(category.listTitle), findsOneWidget);
      expect(find.text('Coba lagi'), findsOneWidget);
      expect(find.text(tenant.name), findsOneWidget);
      expect(find.byTooltip('Notifikasi'), findsOneWidget);
      expect(find.byType(NavigationBar), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byType(OrganizationListScreen), findsNothing);
      expect(find.byType(OrganizationScreen), findsOneWidget);
    });

    testWidgets('${category.title} navigation returns to the selected tab', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: mainNavigation(user: user, tenant: tenant),
        ),
      );

      Future<void> openList() async {
        await tester.ensureVisible(find.text('Organisasi'));
        await tester.tap(find.text('Organisasi'));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text(category.title));
        await tester.tap(find.text(category.title));
        await tester.pumpAndSettle();
      }

      await openList();
      await tester.tap(find.byType(NavigationDestination).at(1));
      await tester.pumpAndSettle();
      expect(find.byType(OrganizationScreen), findsNothing);
      expect(find.byType(OrganizationListScreen), findsNothing);
      expect(find.text('Cari karyawan'), findsOneWidget);
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        1,
      );

      await tester.tap(find.byIcon(AppIcons.homeOutlined));
      await tester.pumpAndSettle();
      await openList();
      await tester.tap(find.byIcon(AppIcons.personOutlineRounded));
      await tester.pumpAndSettle();
      expect(find.byType(OrganizationScreen), findsNothing);
      expect(find.byType(AccountScreen), findsOneWidget);
    });

    testWidgets('${category.title} fits small screens with enlarged text', (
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
            child: OrganizationListScreen(
              repository: OrganizationRepository(FakeApi().dio()),
              category: category,
              tenant: tenant,
              appBar: AppBar(title: Text(category.title)),
              bottomNavigationBar: const SizedBox.shrink(),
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
}

import 'dart:async';
import 'dart:convert';

import 'package:absensi/app/navigation/main_navigation_screen.dart';
import 'package:absensi/core/theme/app_theme.dart';
import 'package:absensi/features/auth/models/user_model.dart';
import 'package:absensi/features/organization/presentation/organization_screen.dart';
import 'package:absensi/features/organization/presentation/organization_list_screen.dart';
import 'package:absensi/features/organization/data/organization_repository.dart';
import 'package:absensi/features/profile/presentation/account_screen.dart';
import 'package:absensi/features/tenant/models/tenant_model.dart';
import 'package:absensi/app/navigation/widgets/global_bottom_navigation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:absensi/core/theme/app_icons.dart';

void main() {
  const tenant = TenantModel(id: '1', name: 'Perusahaan Contoh', role: 'hr');
  const user = UserModel(name: 'Admin', email: 'admin@example.test');

  for (final (label, path) in [
    ('Departemen', '/departments'),
    ('Jabatan', '/positions'),
  ]) {
    testWidgets('$label loads selected tenant, searches and paginates', (
      tester,
    ) async {
      final adapter = _OrganizationAdapter();
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: MainNavigationScreen(
            user: user,
            tenant: tenant,
            organizationRepository: OrganizationRepository(
              Dio()..httpClientAdapter = adapter,
            ),
          ),
        ),
      );
      await tester.ensureVisible(find.text('Organisasi'));
      await tester.tap(find.text('Organisasi'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text(label));
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      expect(adapter.requests.last.path, path);
      expect(adapter.requests.last.headers['X-Tenant-ID'], tenant.id);
      expect(find.text('1 $path page 1'), findsOneWidget);
      await tester.ensureVisible(find.text('Berikutnya'));
      await tester.tap(find.text('Berikutnya'));
      await tester.pumpAndSettle();
      expect(find.text('1 $path page 2'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'missing');
      await tester.tap(find.byTooltip('Cari'));
      await tester.pumpAndSettle();
      expect(adapter.requests.last.queryParameters['search'], 'missing');
      expect(adapter.requests.last.queryParameters['page'], 1);
      expect(
        find.text('Tidak ada data organisasi yang ditemukan.'),
        findsOneWidget,
      );
    });
  }

  testWidgets(
    'organization handles forbidden and invalid responses and retry',
    (tester) async {
      final adapter = _OrganizationAdapter()..status = 403;
      await tester.pumpWidget(
        MaterialApp(
          home: OrganizationListScreen(
            tenant: tenant,
            category: OrganizationCategory.department,
            appBar: AppBar(),
            bottomNavigationBar: const SizedBox.shrink(),
            repository: OrganizationRepository(
              Dio()..httpClientAdapter = adapter,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Anda tidak memiliki izin melihat data organisasi.'),
        findsOneWidget,
      );
      adapter.status = 200;
      adapter.malformed = true;
      await tester.tap(find.text('Coba lagi'));
      await tester.pumpAndSettle();
      expect(find.text('Respons data organisasi tidak valid.'), findsOneWidget);
      adapter.malformed = false;
      await tester.tap(find.text('Coba lagi'));
      await tester.pumpAndSettle();
      expect(find.text('1 /departments page 1'), findsOneWidget);
    },
  );

  testWidgets('organization ignores old tenant response', (tester) async {
    final adapter = _OrganizationAdapter()..waits['a'] = Completer<void>();
    final repository = OrganizationRepository(
      Dio()..httpClientAdapter = adapter,
    );
    Widget screen(String id) => MaterialApp(
      home: OrganizationListScreen(
        tenant: TenantModel(id: id, name: id, role: 'hr'),
        category: OrganizationCategory.department,
        appBar: AppBar(),
        bottomNavigationBar: const SizedBox.shrink(),
        repository: repository,
      ),
    );
    await tester.pumpWidget(screen('a'));
    await tester.pump();
    await tester.pumpWidget(screen('b'));
    await tester.pumpAndSettle();
    expect(find.text('b /departments page 1'), findsOneWidget);
    adapter.waits['a']!.complete();
    await tester.pumpAndSettle();
    expect(find.text('a /departments page 1'), findsNothing);
    expect(find.text('b /departments page 1'), findsOneWidget);
  });

  testWidgets('HR can open organization and return to dashboard', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const MainNavigationScreen(user: user, tenant: tenant),
      ),
    );

    await tester.ensureVisible(find.text('Organisasi'));
    await tester.tap(find.text('Organisasi'));
    await tester.pumpAndSettle();

    expect(find.byType(OrganizationScreen), findsOneWidget);
    expect(find.text(tenant.name), findsOneWidget);
    expect(find.text('Daftar departemen belum terhubung.'), findsOneWidget);
    expect(find.text('Daftar jabatan belum terhubung.'), findsOneWidget);
    expect(find.byType(GlobalBottomNavigation), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(OrganizationScreen), findsNothing);
    expect(find.text('Menu Utama'), findsOneWidget);
  });

  testWidgets('bottom navigation opens the selected tab from organization', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const MainNavigationScreen(user: user, tenant: tenant),
      ),
    );

    await tester.ensureVisible(find.text('Organisasi'));
    await tester.tap(find.text('Organisasi'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(NavigationDestination).at(1));
    await tester.pumpAndSettle();

    expect(find.byType(OrganizationScreen), findsNothing);
    expect(find.text('Cari karyawan'), findsOneWidget);
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      1,
    );
  });

  testWidgets('organization opens notifications and account from navigation', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const MainNavigationScreen(user: user, tenant: tenant),
      ),
    );

    await tester.ensureVisible(find.text('Organisasi'));
    await tester.tap(find.text('Organisasi'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Notifikasi'));
    await tester.pumpAndSettle();
    expect(find.text('Notifikasi belum terhubung'), findsOneWidget);

    await tester.tap(find.byTooltip('Notifikasi'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(AppIcons.personOutlineRounded));
    await tester.pumpAndSettle();
    expect(find.byType(OrganizationScreen), findsNothing);
    expect(find.byType(AccountScreen), findsOneWidget);
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      4,
    );
  });

  testWidgets('organization screen fits small screens with enlarged text', (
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
          child: OrganizationScreen(tenant: tenant),
        ),
      ),
    );

    await tester.ensureVisible(find.text('Daftar jabatan belum terhubung.'));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}

class _OrganizationAdapter implements HttpClientAdapter {
  final requests = <RequestOptions>[];
  final waits = <String, Completer<void>>{};
  int status = 200;
  bool malformed = false;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final tenant = options.headers['X-Tenant-ID'] as String;
    if (waits[tenant] case final wait?) await wait.future;
    final page = options.queryParameters['page'] as int;
    final search = options.queryParameters['search'];
    final body = status != 200
        ? {'message': 'denied'}
        : malformed
        ? {'data': []}
        : {
            'data': search == 'missing'
                ? []
                : [
                    {
                      'id': '$tenant-$page',
                      'code': 'ORG-$page',
                      'name': '$tenant ${options.path} page $page',
                      'is_active': true,
                    },
                  ],
            'meta': {
              'current_page': page,
              'last_page': search == 'missing' ? 1 : 2,
              'total': search == 'missing' ? 0 : 2,
            },
          };
    return ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

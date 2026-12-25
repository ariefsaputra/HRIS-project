import 'dart:async';
import 'dart:convert';

import 'package:absensi/app/navigation/main_navigation_screen.dart';
import 'package:absensi/app/navigation/widgets/global_bottom_navigation.dart';
import 'package:absensi/core/theme/app_theme.dart';
import 'package:absensi/features/auth/models/user_model.dart';
import 'package:absensi/features/attendance_admin/presentation/admin_attendance_configuration_screen.dart';
import 'package:absensi/features/attendance_admin/data/admin_attendance_configuration_repository.dart';
import 'package:absensi/features/dashboard/presentation/admin_feature_preview_screen.dart';
import 'package:absensi/features/dashboard/data/admin_overtime_repository.dart';
import 'package:absensi/features/dashboard/data/admin_settings_repository.dart';
import 'package:absensi/features/dashboard/data/admin_payroll_repository.dart';
import 'package:absensi/features/profile/presentation/account_screen.dart';
import 'package:absensi/features/tenant/models/tenant_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:absensi/core/theme/app_icons.dart';

void main() {
  const tenant = TenantModel(id: '1', name: 'Perusahaan Contoh', role: 'hr');
  const user = UserModel(name: 'Admin', email: 'admin@example.test');

  testWidgets('HR reads paginated payslips from selected tenant', (
    tester,
  ) async {
    final adapter = _PayrollAdapter();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: MainNavigationScreen(
          user: user,
          tenant: tenant,
          adminPayrollRepository: AdminPayrollRepository(
            Dio()..httpClientAdapter = adapter,
          ),
        ),
      ),
    );
    await tester.ensureVisible(find.text('Payroll'));
    await tester.tap(find.text('Payroll'));
    await tester.pumpAndSettle();
    expect(adapter.requests.single.path, '/payroll/payslips');
    expect(adapter.requests.single.headers['X-Tenant-ID'], tenant.id);
    expect(find.text('1 employee 1'), findsOneWidget);
    expect(find.textContaining('Bersih: IDR 1350.00'), findsOneWidget);
    await tester.ensureVisible(find.text('Berikutnya'));
    await tester.tap(find.text('Berikutnya'));
    await tester.pumpAndSettle();
    expect(adapter.requests.last.queryParameters['page'], 2);
    expect(find.text('1 employee 2'), findsOneWidget);
  });

  testWidgets('payroll handles access errors and malformed data', (
    tester,
  ) async {
    final adapter = _PayrollAdapter()..status = 403;
    await tester.pumpWidget(
      MaterialApp(
        home: AdminFeaturePreviewScreen(
          page: AdminPreviewPage.payroll,
          tenant: tenant,
          appBar: AppBar(),
          bottomNavigationBar: const SizedBox.shrink(),
          payrollRepository: AdminPayrollRepository(
            Dio()..httpClientAdapter = adapter,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('Anda tidak memiliki izin melihat payroll.'),
      findsOneWidget,
    );
    adapter.status = 200;
    adapter.malformed = true;
    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();
    expect(find.text('Respons payroll tidak valid.'), findsOneWidget);
    adapter.malformed = false;
    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();
    expect(find.text('1 employee 1'), findsOneWidget);
  });

  testWidgets('payroll ignores a stale tenant response', (tester) async {
    final adapter = _PayrollAdapter()..waits['a'] = Completer<void>();
    final repository = AdminPayrollRepository(
      Dio()..httpClientAdapter = adapter,
    );
    Widget screen(String id) => MaterialApp(
      home: AdminFeaturePreviewScreen(
        page: AdminPreviewPage.payroll,
        tenant: TenantModel(id: id, name: id, role: 'hr'),
        appBar: AppBar(),
        bottomNavigationBar: const SizedBox.shrink(),
        payrollRepository: repository,
      ),
    );
    await tester.pumpWidget(screen('a'));
    await tester.pump();
    await tester.pumpWidget(screen('b'));
    await tester.pumpAndSettle();
    expect(find.text('b employee 1'), findsOneWidget);
    adapter.waits['a']!.complete();
    await tester.pumpAndSettle();
    expect(find.text('a employee 1'), findsNothing);
    expect(find.text('b employee 1'), findsOneWidget);
  });

  testWidgets('HR reads company and attendance settings without edit actions', (
    tester,
  ) async {
    final adapter = _SettingsAdapter();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: MainNavigationScreen(
          user: user,
          tenant: tenant,
          adminSettingsRepository: AdminSettingsRepository(
            Dio()..httpClientAdapter = adapter,
          ),
        ),
      ),
    );
    await tester.ensureVisible(find.text('Pengaturan'));
    await tester.tap(find.text('Pengaturan'));
    await tester.pumpAndSettle();
    expect(adapter.requests, isEmpty);
    await tester.tap(find.text('Profil Perusahaan'));
    await tester.pumpAndSettle();
    expect(adapter.requests.map((r) => r.path), [
      '/company-profile',
      '/attendance/settings',
    ]);
    expect(
      adapter.requests.every((r) => r.headers['X-Tenant-ID'] == tenant.id),
      isTrue,
    );
    expect(find.text('PT Example'), findsOneWidget);
    expect(find.text('Asia/Jakarta'), findsOneWidget);
    expect(find.text('50 meter'), findsOneWidget);
    expect(
      find.text('Pengaturan hanya dapat dilihat di layar ini.'),
      findsOneWidget,
    );
  });

  testWidgets('settings errors are visible and retryable', (tester) async {
    final adapter = _SettingsAdapter()..status = 403;
    await tester.pumpWidget(
      MaterialApp(
        home: AdminFeaturePreviewScreen(
          page: AdminPreviewPage.settings,
          tenant: tenant,
          appBar: AppBar(),
          bottomNavigationBar: const SizedBox.shrink(),
          settingsRepository: AdminSettingsRepository(
            Dio()..httpClientAdapter = adapter,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Profil Perusahaan'));
    await tester.pumpAndSettle();
    expect(
      find.text('Anda tidak memiliki izin melihat pengaturan.'),
      findsOneWidget,
    );
    adapter.status = 200;
    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();
    expect(find.text('PT Example'), findsOneWidget);
  });

  testWidgets(
    'HR loads and saves default attendance configuration from the API',
    (tester) async {
      final adapter = _AttendanceConfigurationAdapter();
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: MainNavigationScreen(
            user: user,
            tenant: tenant,
            adminAttendanceConfigurationRepository:
                AdminAttendanceConfigurationRepository(
                  Dio()..httpClientAdapter = adapter,
                ),
          ),
        ),
      );
      await tester.ensureVisible(find.text('Pengaturan'));
      await tester.tap(find.text('Pengaturan'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pengaturan Kerja'));
      await tester.pumpAndSettle();

      expect(find.byType(AdminAttendanceConfigurationScreen), findsOneWidget);
      expect(find.text('Lokasi Kerja Utama'), findsOneWidget);
      expect(find.text('Jam Kerja Default'), findsOneWidget);
      expect(
        find.text('Default lokasi absensi belum ditetapkan.'),
        findsOneWidget,
      );
      expect(
        adapter.requests.every(
          (request) => request.headers['X-Tenant-ID'] == tenant.id,
        ),
        isTrue,
      );
      final listRequests = adapter.requests.where(
        (request) => {
          '/work-locations',
          '/attendance/schedules',
          '/attendance/shifts',
        }.contains(request.path),
      );
      expect(listRequests.length, 3);
      expect(
        listRequests.every(
          (request) => request.uri.queryParameters['is_active'] == '1',
        ),
        isTrue,
      );
      await tester.tap(find.text('Atur pengaturan'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(DropdownButtonFormField<String>).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kantor Jakarta (JKT-01)'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(DropdownButtonFormField<String>).last);
      await tester.pumpAndSettle();
      expect(find.text('Jadwal Shift Nonaktif (SHIFT-02)'), findsNothing);
      await tester.tap(find.text('Jadwal Shift (SHIFT-01)'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Tetapkan pengaturan'));
      await tester.tap(find.text('Tetapkan pengaturan'));
      await tester.pumpAndSettle();
      final createRequest = adapter.requests.singleWhere(
        (request) =>
            request.path == '/attendance/default-configurations' &&
            request.method == 'POST',
      );
      expect(createRequest.data, {
        'work_location_id': _AttendanceConfigurationAdapter.secondLocationId,
        'work_schedule_id': _AttendanceConfigurationAdapter.secondScheduleId,
      });
      expect(find.text('Kantor Jakarta (JKT-01)'), findsOneWidget);
      expect(find.textContaining('Zona waktu: Asia/Jakarta'), findsOneWidget);
      expect(find.text('Jadwal Shift'), findsOneWidget);
      expect(
        find.textContaining('Pengaturan kerja berhasil disimpan'),
        findsOneWidget,
      );
      expect(find.text('Khusus karyawan'), findsNothing);
      expect(find.text('Simpan penugasan'), findsNothing);

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byType(AdminFeaturePreviewScreen), findsOneWidget);

      await tester.tap(find.text('Pengaturan Kerja'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(NavigationDestination).at(1));
      await tester.pumpAndSettle();
      expect(find.byType(AdminAttendanceConfigurationScreen), findsNothing);
      expect(find.text('Cari karyawan'), findsOneWidget);
    },
  );

  testWidgets('configuration shows the server reason for a rejected schedule', (
    tester,
  ) async {
    final adapter = _AttendanceConfigurationAdapter()..rejectPost = true;
    await tester.pumpWidget(
      MaterialApp(
        home: AdminAttendanceConfigurationScreen(
          tenant: tenant,
          appBar: AppBar(),
          bottomNavigationBar: const SizedBox.shrink(),
          repository: AdminAttendanceConfigurationRepository(
            Dio()..httpClientAdapter = adapter,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Atur pengaturan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tetapkan pengaturan'));
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Jadwal kerja: setiap hari kerja harus menggunakan shift yang aktif.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('settings menu shows reference sections and unavailable state', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const MainNavigationScreen(user: user, tenant: tenant),
      ),
    );
    await tester.ensureVisible(find.text('Pengaturan'));
    await tester.tap(find.text('Pengaturan'));
    await tester.pumpAndSettle();
    final settingsScroll = find.descendant(
      of: find.byType(AdminFeaturePreviewScreen),
      matching: find.byType(Scrollable),
    );
    for (final title in [
      'Pengaturan Kerja',
      'Profil Perusahaan',
      'Manajemen Karyawan',
      'Hari Libur & Cuti',
      'Peran & Akses',
      'Notifikasi',
      'Pengaturan Aplikasi',
    ]) {
      await tester.scrollUntilVisible(
        find.text(title),
        150,
        scrollable: settingsScroll,
      );
      expect(find.text(title), findsOneWidget);
    }
    await tester.scrollUntilVisible(
      find.text('Peran & Akses'),
      -150,
      scrollable: settingsScroll,
    );
    await tester.tap(find.text('Peran & Akses'));
    await tester.pump();
    expect(find.text('Pengaturan ini belum tersedia.'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Manajemen Karyawan'),
      -150,
      scrollable: settingsScroll,
    );
    await tester.tap(find.text('Manajemen Karyawan'));
    await tester.pumpAndSettle();
    expect(find.text('Cari karyawan'), findsOneWidget);
  });

  testWidgets('settings menu fits a small screen with enlarged text', (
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
          child: AdminFeaturePreviewScreen(
            page: AdminPreviewPage.settings,
            tenant: tenant,
            appBar: AppBar(),
            bottomNavigationBar: const SizedBox.shrink(),
          ),
        ),
      ),
    );
    await tester.scrollUntilVisible(
      find.text('Pengaturan Aplikasi'),
      150,
      scrollable: find.byType(Scrollable),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('employee cannot access admin settings directly', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: AdminFeaturePreviewScreen(
          page: AdminPreviewPage.settings,
          tenant: const TenantModel(
            id: '1',
            name: 'Perusahaan',
            role: 'employee',
          ),
          appBar: AppBar(),
          bottomNavigationBar: const SizedBox.shrink(),
        ),
      ),
    );
    expect(
      find.text('Anda tidak memiliki izin melihat pengaturan.'),
      findsOneWidget,
    );
    expect(find.text('Profil Perusahaan'), findsNothing);
  });

  testWidgets('attendance configuration fits enlarged text on a small screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final adapter = _AttendanceConfigurationAdapter();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.5)),
          child: AdminAttendanceConfigurationScreen(
            tenant: tenant,
            appBar: AppBar(),
            bottomNavigationBar: const SizedBox.shrink(),
            repository: AdminAttendanceConfigurationRepository(
              Dio()..httpClientAdapter = adapter,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Jam Kerja Default'));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('employee cannot view attendance configuration preview', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: AdminAttendanceConfigurationScreen(
          tenant: const TenantModel(
            id: '1',
            name: 'Perusahaan',
            role: 'employee',
          ),
          appBar: AppBar(),
          bottomNavigationBar: const SizedBox.shrink(),
        ),
      ),
    );
    expect(
      find.text('Anda tidak memiliki izin melihat pengaturan ini.'),
      findsOneWidget,
    );
    expect(find.text('Default perusahaan'), findsNothing);
  });

  testWidgets('HR reads paginated overtime with tenant context', (
    tester,
  ) async {
    final adapter = _OvertimeAdapter();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: MainNavigationScreen(
          user: user,
          tenant: tenant,
          adminOvertimeRepository: AdminOvertimeRepository(
            Dio()..httpClientAdapter = adapter,
          ),
        ),
      ),
    );
    await tester.ensureVisible(find.text('Lembur'));
    await tester.tap(find.text('Lembur'));
    await tester.pumpAndSettle();
    expect(adapter.requests.single.path, '/overtime/requests');
    expect(adapter.requests.single.headers['X-Tenant-ID'], tenant.id);
    expect(find.text('1 employee 1'), findsOneWidget);
    expect(find.textContaining('Keputusan hanya untuk owner'), findsOneWidget);
    await tester.ensureVisible(find.text('Berikutnya'));
    await tester.tap(find.text('Berikutnya'));
    await tester.pumpAndSettle();
    expect(adapter.requests.last.queryParameters['page'], 2);
    expect(find.text('1 employee 2'), findsOneWidget);
  });

  testWidgets('overtime handles errors and retry', (tester) async {
    final adapter = _OvertimeAdapter()..status = 403;
    await tester.pumpWidget(
      MaterialApp(
        home: AdminFeaturePreviewScreen(
          page: AdminPreviewPage.overtime,
          tenant: tenant,
          appBar: AppBar(),
          bottomNavigationBar: const SizedBox.shrink(),
          overtimeRepository: AdminOvertimeRepository(
            Dio()..httpClientAdapter = adapter,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('Anda tidak memiliki izin melihat lembur.'),
      findsOneWidget,
    );
    adapter.status = 200;
    adapter.malformed = true;
    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();
    expect(find.text('Respons lembur tidak valid.'), findsOneWidget);
    adapter.malformed = false;
    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();
    expect(find.text('1 employee 1'), findsOneWidget);
  });

  testWidgets('overtime ignores old tenant response', (tester) async {
    final adapter = _OvertimeAdapter()..waits['a'] = Completer<void>();
    final repository = AdminOvertimeRepository(
      Dio()..httpClientAdapter = adapter,
    );
    Widget screen(String id) => MaterialApp(
      home: AdminFeaturePreviewScreen(
        page: AdminPreviewPage.overtime,
        tenant: TenantModel(id: id, name: id, role: 'hr'),
        appBar: AppBar(),
        bottomNavigationBar: const SizedBox.shrink(),
        overtimeRepository: repository,
      ),
    );
    await tester.pumpWidget(screen('a'));
    await tester.pump();
    await tester.pumpWidget(screen('b'));
    await tester.pumpAndSettle();
    expect(find.text('b employee 1'), findsOneWidget);
    adapter.waits['a']!.complete();
    await tester.pumpAndSettle();
    expect(find.text('a employee 1'), findsNothing);
    expect(find.text('b employee 1'), findsOneWidget);
  });

  for (final page in AdminPreviewPage.values) {
    testWidgets('${page.title} supports HR navigation and unavailable state', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const MainNavigationScreen(user: user, tenant: tenant),
        ),
      );

      Future<void> openPage() async {
        await tester.ensureVisible(find.text(page.title));
        await tester.tap(find.text(page.title));
        await tester.pumpAndSettle();
      }

      await openPage();
      expect(find.byType(AdminFeaturePreviewScreen), findsOneWidget);
      if (page == AdminPreviewPage.settings) {
        expect(find.text('Pengaturan Kerja'), findsOneWidget);
        expect(find.text('Profil Perusahaan'), findsOneWidget);
      } else {
        expect(find.text(page.heading), findsOneWidget);
        expect(find.text(tenant.name), findsOneWidget);
        expect(
          find.text('Tampilan ini belum terhubung ke sistem.'),
          findsOneWidget,
        );
      }
      expect(find.byType(GlobalBottomNavigation), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byType(AdminFeaturePreviewScreen), findsNothing);

      await openPage();
      await tester.tap(find.byTooltip('Notifikasi'));
      await tester.pumpAndSettle();
      expect(find.text('Notifikasi belum terhubung'), findsOneWidget);
      await tester.tap(find.byTooltip('Notifikasi'));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(AppIcons.personOutlineRounded));
      await tester.pumpAndSettle();
      expect(find.byType(AccountScreen), findsOneWidget);

      await tester.tap(find.byIcon(AppIcons.homeOutlined));
      await tester.pumpAndSettle();
      await openPage();
      await tester.tap(
        find.descendant(
          of: find.byType(GlobalBottomNavigation),
          matching: find.byType(NavigationDestination).at(1),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(AdminFeaturePreviewScreen), findsNothing);
      expect(find.text('Cari karyawan'), findsOneWidget);
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        1,
      );
    });

    testWidgets('${page.title} fits a small screen with enlarged text', (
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
            child: AdminFeaturePreviewScreen(
              page: page,
              tenant: tenant,
              appBar: AppBar(title: Text(page.title)),
              bottomNavigationBar: const SizedBox.shrink(),
            ),
          ),
        ),
      );

      if (page == AdminPreviewPage.settings) {
        await tester.scrollUntilVisible(
          find.text('Pengaturan Aplikasi'),
          150,
          scrollable: find.byType(Scrollable),
        );
      } else {
        await tester.ensureVisible(find.text('Belum terhubung').last);
      }
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('employee role does not see HR preview menus', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: MainNavigationScreen(
          user: user,
          tenant: TenantModel(id: '1', name: 'Perusahaan', role: 'employee'),
        ),
      ),
    );

    for (final page in AdminPreviewPage.values) {
      expect(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text(page.title),
        ),
        findsNothing,
      );
    }
    expect(find.byType(AdminFeaturePreviewScreen), findsNothing);
  });
}

class _OvertimeAdapter implements HttpClientAdapter {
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
    final body = status != 200
        ? {'message': 'denied'}
        : malformed
        ? {'data': []}
        : {
            'data': [
              {
                'id': 'overtime-$page',
                'reason': 'Tutup buku',
                'can_decide': false,
                'current_approval_step': 1,
                'approval_steps': [
                  {'step_order': 1, 'status': 'pending'},
                ],
                'employee': {
                  'name': '$tenant employee $page',
                  'employee_number': 'EMP-$page',
                },
                'planned_start_at': '2026-12-01T16:00:00.000000Z',
                'planned_end_at': '2026-12-01T18:00:00.000000Z',
                'status': 'pending',
              },
            ],
            'meta': {'current_page': page, 'last_page': 2, 'total': 2},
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

class _AttendanceConfigurationAdapter implements HttpClientAdapter {
  static const locationId = 'location-1';
  static const scheduleId = 'schedule-1';
  static const secondLocationId = 'location-2';
  static const secondScheduleId = 'schedule-2';
  static const invalidScheduleId = 'schedule-3';
  static const shiftId = 'shift-1';

  final requests = <RequestOptions>[];
  bool saved = false;
  bool rejectPost = false;

  Map<String, dynamic> get _schedule => {
    'id': scheduleId,
    'code': 'REG-01',
    'name': 'Jadwal Reguler',
    'is_active': true,
    'days': [
      for (var day = 1; day <= 7; day++)
        {
          'day_of_week': day,
          'is_working_day': day <= 5,
          'shift_id': day <= 5 ? shiftId : null,
        },
    ],
  };

  Map<String, dynamic> get _secondSchedule => {
    'id': secondScheduleId,
    'code': 'SHIFT-01',
    'name': 'Jadwal Shift',
    'is_active': true,
    'days': [
      for (var day = 1; day <= 7; day++)
        {
          'day_of_week': day,
          'is_working_day': day <= 5,
          'shift_id': day <= 5 ? shiftId : null,
        },
    ],
  };

  Map<String, dynamic> get _invalidSchedule => {
    'id': invalidScheduleId,
    'code': 'SHIFT-02',
    'name': 'Jadwal Shift Nonaktif',
    'is_active': true,
    'days': [
      for (var day = 1; day <= 7; day++)
        {
          'day_of_week': day,
          'is_working_day': day <= 5,
          'shift_id': day <= 5 ? 'inactive-shift' : null,
        },
    ],
  };

  Map<String, dynamic> get _location => {
    'id': locationId,
    'code': 'BDG-01',
    'name': 'Kantor Bandung',
    'address': 'Jl. Contoh No. 1',
    'latitude': -6.2,
    'longitude': 106.8,
    'geofence_radius_meters': 100,
    'is_active': true,
  };

  Map<String, dynamic> get _secondLocation => {
    'id': secondLocationId,
    'code': 'JKT-01',
    'name': 'Kantor Jakarta',
    'address': 'Jl. Jakarta No. 2',
    'latitude': -6.2,
    'longitude': 106.8,
    'geofence_radius_meters': 150,
    'is_active': true,
  };

  Map<String, dynamic> get _version => {
    'id': 'default-1',
    'effective_from': '2026-01-01',
    'company_timezone': 'Asia/Jakarta',
    'work_location': _secondLocation,
    'work_schedule': _secondSchedule,
  };

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final body = switch (options.path) {
      '/attendance/default-configurations'
          when options.method == 'POST' && rejectPost =>
        {
          'message': 'The given data was invalid.',
          'errors': {
            'work_schedule_id': [
              'The schedule must use active shifts for all working days.',
            ],
          },
        },
      '/attendance/default-configurations' when options.method == 'POST' => () {
        saved = true;
        return {'data': _version};
      }(),
      '/attendance/default-configurations' => {
        'data': {
          'active': saved ? _version : null,
          'upcoming': null,
          'next_effective_from': saved ? '2026-01-02' : null,
        },
      },
      '/work-locations' => {
        'data': [_location, _secondLocation],
        'meta': {'current_page': 1, 'last_page': 1, 'total': 2},
      },
      '/attendance/schedules' => {
        'data': [_schedule, _secondSchedule, _invalidSchedule],
        'meta': {'current_page': 1, 'last_page': 1, 'total': 3},
      },
      '/attendance/shifts' => {
        'data': [
          {
            'id': shiftId,
            'name': 'Shift Pagi',
            'kind': 'fixed',
            'start_time': '08:00',
            'end_time': '17:00',
            'late_grace_minutes': 10,
            'early_departure_grace_minutes': 10,
            'is_active': true,
          },
        ],
        'meta': {'current_page': 1, 'last_page': 1, 'total': 1},
      },
      '/attendance/locations/$locationId/settings' => {
        'data': {'work_location_id': locationId, 'timezone': 'Asia/Jakarta'},
      },
      '/attendance/locations/$secondLocationId/settings' => {
        'data': {
          'work_location_id': secondLocationId,
          'timezone': 'Asia/Jakarta',
        },
      },
      _ => {'message': 'Not found'},
    };
    return ResponseBody.fromString(
      jsonEncode(body),
      options.path == '/attendance/default-configurations' &&
              options.method == 'POST' &&
              rejectPost
          ? 422
          : 200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class _SettingsAdapter implements HttpClientAdapter {
  final requests = <RequestOptions>[];
  int status = 200;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final body = status != 200
        ? {'message': 'denied'}
        : options.path == '/company-profile'
        ? {
            'data': {
              'company_name': 'PT Example',
              'legal_name': null,
              'company_code': 'CO-1',
              'timezone': 'Asia/Jakarta',
            },
          }
        : {
            'data': {
              'max_gps_accuracy_meters': 50,
              'capture_freshness_seconds': 120,
              'early_clock_in_minutes': 60,
              'late_clock_in_cutoff_minutes': 240,
              'missing_clock_out_grace_minutes': 120,
              'selfie_max_bytes': 5242880,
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

class _PayrollAdapter implements HttpClientAdapter {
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
    final body = status != 200
        ? {'message': 'denied'}
        : malformed
        ? {'data': []}
        : {
            'data': [
              {
                'employee': {
                  'name': '$tenant employee $page',
                  'employee_number': 'EMP-$page',
                },
                'period': '2025-01',
                'status': 'draft',
                'currency': 'IDR',
                'net_amount': '1350.00',
              },
            ],
            'meta': {'current_page': page, 'last_page': 2, 'total': 2},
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

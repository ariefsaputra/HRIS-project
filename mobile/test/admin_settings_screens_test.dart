import 'package:absensi/core/theme/app_theme.dart';
import 'package:absensi/features/auth/models/user_model.dart';
import 'package:absensi/features/settings/presentation/company_holidays_screen.dart';
import 'package:absensi/features/settings/presentation/hr_users_screen.dart';
import 'package:absensi/features/tenant/models/tenant_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/test_app.dart';

const _user = UserModel(name: 'Admin', email: 'admin@example.test');

void main() {
  Future<void> openSettings(
    WidgetTester tester,
    FakeApi api, {
    String role = 'owner',
    double textScale = 1,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: mainNavigation(
          user: _user,
          tenant: TenantModel(id: 'tenant-1', name: 'Perusahaan', role: role),
          api: api,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _tap(tester, 'Pengaturan');
  }

  testWidgets('owner adds and removes a company holiday', (tester) async {
    final year = DateTime.now().year;
    final api = FakeApi({
      '/company-holidays': {
        'data': [
          {'id': 'h1', 'date': '$year-08-17', 'name': 'Hari Kemerdekaan'},
        ],
      },
    });
    await openSettings(tester, api);
    await _tap(tester, 'Hari Libur');
    expect(find.text('Hari Kemerdekaan'), findsOneWidget);
    expect(find.text('17/08/$year'), findsOneWidget);

    await _tap(tester, 'Simpan hari libur');
    expect(find.text('Pilih tanggal.'), findsOneWidget);
    expect(find.text('Isi nama hari libur.'), findsOneWidget);
    expect(api.writes, isEmpty);

    await _tap(tester, 'Tanggal');
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).last, ' Libur kantor ');
    await _tap(tester, 'Simpan hari libur');
    final sent = api.requests.lastWhere((request) => request.method == 'POST');
    expect(sent.path, '/company-holidays');
    expect(sent.headers['X-Tenant-ID'], 'tenant-1');
    expect(sent.data, {
      'holidays': [
        {
          'date': DateTime.now().toIso8601String().substring(0, 10),
          'name': 'Libur kantor',
        },
      ],
    });

    await _tap(tester, 'Hapus');
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();
    expect(api.writes, hasLength(1));
    await _tap(tester, 'Hapus');
    await tester.tap(_dialogButton('Hapus'));
    await tester.pumpAndSettle();
    expect(api.writes.last, 'DELETE /company-holidays/h1');

    await _tapTooltip(tester, 'Tahun berikutnya');
    expect(api.requests.last.queryParameters, {'year': year + 1});
  });

  testWidgets('HR reads holidays and cannot open HR users', (tester) async {
    final api = FakeApi({
      '/company-holidays': {'data': <Object>[]},
    });
    await openSettings(tester, api, role: 'hr');
    expect(find.text('Pengguna HR'), findsNothing);
    await _tap(tester, 'Hari Libur');
    expect(find.byType(CompanyHolidaysScreen), findsOneWidget);
    expect(find.text('Belum ada hari libur pada tahun ini.'), findsOneWidget);
    expect(find.text('Simpan hari libur'), findsNothing);
  });

  testWidgets('owner manages HR access', (tester) async {
    final api = _hrApi();
    await openSettings(tester, api);
    await _tap(tester, 'Pengguna HR');
    expect(find.text('Sari'), findsOneWidget);
    expect(find.text('baru@example.test'), findsOneWidget);

    await _tap(tester, 'Kirim undangan');
    expect(find.text('Masukkan email yang valid.'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), 'hr@example.test');
    api.writeFailure = (409, {'code': 'EMAIL_ALREADY_MEMBER'});
    await _tap(tester, 'Kirim undangan');
    expect(find.textContaining('sudah menjadi anggota'), findsOneWidget);

    api.writeFailure = null;
    await _tap(tester, 'Kirim undangan');
    expect(find.textContaining('sudah menjadi anggota'), findsNothing);
    expect(api.requests.lastWhere((request) => request.method == 'POST').data, {
      'email': 'hr@example.test',
    });
    await _tap(tester, 'Kirim ulang');
    expect(api.writes.last, 'POST /hr-users/invitations/i1/resend');
    await _tap(tester, 'Batalkan');
    await tester.tap(_dialogButton('Batalkan undangan'));
    await tester.pumpAndSettle();
    expect(api.writes.last, 'POST /hr-users/invitations/i1/cancel');
    await _tap(tester, 'Cabut');
    await tester.tap(_dialogButton('Cabut akses'));
    await tester.pumpAndSettle();
    expect(api.writes.last, 'POST /hr-users/u1/revoke');
  });

  testWidgets('settings screens fit a small screen with enlarged text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await openSettings(tester, _hrApi(), textScale: 1.5);
    await _tap(tester, 'Hari Libur');
    expect(find.text('Hari libur tidak dapat dimuat.'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await _tap(tester, 'Pengguna HR');
    expect(find.byType(HrUsersScreen), findsOneWidget);
    await tester.ensureVisible(find.text('Batalkan'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('dashboard shows requests and agenda from the server', (
    tester,
  ) async {
    final api = FakeApi({
      '/reports/dashboard/activity': {
        'data': {
          'today': {'on_time': 5, 'late': 2, 'not_clocked_in': 1},
          'requests': [
            {
              'kind': 'overtime',
              'title': null,
              'employee_name': 'Budi',
              'status': 'pending',
              'submitted_at': '2026-12-20T05:00:00Z',
            },
          ],
          'agenda': [
            {'kind': 'holiday', 'title': 'Tahun Baru', 'date': '2027-01-01'},
          ],
        },
      },
    });
    await tester.pumpWidget(
      MaterialApp(
        home: mainNavigation(
          user: _user,
          tenant: const TenantModel(id: 'tenant-1', name: 'PT', role: 'hr'),
          api: api,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('5 tepat waktu · 2 terlambat · 1 belum absen'),
      findsOneWidget,
    );
    expect(find.text('Budi'), findsOneWidget);
    expect(find.text('Lembur · Menunggu · 20/12/2026'), findsOneWidget);
    expect(find.text('Hari libur · 01/01/2027'), findsOneWidget);
  });
}

FakeApi _hrApi() => FakeApi({
  '/hr-users': {
    'data': [
      {
        'id': 'u1',
        'name': 'Sari',
        'email': 'sari@example.test',
        'account_active': true,
      },
    ],
    'meta': {'current_page': 1, 'last_page': 1},
  },
  '/hr-users/invitations': {
    'data': [
      {
        'id': 'i1',
        'email': 'baru@example.test',
        'status': 'pending',
        'email_sent': true,
        'expires_at': '2027-01-01T05:00:00Z',
      },
    ],
  },
});

Finder _dialogButton(String text) => find.descendant(
  of: find.byType(AlertDialog),
  matching: find.widgetWithText(TextButton, text),
);

Future<void> _tap(WidgetTester tester, String text) async {
  // Daftar pengaturan baru membangun baris yang terlihat.
  for (var i = 0; i < 20 && find.text(text).evaluate().isEmpty; i++) {
    await tester.drag(
      find.byType(Scrollable).hitTestable().first,
      const Offset(0, -120),
    );
    await tester.pumpAndSettle();
  }
  final target = find.text(text).last;
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> _tapTooltip(WidgetTester tester, String tooltip) async {
  await tester.ensureVisible(find.byTooltip(tooltip));
  await tester.pumpAndSettle();
  await tester.tap(find.byTooltip(tooltip));
  await tester.pumpAndSettle();
}

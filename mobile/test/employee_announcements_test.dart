import 'package:absensi/core/theme/app_theme.dart';
import 'package:absensi/features/announcements/data/announcement_repository.dart';
import 'package:absensi/features/announcements/presentation/employee_announcement_screen.dart';
import 'package:absensi/features/announcements/presentation/employee_announcements_screen.dart';
import 'package:absensi/features/auth/models/user_model.dart';
import 'package:absensi/features/tenant/models/tenant_model.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/test_app.dart';

const _tenant = TenantModel(
  id: 'tenant-1',
  name: 'Perusahaan Contoh',
  role: 'employee',
);

Map<String, Object?> _announcement({
  String? readAt,
  String? cancelledAt,
  bool timed = true,
}) => {
  'id': 'a-1',
  'type': timed ? 'meeting' : 'announcement',
  'title': 'Rapat & evaluasi',
  'body': 'Bahas target.\nBawa laporan.',
  'location': timed ? 'Ruang Mawar' : null,
  'starts_at': timed ? DateTime(2027, 1, 5, 9).toUtc().toIso8601String() : null,
  'ends_at': timed
      ? DateTime(2027, 1, 5, 10, 30).toUtc().toIso8601String()
      : null,
  'sender_name': 'Rina',
  'cancelled_at': cancelledAt,
  'created_at': DateTime(2027, 1, 4, 8).toUtc().toIso8601String(),
  'read_at': readAt,
};

FakeApi _api(Map<String, Object?> announcement) => FakeApi({
  '/me/announcements': {
    'data': [announcement],
    'meta': {'current_page': 1, 'last_page': 1},
  },
  '/notifications': {
    'data': [
      {
        'id': 'n-1',
        'event_type': 'announcement_published',
        'subject_id': 'a-1',
        'details': {'type': 'meeting', 'title': 'Rapat & evaluasi'},
        'read_at': null,
        'created_at': '2027-01-04T01:00:00Z',
      },
    ],
  },
})..writeFailure = (200, {'data': announcement});

void main() {
  testWidgets('employee opens a message from the menu and the bell', (
    tester,
  ) async {
    final api = _api(_announcement());
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: mainNavigation(
          user: const UserModel(name: 'Ayu', email: 'ayu@example.test'),
          tenant: _tenant,
          api: api,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Meeting: Rapat & evaluasi'), findsOneWidget);
    await _tap(tester, find.text('Pengumuman'));
    expect(find.byType(EmployeeAnnouncementsScreen), findsOneWidget);
    expect(find.text('Belum dibaca'), findsOneWidget);
    expect(find.text('Meeting · 05/01/2027 09.00–10.30'), findsOneWidget);

    api.responses['/me/announcements'] = {
      'data': [_announcement(readAt: '2027-01-04T02:00:00Z')],
      'meta': {'current_page': 1, 'last_page': 1},
    };
    await _tap(tester, find.text('Rapat & evaluasi'));
    expect(api.writes, ['PATCH /me/announcements/a-1/read']);
    expect(api.requests.last.path, '/notifications');
    expect(find.text('Ruang Mawar'), findsOneWidget);
    expect(find.textContaining('oleh Rina'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Belum dibaca'), findsNothing);

    await tester.tap(find.byTooltip('Notifikasi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Meeting: Rapat & evaluasi').last);
    await tester.pumpAndSettle();
    expect(find.byType(EmployeeAnnouncementScreen), findsOneWidget);
    expect(find.byType(EmployeeAnnouncementsScreen), findsNothing);
    expect(api.writes, contains('PATCH /notifications/n-1/read'));
  });

  testWidgets('events reach the phone calendar when the app opens', (
    tester,
  ) async {
    const channel = MethodChannel('orvanta/calendar');
    final calls = <Map<Object?, Object?>>[];
    var answer = <String, Object?>{'status': 'denied'};
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      calls.add(call.arguments as Map<Object?, Object?>);
      return answer;
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        null,
      ),
    );
    final start = DateTime.now().add(const Duration(days: 2));
    final event = {
      ..._announcement(),
      'starts_at': start.toUtc().toIso8601String(),
      'ends_at': null,
      'remind_at': start
          .subtract(const Duration(minutes: 30))
          .toUtc()
          .toIso8601String(),
      'timezone': 'Asia/Jakarta',
    };
    final api = _api(event);
    (api.responses['/me/announcements'] as Map)['data'] = [
      event,
      {..._announcement(timed: false), 'id': 'a-2'},
      {...event, 'id': 'a-3', 'starts_at': '2020-01-01T00:00:00Z'},
      {...event, 'id': 'a-4', 'cancelled_at': '2027-01-04T02:00:00Z'},
    ];
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: mainNavigation(
          user: const UserModel(name: 'Ayu', email: 'ayu@example.test'),
          tenant: _tenant,
          api: api,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(calls.single['email'], 'ayu@example.test');
    expect(calls.single['ask'], false);
    final events = (calls.single['events'] as List).cast<Map>();
    expect(events.map((item) => item['id']), ['a-1', 'a-4']);
    expect(events.map((item) => item['cancelled']), [false, true]);
    final sent = events.first;
    expect(sent['start'], start.millisecondsSinceEpoch);
    expect(sent['end'] - sent['start'], 60 * 60 * 1000);
    expect(sent['start'] - sent['remind'], 30 * 60 * 1000);
    expect(sent['timezone'], 'Asia/Jakarta');

    await _tap(tester, find.text('Pengumuman'));
    answer = {'status': 'synced', 'account': 'ayu@gmail.test'};
    await _tap(tester, find.text('Izinkan'));
    expect(calls.last['ask'], true);
    expect(find.textContaining('Google Calendar ayu@gmail.test'), findsOne);

    answer = {'status': 'no_account'};
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
    expect(calls, hasLength(3));
    expect(find.textContaining('Tambahkan akun Google'), findsOne);
  });

  testWidgets('a cancelled message says so', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: EmployeeAnnouncementScreen(
          tenant: _tenant,
          announcementId: 'a-1',
          repository: AnnouncementRepository(
            _api(_announcement(cancelledAt: '2027-01-04T02:00:00Z')).dio(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('dibatalkan oleh perusahaan'), findsOneWidget);
  });

  testWidgets('a missing message can be retried', (tester) async {
    final api = _api(_announcement(timed: false))..writeFailure = (404, {});
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: EmployeeAnnouncementScreen(
          tenant: _tenant,
          announcementId: 'a-1',
          repository: AnnouncementRepository(api.dio()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    api.writeFailure = (200, {'data': _announcement(timed: false)});
    await _tap(tester, find.text('Coba lagi'));
    expect(find.text('Rapat & evaluasi'), findsOneWidget);
    expect(find.text('Waktu'), findsNothing);
  });
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder.last);
  await tester.pumpAndSettle();
  await tester.tap(finder.last);
  await tester.pumpAndSettle();
}

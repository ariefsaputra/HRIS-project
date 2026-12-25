import 'package:absensi/core/theme/app_theme.dart';
import 'package:absensi/features/announcements/data/announcement_repository.dart';
import 'package:absensi/features/announcements/presentation/employee_announcement_screen.dart';
import 'package:absensi/features/announcements/presentation/employee_announcements_screen.dart';
import 'package:absensi/features/auth/models/user_model.dart';
import 'package:absensi/features/tenant/models/tenant_model.dart';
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

import 'package:absensi/core/storage/secure_storage.dart';
import 'package:absensi/core/theme/app_theme.dart';
import 'package:absensi/features/announcements/presentation/employee_announcement_screen.dart';
import 'package:absensi/features/auth/models/user_model.dart';
import 'package:absensi/features/dashboard/presentation/admin_feature_screen.dart';
import 'package:absensi/features/leave/presentation/admin_leave_screen.dart';
import 'package:absensi/features/notifications/data/push_notifications.dart';
import 'package:absensi/features/overtime/presentation/employee_overtime_screen.dart';
import 'package:absensi/features/payroll/presentation/employee_payslips_screen.dart';
import 'package:absensi/features/tenant/models/tenant_model.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/test_app.dart';

PushMessage _message(String event, {String tenantId = 'tenant-1'}) =>
    PushMessage(
      id: 'n-1',
      tenantId: tenantId,
      eventType: event,
      subjectId: 's-1',
      title: 'Slip gaji',
      body: 'Slip gaji Desember 2026 sudah terbit.',
    );

Future<void> _open(
  WidgetTester tester,
  FakeApi api,
  FakePushMessaging messaging, {
  String role = 'employee',
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: mainNavigation(
        user: const UserModel(name: 'Ayu', email: 'ayu@example.test'),
        tenant: TenantModel(id: 'tenant-1', name: 'Contoh', role: role),
        api: api,
        pushMessaging: messaging,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('the phone registers and a tapped message opens its screen', (
    tester,
  ) async {
    final api = FakeApi();
    final messaging = FakePushMessaging();
    await _open(tester, api, messaging);
    expect(messaging.permissionRequests, 1);
    expect(api.writes, ['PUT /me/push-device']);
    expect(api.requests.lastWhere((item) => item.method == 'PUT').data, {
      'fid': 'phone-1',
    });

    messaging.openedMessages.add(_message('payslip_published'));
    await tester.pumpAndSettle();
    expect(find.byType(EmployeePayslipsScreen), findsOneWidget);
    expect(api.writes.last, 'PATCH /notifications/n-1/read');

    messaging.openedMessages.add(_message('overtime_decided'));
    await tester.pumpAndSettle();
    expect(find.byType(EmployeeOvertimeScreen), findsOneWidget);
    expect(find.byType(EmployeePayslipsScreen), findsNothing);
  });

  testWidgets('a message tapped while the app was closed opens on start', (
    tester,
  ) async {
    await _open(
      tester,
      FakeApi(),
      FakePushMessaging(initial: _message('announcement_reminder')),
    );
    expect(find.byType(EmployeeAnnouncementScreen), findsOneWidget);
  });

  testWidgets('an open app shows the message without leaving the screen', (
    tester,
  ) async {
    final messaging = FakePushMessaging();
    await _open(tester, FakeApi(), messaging);
    messaging.receivedMessages.add(
      _message('payslip_published', tenantId: 'tenant-2'),
    );
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);

    messaging.receivedMessages.add(_message('payslip_published'));
    await tester.pumpAndSettle();
    expect(
      find.text('Slip gaji: Slip gaji Desember 2026 sudah terbit.'),
      findsOneWidget,
    );
    expect(find.byType(EmployeePayslipsScreen), findsNothing);
    await tester.tap(find.text('Buka'));
    await tester.pumpAndSettle();
    expect(find.byType(EmployeePayslipsScreen), findsOneWidget);
  });

  testWidgets('a failed registration is sent again when the app reopens', (
    tester,
  ) async {
    final api = FakeApi()..writeFailure = (503, const {'message': 'down'});
    await _open(tester, api, FakePushMessaging());
    api.writeFailure = null;
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
      await tester.pumpAndSettle();
    }
    expect(api.writes, ['PUT /me/push-device', 'PUT /me/push-device']);
  });

  testWidgets('an owner receives approval requests and opens the list', (
    tester,
  ) async {
    final api = FakeApi();
    final messaging = FakePushMessaging();
    await _open(tester, api, messaging, role: 'owner');
    expect(messaging.permissionRequests, 1);
    expect(api.writes, ['PUT /me/push-device']);

    messaging.openedMessages.add(_message('overtime_approval_needed'));
    await tester.pumpAndSettle();
    expect(find.byType(AdminFeatureScreen), findsOneWidget);
    expect(find.text('Lembur'), findsWidgets);

    messaging.openedMessages.add(_message('leave_approval_needed'));
    await tester.pumpAndSettle();
    expect(find.byType(AdminLeaveScreen), findsOneWidget);
  });

  testWidgets('HR is not asked and their phone is not registered', (
    tester,
  ) async {
    final api = FakeApi();
    final messaging = FakePushMessaging();
    await _open(tester, api, messaging, role: 'hr');
    expect(messaging.permissionRequests, 0);
    expect(api.writes, isEmpty);
  });

  test('a session without "Ingat saya" does not receive push', () async {
    FlutterSecureStorage.setMockInitialValues({});
    final storage = SecureStorage();
    await storage.saveToken('token', remember: false);
    final api = FakeApi();
    final messaging = FakePushMessaging();
    await PushNotifications(
      api.dio(),
      storage,
      messaging,
    ).start(onOpened: (_) {}, onReceived: (_) {});
    expect(messaging.permissionRequests, 0);
    expect(api.requests, isEmpty);
  });

  test('messages from elsewhere are ignored', () {
    expect(PushMessage.parse(const RemoteMessage(data: {'a': 'b'})), isNull);
    final message = PushMessage.parse(
      const RemoteMessage(
        data: {
          'notification_id': 'n-1',
          'tenant_id': 'tenant-1',
          'event_type': 'leave_decided',
          'subject_id': 's-1',
        },
        notification: RemoteNotification(title: 'Cuti', body: 'Disetujui.'),
      ),
    )!;
    expect(message.notification.subjectId, 's-1');
    expect(message.title, 'Cuti');
  });
}

import 'package:absensi/features/attendance/presentation/attendance_punch_info.dart';
import 'package:absensi/features/dashboard/data/employee_dashboard_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

EmployeeAttendanceToday _today({String? clockIn, String? clockOut}) =>
    EmployeeAttendanceToday(
      workDate: '2026-12-01',
      timezone: 'Asia/Jakarta',
      shiftName: null,
      locationName: null,
      clockedInAt: clockIn,
      clockedOutAt: clockOut,
      occurrenceStatus: 'completed',
      canClockIn: false,
      canClockOut: false,
      reason: 'completed',
    );

String _expectedLocal(String time) {
  final date = DateTime.parse(time).toLocal();
  String two(int value) => value.toString().padLeft(2, '0');
  return '${two(date.day)}-${two(date.month)}-${date.year} '
      '${two(date.hour)}:${two(date.minute)}:${two(date.second)}';
}

void main() {
  testWidgets(
    'shows both server punches with local dates for overnight shifts',
    (tester) async {
      const clockIn = '2026-12-01T14:00:03.123456Z';
      const clockOut = '2026-12-02T01:00:04.123456Z';
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AttendancePunchInfo(
              today: _today(clockIn: clockIn, clockOut: clockOut),
            ),
          ),
        ),
      );

      expect(find.text('Absensi tercatat'), findsOneWidget);
      expect(find.text('Masuk: ${_expectedLocal(clockIn)}'), findsOneWidget);
      expect(find.text('Pulang: ${_expectedLocal(clockOut)}'), findsOneWidget);
      expect(
        find.text('Waktu perangkat (berdasarkan catatan server)'),
        findsOneWidget,
      );
    },
  );

  testWidgets('reports an invalid timestamp without inventing a time', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AttendancePunchInfo(today: _today(clockIn: 'invalid')),
        ),
      ),
    );
    expect(find.text('Masuk: Waktu dari server tidak valid'), findsOneWidget);
    expect(find.textContaining('Pulang:'), findsNothing);
  });
}

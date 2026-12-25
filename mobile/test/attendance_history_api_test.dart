import 'dart:convert';

import 'package:absensi/core/network/api_interceptors.dart';
import 'package:absensi/core/storage/secure_storage.dart';
import 'package:absensi/features/attendance/data/attendance_history_repository.dart';
import 'package:absensi/features/attendance/presentation/attendance_history_screen.dart';
import 'package:absensi/features/attendance/presentation/attendance_punch_info.dart';
import 'package:absensi/features/attendance/presentation/attendance_today_text.dart';
import 'package:absensi/features/dashboard/data/employee_dashboard_repository.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/test_app.dart';

class _Storage extends SecureStorage {
  @override
  Future<String?> getToken() async => 'test-token';

  @override
  Future<String?> getTenantId() async => 'wrong-tenant';
}

class _Adapter implements HttpClientAdapter {
  final requests = <RequestOptions>[];
  bool malformed = false;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    if (options.path.endsWith('/photo')) {
      return ResponseBody.fromBytes([1, 2, 3], 200);
    }
    if (options.path == '/attendance/me/today') {
      return ResponseBody.fromString(
        jsonEncode({
          'data': {
            'occurrence': null,
            'candidate_work_date': '2026-12-01',
            'timezone': 'Asia/Jakarta',
            'can_clock_in': true,
            'can_clock_out': false,
            'reason': null,
          },
        }),
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    }
    return ResponseBody.fromString(
      jsonEncode({
        'data': [
          {
            'id': 'record-id',
            'work_date': '2026-12-01',
            'timezone': 'Asia/Jakarta',
            'status': 'completed',
            'shift': {'name': 'Malam'},
            'work_location': {'name': 'Kantor'},
            'clocked_in_at': '2026-12-01T14:00:00Z',
            'clocked_out_at': '2026-12-02T01:00:00Z',
            'selfie': {
              'available': true,
              'event_id': malformed ? null : 'event-id',
              'download_url': 'https://untrusted.example/photo',
            },
          },
        ],
        'meta': {'current_page': 1, 'last_page': 2},
      }),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late _Adapter adapter;
  late AttendanceHistoryRepository repository;

  setUp(() {
    adapter = _Adapter();
    final dio = Dio()..httpClientAdapter = adapter;
    dio.interceptors.add(ApiInterceptors(_Storage()));
    repository = AttendanceHistoryRepository(dio);
  });

  test(
    'uses tenant-scoped API paths and authenticated private photo',
    () async {
      final page = await repository.history('tenant-a', 1);
      expect(page.records.single.workDate, '2026-12-01');
      expect(page.lastPage, 2);
      expect(adapter.requests.first.queryParameters, {'page': 1});
      expect(
        await repository.photo(
          'tenant-a',
          page.records.single.id,
          page.records.single.photoEventId!,
        ),
        [1, 2, 3],
      );
      expect(
        adapter.requests.last.path,
        '/attendance/records/record-id/events/event-id/photo',
      );
      expect(
        adapter.requests.every((r) => r.headers['X-Tenant-ID'] == 'tenant-a'),
        isTrue,
      );
      expect(
        adapter.requests.last.headers['Authorization'],
        'Bearer test-token',
      );
      await expectLater(
        repository.photo('tenant-a', '../invalid', 'event-id'),
        throwsFormatException,
      );
    },
  );

  test(
    'rejects invalid photo metadata instead of inventing an event',
    () async {
      adapter.malformed = true;
      await expectLater(
        repository.history('tenant-a', 1),
        throwsFormatException,
      );
    },
  );

  testWidgets('shows history and server-provided overnight detail', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: AttendanceHistoryScreen(
          tenantId: 'tenant-a',
          repository: repository,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('2026-12-01'), findsOneWidget);
    expect(find.text('1 / 2'), findsOneWidget);
    await tester.tap(find.text('2026-12-01'));
    await tester.pumpAndSettle();
    expect(find.text('Shift: Malam'), findsOneWidget);
    expect(find.text('Status: Selesai'), findsOneWidget);
    expect(
      find.text('Pulang: ${attendanceLocalTime('2026-12-02T01:00:00Z')}'),
      findsOneWidget,
    );
    expect(find.text('Lihat foto absensi terakhir'), findsOneWidget);
  });

  testWidgets('attendance screen loads status and opens history', (
    tester,
  ) async {
    final dio = Dio()..httpClientAdapter = adapter;
    dio.interceptors.add(ApiInterceptors(_Storage()));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: employeeAttendance(
            tenantId: 'tenant-a',
            todayRepository: EmployeeDashboardRepository(dio),
            historyRepository: repository,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Absensi masuk tersedia'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Absensi Masuk'),
          )
          .onPressed,
      isNull,
    );
    await tester.ensureVisible(find.text('Riwayat Absensi'));
    await tester.tap(find.text('Riwayat Absensi'));
    await tester.pumpAndSettle();
    expect(find.text('2026-12-01'), findsOneWidget);
  });

  test('explains a missing clock-out instead of showing it as ineligible', () {
    const today = EmployeeAttendanceToday(
      workDate: '2026-12-25',
      timezone: 'Asia/Jakarta',
      shiftName: 'Pagi',
      locationName: 'Kantor',
      clockedInAt: '2026-12-25T00:00:00Z',
      clockedOutAt: null,
      occurrenceStatus: 'missing_clock_out',
      canClockIn: false,
      canClockOut: false,
      reason: 'not_eligible',
    );
    expect(
      attendanceTodayStatus(today),
      contains('Absen pulang tidak tercatat'),
    );
    expect(
      attendanceRecordStatus('missing_clock_out'),
      'Absen pulang tidak tercatat',
    );
  });

  test('names a passed clock-in limit and the unmet condition', () {
    EmployeeAttendanceToday today(Map<String, Object?> extra) =>
        EmployeeAttendanceToday.fromJson({
          'occurrence': null,
          'candidate_work_date': null,
          'timezone': null,
          'can_clock_in': false,
          'can_clock_out': false,
          ...extra,
        });
    expect(
      attendanceTodayStatus(
        today({
          'reason': 'outside_window',
          'clock_in_opens_at': '2026-12-25T01:00:00.000000Z',
          'clock_in_closes_at': '2026-12-25T06:00:00.000000Z',
        }),
      ),
      'Batas absensi masuk hari ini sudah lewat',
    );
    expect(
      attendanceTodayStatus(
        today({
          'reason': 'not_eligible',
          'reason_detail': 'hr_assignment_not_found',
        }),
      ),
      contains('Penempatan kerja Anda belum aktif'),
    );
    expect(
      attendanceTodayStatus(today({'reason': 'not_eligible'})),
      'Tidak memenuhi syarat absensi. Hubungi HR',
    );
  });
}

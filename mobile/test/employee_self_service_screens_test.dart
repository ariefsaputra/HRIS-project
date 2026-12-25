import 'dart:convert';
import 'dart:typed_data';

import 'package:absensi/core/theme/app_theme.dart';
import 'package:absensi/features/attendance/data/attendance_history_repository.dart';
import 'package:absensi/features/attendance/data/employee_schedule_repository.dart';
import 'package:absensi/features/attendance/presentation/attendance_history_screen.dart';
import 'package:absensi/features/auth/models/user_model.dart';
import 'package:absensi/features/employee/data/employee_own_files_repository.dart';
import 'package:absensi/features/employee/presentation/employee_own_files_screen.dart';
import 'package:absensi/features/leave/data/employee_leave_repository.dart';
import 'package:absensi/features/notifications/data/notification_repository.dart';
import 'package:absensi/features/payroll/data/employee_payslip_repository.dart';
import 'package:absensi/features/payroll/presentation/employee_payslips_screen.dart';
import 'package:absensi/features/tenant/models/tenant_model.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/test_app.dart';

const _tenant = TenantModel(
  id: 'tenant-1',
  name: 'Perusahaan Contoh',
  role: 'employee',
);

void main() {
  testWidgets('employee opens the schedule and moves two weeks ahead', (
    tester,
  ) async {
    final adapter = _Adapter({
      '/attendance/me/summary': {
        'data': {
          'month': '2026-12',
          'scheduled_days': 22,
          'present_days': 18,
          'late_days': 2,
          'leave_days': 1,
          'absent_days': 3,
          'missing_clock_out_days': 1,
          'worked_minutes': 8130,
        },
      },
      '/attendance/me/schedule': {
        'data': [
          {
            'work_date': '2026-12-25',
            'status': 'working',
            'timezone': 'Asia/Jakarta',
            'work_location': 'Kantor Pusat',
            'shift': {
              'name': 'Pagi',
              'start_at': DateTime(2026, 12, 25, 9).toUtc().toIso8601String(),
              'end_at': DateTime(2026, 12, 25, 17).toUtc().toIso8601String(),
              'required_work_minutes': null,
            },
          },
          {
            'work_date': '2026-12-26',
            'status': 'day_off',
            'holiday': 'Cuti bersama',
            'timezone': 'Asia/Jakarta',
            'work_location': null,
            'shift': null,
          },
        ],
      },
    });
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: mainNavigation(
          user: const UserModel(name: 'Ayu', email: 'ayu@example.test'),
          tenant: _tenant,
          employeeScheduleRepository: EmployeeScheduleRepository(adapter.dio()),
        ),
      ),
    );
    await _tap(tester, 'Jadwal Shift');
    expect(find.text('Jumat, 25/12/2026'), findsOneWidget);
    expect(find.text('Pagi · 09.00–17.00'), findsOneWidget);
    expect(find.text('Kantor Pusat'), findsOneWidget);
    expect(find.text('Libur'), findsOneWidget);
    expect(find.text('Hari libur: Cuti bersama'), findsOneWidget);
    expect(find.text('Rekap Desember 2026'), findsOneWidget);
    expect(find.text('Hadir 18 dari 22 hari kerja'), findsOneWidget);
    expect(find.text('Total kerja 135 jam 30 menit'), findsOneWidget);
    expect(adapter.requests.last.queryParameters, isEmpty);

    await tester.tap(find.byTooltip('Bulan berikutnya'));
    await tester.pumpAndSettle();
    expect(adapter.requests.last.queryParameters, {'month': '2027-01'});

    await _tap(tester, 'Berikutnya');
    expect(adapter.requests.last.queryParameters, {'from': '2027-01-08'});
    expect(adapter.requests.last.headers['X-Tenant-ID'], 'tenant-1');
  });

  testWidgets('employee asks to correct a forgotten clock-out', (tester) async {
    final adapter = _Adapter({
      '/attendance/me/records': {
        'data': [_record()],
        'meta': {'current_page': 1, 'last_page': 1},
      },
      '/attendance/me/correction-requests': {'data': <Object>[]},
    });
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: AttendanceHistoryScreen(
          tenantId: 'tenant-1',
          repository: AttendanceHistoryRepository(adapter.dio()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _tap(tester, '2026-12-07');
    await _tap(tester, 'Ajukan koreksi jam pulang');
    await _tap(tester, 'Kirim pengajuan');
    expect(find.text('Pilih jam pulang.'), findsOneWidget);
    expect(find.text('Alasan minimal 5 karakter.'), findsOneWidget);

    await _tap(tester, 'Jam pulang');
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).last, 'Lupa absen');
    adapter.failure = (409, 'CORRECTION_REQUEST_PENDING');
    await _tap(tester, 'Kirim pengajuan');
    expect(find.textContaining('masih menunggu'), findsOneWidget);

    adapter.failure = null;
    adapter.responses['/attendance/me/correction-requests'] = {
      'data': [
        {
          'attendance_record_id': 'record-1',
          'status': 'pending',
          'proposed_clocked_out_at': '2026-12-07T10:00:00.000000Z',
          'decision_reason': null,
        },
      ],
    };
    await _tap(tester, 'Kirim pengajuan');
    final sent =
        adapter.requests.lastWhere((r) => r.method == 'POST').data as Map;
    expect(
      DateTime.parse(sent['clocked_out_at'] as String).toLocal(),
      DateTime(2026, 12, 7, 17),
    );
    expect(sent['reason'], 'Lupa absen');
    expect(find.textContaining('Koreksi menunggu persetujuan'), findsOneWidget);
    expect(find.text('Ajukan koreksi jam pulang'), findsNothing);
  });

  testWidgets('employee reads a payslip and opens its PDF', (tester) async {
    final adapter = _Adapter({
      '/payroll/me/payslips': {
        'data': [
          {
            'id': 'slip-1',
            'period': '2026-11',
            'paid_workdays': 21,
            'total_workdays': 22,
            'base_amount': '5000000.00',
            'allowances': [
              {'name': 'Transport', 'amount': '750000'},
            ],
            'overtime_amount': '125000.50',
            'gross_amount': '5875000.50',
            'deductions': <Object>[],
            'statutory_deductions': [
              {'name': 'BPJS JHT', 'amount': '100000.00'},
              {'name': 'PPh 21', 'amount': '-44827.00'},
            ],
            'deduction_amount': '55173.00',
            'net_amount': '5819827.50',
          },
        ],
        'meta': {'current_page': 1, 'last_page': 1},
      },
      '/payroll/me/payslips/slip-1/link': {
        'data': {'url': 'https://hris.example.test/berkas/slip?signature=x'},
      },
    });
    final opened = <Uri>[];
    var result = true;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: EmployeePayslipsScreen(
          tenant: _tenant,
          repository: EmployeePayslipRepository(adapter.dio()),
          openLink: (link) async {
            opened.add(link);
            return result;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Gaji bersih Rp 5.819.827,50'), findsOneWidget);
    await _tap(tester, 'November 2026');
    for (final text in [
      '21 dari 22',
      'Rp 750.000',
      'Rp 125.000,50',
      '-Rp 100.000',
      'PPh 21 (pengembalian)',
      'Rp 44.827',
    ]) {
      expect(find.text(text), findsOneWidget);
    }
    await _tap(tester, 'Buka PDF');
    expect(opened.single.path, '/berkas/slip');
    result = false;
    await _tap(tester, 'Buka PDF');
    expect(find.text('Slip gaji tidak dapat dibuka.'), findsOneWidget);
  });

  testWidgets('employee reads notifications and opens the subject', (
    tester,
  ) async {
    Map<String, Object?> notification(String event, {String? readAt}) => {
      'id': event,
      'event_type': event,
      'details': event == 'payslip_published'
          ? {'period': '2026-11'}
          : {'status': 'approved'},
      'read_at': readAt,
      'created_at': '2026-12-20T03:00:00.000000Z',
    };
    final adapter = _Adapter({
      '/notifications': {
        'data': [
          notification('payslip_published'),
          notification('leave_decided', readAt: '2026-12-20T04:00:00Z'),
        ],
      },
    });
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: mainNavigation(
          user: const UserModel(name: 'Ayu', email: 'ayu@example.test'),
          tenant: _tenant,
          employeeLeaveRepository: EmployeeLeaveRepository(adapter.dio()),
          employeePayslipRepository: EmployeePayslipRepository(adapter.dio()),
          notificationRepository: NotificationRepository(adapter.dio()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    // Informasi di Beranda menampilkan notifikasi terbaru.
    expect(find.text('Slip gaji November 2026 sudah terbit.'), findsOneWidget);
    expect(tester.widget<Badge>(find.byType(Badge)).isLabelVisible, isTrue);
    await tester.tap(find.byTooltip('Notifikasi'));
    await tester.pumpAndSettle();
    expect(find.text('Pengajuan cuti Anda disetujui.'), findsOneWidget);
    expect(find.textContaining('Belum dibaca'), findsOneWidget);
    adapter.responses['/notifications'] = {
      'data': [
        notification('payslip_published', readAt: '2026-12-20T05:00:00Z'),
      ],
    };
    await tester.tap(find.text('Slip gaji November 2026 sudah terbit.').last);
    await tester.pumpAndSettle();
    expect(find.byType(EmployeePayslipsScreen), findsOneWidget);
    final read = adapter.requests.singleWhere((r) => r.method == 'PATCH');
    expect(read.path, '/notifications/payslip_published/read');
    expect(read.headers['X-Tenant-ID'], 'tenant-1');
    expect(tester.widget<Badge>(find.byType(Badge)).isLabelVisible, isFalse);
  });

  testWidgets('employee reads their own profile from the account tab', (
    tester,
  ) async {
    final adapter = _Adapter({
      '/attendance/me/profile': {
        'data': {
          'employee_number': 'KRY-7',
          'display_name': 'Ayu Lestari',
          'status': 'active',
          'join_date': '2024-02-01',
        },
      },
    });
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: mainNavigation(
          user: const UserModel(name: 'Ayu', email: 'ayu@example.test'),
          tenant: _tenant,
          employeeOwnFilesRepository: EmployeeOwnFilesRepository(adapter.dio()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(NavigationDestination).at(2));
    await tester.pumpAndSettle();
    await _tap(tester, 'Profil Saya');
    expect(find.text('KRY-7'), findsOneWidget);
    expect(find.text('Ayu Lestari'), findsOneWidget);
    expect(find.text('01/02/2024'), findsOneWidget);
    expect(find.text('Aktif'), findsOneWidget);
    expect(adapter.requests.single.headers['X-Tenant-ID'], 'tenant-1');
  });

  testWidgets('employee sees contracts and opens a shared document', (
    tester,
  ) async {
    final adapter = _Adapter({
      '/me/contracts': {
        'data': [
          {
            'contract_number': 'K-001',
            'contract_type': 'permanent',
            'start_date': '2026-12-01',
            'end_date': null,
            'status': 'active',
          },
        ],
      },
      '/me/documents': {
        'data': [
          {
            'id': 'doc-1',
            'title': 'Surat Keputusan',
            'original_filename': 'sk.pdf',
            'size_bytes': 2048,
          },
        ],
      },
      '/me/documents/doc-1/link': {
        'data': {'url': 'https://hris.example.test/berkas/1?signature=x'},
      },
    });
    final opened = <Uri>[];
    var result = true;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: EmployeeOwnFilesScreen(
          tenant: _tenant,
          repository: EmployeeOwnFilesRepository(adapter.dio()),
          openLink: (link) async {
            opened.add(link);
            return result;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('K-001'), findsOneWidget);
    expect(find.textContaining('Karyawan tetap · Aktif'), findsOneWidget);
    await _tap(tester, 'Surat Keputusan');
    expect(opened.single.host, 'hris.example.test');
    expect(find.text('Dokumen tidak dapat dibuka.'), findsNothing);

    result = false;
    await _tap(tester, 'Surat Keputusan');
    expect(find.text('Dokumen tidak dapat dibuka.'), findsOneWidget);
  });
}

Map<String, dynamic> _record() => {
  'id': 'record-1',
  'work_date': '2026-12-07',
  'timezone': 'Asia/Jakarta',
  'status': 'missing_clock_out',
  'shift': {'name': 'Pagi'},
  'work_location': {'name': 'Kantor Pusat'},
  'clocked_in_at': DateTime(2026, 12, 7, 9).toUtc().toIso8601String(),
  'clocked_out_at': null,
  'selfie': {'available': false, 'event_id': null},
};

Future<void> _tap(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text).last);
  await tester.pumpAndSettle();
  await tester.tap(find.text(text).last);
  await tester.pumpAndSettle();
}

class _Adapter implements HttpClientAdapter {
  final Map<String, Object> responses;
  final requests = <RequestOptions>[];
  (int, String)? failure;

  _Adapter(this.responses);

  Dio dio() => Dio()..httpClientAdapter = this;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final post = options.method == 'POST';
    final failed = post ? failure : null;
    final link = options.path.endsWith('/link');
    return ResponseBody.fromString(
      jsonEncode(
        failed != null
            ? {'code': failed.$2}
            : responses[options.path] ?? {'data': <String, Object>{}},
      ),
      failed?.$1 ?? (post && !link ? 201 : 200),
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

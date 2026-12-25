import 'dart:convert';

import 'package:absensi/app/navigation/main_navigation_screen.dart';
import 'package:absensi/core/theme/app_theme.dart';
import 'package:absensi/features/auth/models/user_model.dart';
import 'package:absensi/features/leave/data/employee_leave_repository.dart';
import 'package:absensi/features/leave/presentation/employee_leave_form_screen.dart';
import 'package:absensi/features/leave/presentation/employee_leave_screen.dart';
import 'package:absensi/features/tenant/models/tenant_model.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _tenant = TenantModel(
  id: 'tenant-1',
  name: 'Perusahaan Contoh',
  role: 'employee',
);

void main() {
  test(
    'repository submits dates, reason and tenant without identity',
    () async {
      final adapter = _Adapter();
      await _repository(adapter).create(
        tenantId: 'tenant-1',
        leaveTypeId: 'annual',
        startDate: DateTime(2027, 1, 4),
        endDate: DateTime(2027, 1, 6),
        reason: 'Acara keluarga',
      );
      final request = adapter.requests.single;
      expect(request.method, 'POST');
      expect(request.path, '/leave/me/requests');
      expect(request.headers['X-Tenant-ID'], 'tenant-1');
      expect(request.data, {
        'leave_type_id': 'annual',
        'start_date': '2027-01-04',
        'end_date': '2027-01-06',
        'reason': 'Acara keluarga',
      });
    },
  );

  test('repository loads every page of leave options', () async {
    final adapter = _Adapter()..optionPages = 2;
    final options = await _repository(adapter).options('tenant-1');
    expect(options.types, hasLength(2));
    expect(options.availableDays('annual', 2027), 9);
    expect(options.availableDays('annual', 2030), isNull);
  });

  test('calendar days include both ends across a year boundary', () {
    expect(leaveCalendarDays(DateTime(2027, 1, 4), DateTime(2027, 1, 4)), 1);
    expect(leaveCalendarDays(DateTime(2026, 12, 30), DateTime(2027, 1, 2)), 4);
  });

  testWidgets('employee opens leave from the dashboard and sees statuses', (
    tester,
  ) async {
    final adapter = _Adapter()
      ..leaves = [
        _leave('1', 'pending', step: 2, steps: ['approved', 'pending']),
        _leave('2', 'rejected', steps: ['rejected'], rejection: 'Jadwal penuh'),
      ];
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: MainNavigationScreen(
          user: const UserModel(name: 'Ayu', email: 'ayu@example.test'),
          tenant: _tenant,
          employeeLeaveRepository: _repository(adapter),
        ),
      ),
    );
    await tester.ensureVisible(find.text('Pengajuan Cuti'));
    await tester.tap(find.text('Pengajuan Cuti'));
    await tester.pumpAndSettle();

    expect(find.byType(EmployeeLeaveScreen), findsOneWidget);
    expect(adapter.requests.single.path, '/leave/me/requests');
    expect(adapter.requests.single.headers['X-Tenant-ID'], 'tenant-1');
    expect(find.text('Menunggu'), findsOneWidget);
    expect(find.text('Persetujuan tahap 2 dari 2'), findsOneWidget);
    expect(find.text('Ditolak'), findsOneWidget);
    expect(find.text('Alasan penolakan: Jadwal penuh'), findsOneWidget);
    expect(
      find.text('04/01/2027 – 06/01/2027 · 3 hari kalender'),
      findsNWidgets(2),
    );
    expect(find.text('Batalkan'), findsOneWidget);
  });

  testWidgets('employee cancels a pending request after confirming', (
    tester,
  ) async {
    final adapter = _Adapter()..leaves = [_leave('1', 'pending')];
    await _open(tester, adapter);
    await _tap(tester, 'Batalkan');
    await tester.tap(find.text('Kembali'));
    await tester.pumpAndSettle();
    expect(adapter.requests.where((r) => r.method == 'POST'), isEmpty);

    await _tap(tester, 'Batalkan');
    await tester.tap(find.text('Ya, batalkan'));
    await tester.pumpAndSettle();
    expect(
      adapter.requests.singleWhere((r) => r.method == 'POST').path,
      '/leave/me/requests/1/cancel',
    );
    expect(find.text('Dibatalkan'), findsOneWidget);
    expect(find.text('Batalkan'), findsNothing);
  });

  testWidgets('employee submits leave and the list refreshes', (tester) async {
    final adapter = _Adapter();
    await _open(tester, adapter);
    expect(find.text('Belum ada pengajuan cuti.'), findsOneWidget);
    await _tap(tester, 'Ajukan cuti');

    await _tap(tester, 'Kirim pengajuan');
    expect(find.text('Pilih jenis cuti.'), findsOneWidget);
    expect(find.text('Pilih tanggal cuti.'), findsOneWidget);
    expect(find.text('Alasan wajib diisi.'), findsOneWidget);
    expect(adapter.requests.where((r) => r.method == 'POST'), isEmpty);

    final today = await _fill(tester);
    expect(
      find.text(
        '1 hari kalender. Sisa saldo ${today.year}: ${adapter.available} hari.',
      ),
      findsOneWidget,
    );
    await _tap(tester, 'Kirim pengajuan');

    final sent =
        adapter.requests.singleWhere((r) => r.method == 'POST').data as Map;
    final date = today.toIso8601String().substring(0, 10);
    expect(sent['leave_type_id'], 'annual');
    expect(sent['start_date'], date);
    expect(sent['end_date'], date);
    expect(sent['reason'], 'Acara keluarga');
    expect(find.byType(EmployeeLeaveFormScreen), findsNothing);
    expect(find.text('Pengajuan cuti terkirim.'), findsOneWidget);
    expect(find.text('Menunggu'), findsOneWidget);
  });

  testWidgets('submission failures explain the cause and keep the form', (
    tester,
  ) async {
    final adapter = _Adapter()
      ..createStatus = 409
      ..createCode = 'LEAVE_REQUEST_OVERLAP';
    await _open(tester, adapter);
    await _tap(tester, 'Ajukan cuti');
    await _fill(tester);
    await _tap(tester, 'Kirim pengajuan');
    expect(find.textContaining('bertabrakan'), findsOneWidget);
    expect(find.text('Acara keluarga'), findsOneWidget);

    adapter.createCode = 'APPROVAL_WORKFLOW_NOT_CONFIGURED';
    await _tap(tester, 'Kirim pengajuan');
    expect(find.textContaining('belum diatur'), findsOneWidget);

    adapter.createStatus = 500;
    await _tap(tester, 'Kirim pengajuan');
    expect(find.textContaining('belum diketahui'), findsOneWidget);
  });

  testWidgets('unlinked accounts and malformed lists show an error', (
    tester,
  ) async {
    final adapter = _Adapter()..listStatus = 404;
    await _open(tester, adapter);
    expect(find.textContaining('belum tertaut'), findsOneWidget);
    adapter
      ..listStatus = 200
      ..leaves = [
        {'id': '1'},
      ];
    await _tap(tester, 'Coba lagi');
    expect(find.text('Respons server tidak valid.'), findsOneWidget);
  });

  testWidgets('leave screens fit a narrow screen with larger text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final adapter = _Adapter()..leaves = [_leave('1', 'pending')];
    await _open(tester, adapter, textScale: 1.5);
    await _tap(tester, 'Ajukan cuti');
    await tester.ensureVisible(find.text('Kirim pengajuan'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}

EmployeeLeaveRepository _repository(_Adapter adapter) =>
    EmployeeLeaveRepository(Dio()..httpClientAdapter = adapter);

Future<void> _open(
  WidgetTester tester,
  _Adapter adapter, {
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
      home: EmployeeLeaveScreen(
        tenant: _tenant,
        repository: _repository(adapter),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, String text) async {
  final target = find.text(text).last;
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

/// Memilih jenis cuti, hari ini sebagai awal dan akhir, lalu alasan.
Future<DateTime> _fill(WidgetTester tester) async {
  await tester.tap(find.byType(DropdownButtonFormField<EmployeeLeaveType>));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Cuti Tahunan').last);
  await tester.pumpAndSettle();
  await _tap(tester, 'Tanggal cuti');
  final today = DateTime.now();
  final day = find.text('${today.day}').hitTestable().first;
  await tester.tap(day);
  await tester.pumpAndSettle();
  await tester.tap(day);
  await tester.pumpAndSettle();
  await tester.tap(find.text('Save'));
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextFormField), 'Acara keluarga');
  return today;
}

Map<String, Object?> _leave(
  String id,
  String status, {
  int? step,
  List<String> steps = const ['pending'],
  String? rejection,
}) => {
  'id': id,
  'leave_type': {'id': 'annual', 'code': 'ANNUAL', 'name': 'Cuti Tahunan'},
  'start_date': '2027-01-04',
  'end_date': '2027-01-06',
  'reason': 'Acara keluarga',
  'status': status,
  'current_approval_step': status == 'pending' ? step ?? 1 : null,
  'approval_steps': [
    for (final (index, value) in steps.indexed)
      {
        'step_order': index + 1,
        'status': value,
        'decision_reason': value == 'rejected' ? rejection : null,
        'decided_at': null,
      },
  ],
};

class _Adapter implements HttpClientAdapter {
  final requests = <RequestOptions>[];
  List<Map<String, Object?>> leaves = [];
  int listStatus = 200;
  int createStatus = 201;
  String? createCode;
  int optionPages = 1;
  int available = 9;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final page = options.queryParameters['page'];
    if (options.path.endsWith('/types')) {
      return _json({
        'data': [
          {
            'id': page == 1 ? 'annual' : 'sick',
            'name': page == 1 ? 'Cuti Tahunan' : 'Sakit',
            'tracks_balance': page == 1,
          },
        ],
        'meta': {'current_page': page, 'last_page': optionPages, 'total': 1},
      });
    }
    if (options.path.endsWith('/balances')) {
      return _json({
        'data': [
          for (final year in {2027, DateTime.now().year})
            {
              'leave_type_id': 'annual',
              'year': year,
              'available_days': available,
            },
        ],
        'meta': {'current_page': page, 'last_page': 1, 'total': 1},
      });
    }
    if (options.path.endsWith('/cancel')) {
      leaves = [_leave('1', 'cancelled')];
      return _json({'data': leaves.single});
    }
    if (options.method == 'POST') {
      if (createStatus != 201) {
        return _json({'message': 'Rejected', 'code': createCode}, createStatus);
      }
      leaves = [_leave('1', 'pending')];
      return _json({'data': leaves.single}, 201);
    }
    return _json(
      listStatus == 200
          ? {
              'data': leaves,
              'meta': {
                'current_page': page,
                'last_page': 1,
                'total': leaves.length,
              },
            }
          : {'message': 'Not found', 'code': 'EMPLOYEE_NOT_LINKED'},
      listStatus,
    );
  }

  ResponseBody _json(Object body, [int status = 200]) =>
      ResponseBody.fromString(
        jsonEncode(body),
        status,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );

  @override
  void close({bool force = false}) {}
}

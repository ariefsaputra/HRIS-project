import 'dart:convert';

import 'package:absensi/app/navigation/main_navigation_screen.dart';
import 'package:absensi/core/theme/app_theme.dart';
import 'package:absensi/core/utils/api_timestamp.dart';
import 'package:absensi/features/auth/models/user_model.dart';
import 'package:absensi/features/overtime/data/employee_overtime_repository.dart';
import 'package:absensi/features/overtime/presentation/employee_overtime_form_screen.dart';
import 'package:absensi/features/overtime/presentation/employee_overtime_screen.dart';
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
  test('timestamps carry an explicit offset and keep the same instant', () {
    final value = DateTime(2027, 1, 4, 17, 5);
    final text = apiTimestamp(value);
    expect(text, matches(RegExp(r'^2027-01-04T17:05:00[+-]\d{2}:\d{2}$')));
    expect(DateTime.parse(text).isAtSameMomentAs(value), isTrue);
  });

  test('period and duration describe overnight overtime', () {
    final start = DateTime(2027, 1, 4, 22);
    final end = DateTime(2027, 1, 5, 0, 30);
    expect(
      formatOvertimePeriod(start, end),
      '04/01/2027, 22.00 – 05/01/2027, 00.30',
    );
    expect(formatOvertimeDuration(end.difference(start)), '2 jam 30 menit');
  });

  testWidgets('employee opens overtime and cancels only an own request', (
    tester,
  ) async {
    final adapter = _Adapter()
      ..items = [_overtime('1', 'employee'), _overtime('2', 'owner')];
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: MainNavigationScreen(
          user: const UserModel(name: 'Ayu', email: 'ayu@example.test'),
          tenant: _tenant,
          employeeOvertimeRepository: _repository(adapter),
        ),
      ),
    );
    await _tap(tester, 'Lembur');
    expect(find.byType(EmployeeOvertimeScreen), findsOneWidget);
    expect(adapter.requests.single.headers['X-Tenant-ID'], 'tenant-1');
    expect(find.text('Lembur ditugaskan perusahaan'), findsOneWidget);
    expect(find.text('Batalkan'), findsOneWidget);

    await _tap(tester, 'Batalkan');
    await tester.tap(find.text('Ya, batalkan'));
    await tester.pumpAndSettle();
    expect(
      adapter.requests.singleWhere((r) => r.method == 'POST').path,
      '/overtime/me/requests/1/cancel',
    );
  });

  testWidgets('employee submits overnight overtime', (tester) async {
    final adapter = _Adapter();
    await _open(tester, adapter);
    await _tap(tester, 'Ajukan lembur');
    await _tap(tester, 'Kirim pengajuan');
    expect(find.text('Pilih tanggal.'), findsOneWidget);
    expect(find.text('Pilih jam mulai.'), findsOneWidget);
    expect(find.text('Pilih jam selesai.'), findsOneWidget);
    expect(find.text('Alasan wajib diisi.'), findsOneWidget);

    await _fill(tester, start: ('22', '00'), end: ('22', '00'));
    await _tap(tester, 'Kirim pengajuan');
    expect(find.textContaining('harus berbeda'), findsOneWidget);
    expect(adapter.requests.where((r) => r.method == 'POST'), isEmpty);

    await _pickTime(tester, 'Jam selesai', ('00', '30'));
    expect(find.textContaining('2 jam 30 menit'), findsOneWidget);
    await _tap(tester, 'Kirim pengajuan');

    final sent =
        adapter.requests.singleWhere((r) => r.method == 'POST').data as Map;
    final today = DateTime.now();
    expect(
      DateTime.parse(sent['planned_start_at'] as String).toLocal(),
      DateTime(today.year, today.month, today.day, 22),
    );
    expect(
      DateTime.parse(sent['planned_end_at'] as String).toLocal(),
      DateTime(today.year, today.month, today.day + 1, 0, 30),
    );
    expect(sent['reason'], 'Tutup buku');
    expect(sent.keys, hasLength(3));
    expect(find.byType(EmployeeOvertimeFormScreen), findsNothing);
    expect(find.text('Pengajuan lembur terkirim.'), findsOneWidget);
  });

  testWidgets('a rejected submission explains the cause', (tester) async {
    final adapter = _Adapter()..createCode = 'OVERTIME_OVERLAP';
    await _open(tester, adapter);
    await _tap(tester, 'Ajukan lembur');
    await _fill(tester, start: ('17', '00'), end: ('19', '00'));
    await _tap(tester, 'Kirim pengajuan');
    expect(find.textContaining('bertabrakan'), findsOneWidget);
    adapter.createCode = 'OVERTIME_WORKFLOW_NOT_CONFIGURED';
    await _tap(tester, 'Kirim pengajuan');
    expect(find.textContaining('belum diatur'), findsOneWidget);
    expect(find.byType(EmployeeOvertimeFormScreen), findsOneWidget);
  });

  testWidgets('overtime screens fit a narrow screen with larger text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final adapter = _Adapter()..items = [_overtime('1', 'employee')];
    await _open(tester, adapter, textScale: 1.5);
    await _tap(tester, 'Ajukan lembur');
    await tester.ensureVisible(find.text('Kirim pengajuan'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}

EmployeeOvertimeRepository _repository(_Adapter adapter) =>
    EmployeeOvertimeRepository(Dio()..httpClientAdapter = adapter);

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
      home: EmployeeOvertimeScreen(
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

Future<void> _fill(
  WidgetTester tester, {
  required (String, String) start,
  required (String, String) end,
}) async {
  await _tap(tester, 'Tanggal mulai');
  await tester.tap(find.text('OK'));
  await tester.pumpAndSettle();
  await _pickTime(tester, 'Jam mulai', start);
  await _pickTime(tester, 'Jam selesai', end);
  await tester.enterText(find.byType(TextFormField), 'Tutup buku');
}

/// Beralih ke mode ketik pada pemilih jam lalu mengisi jam dan menit.
Future<void> _pickTime(
  WidgetTester tester,
  String label,
  (String, String) time,
) async {
  await _tap(tester, label);
  final dialog = find.byType(TimePickerDialog);
  await tester.tap(
    find.descendant(of: dialog, matching: find.byIcon(Icons.keyboard_outlined)),
  );
  await tester.pumpAndSettle();
  final fields = find.descendant(of: dialog, matching: find.byType(TextField));
  await tester.enterText(fields.at(0), time.$1);
  await tester.enterText(fields.at(1), time.$2);
  await tester.tap(find.text('OK'));
  await tester.pumpAndSettle();
}

Map<String, Object?> _overtime(
  String id,
  String source, [
  String status = 'pending',
]) => {
  'id': id,
  'source': source,
  'planned_start_at': '2027-01-04T10:00:00.000000Z',
  'planned_end_at': '2027-01-04T12:00:00.000000Z',
  'reason': 'Tutup buku',
  'status': status,
  'current_approval_step': status == 'pending' ? 1 : null,
  'approval_steps': [
    {
      'step_order': 1,
      'status': status,
      'decision_reason': null,
      'decided_at': null,
    },
  ],
};

class _Adapter implements HttpClientAdapter {
  final requests = <RequestOptions>[];
  List<Map<String, Object?>> items = [];
  String? createCode;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    if (options.path.endsWith('/cancel')) {
      return _json({'data': _overtime('1', 'employee', 'cancelled')});
    }
    if (options.method == 'POST') {
      if (createCode != null) {
        return _json({'message': 'Rejected', 'code': createCode}, 409);
      }
      items = [_overtime('1', 'employee')];
      return _json({'data': items.single}, 201);
    }
    return _json({
      'data': items,
      'meta': {
        'current_page': options.queryParameters['page'],
        'last_page': 1,
        'total': items.length,
      },
    });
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

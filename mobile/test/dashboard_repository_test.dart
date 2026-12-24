import 'dart:convert';

import 'package:absensi/core/network/api_interceptors.dart';
import 'package:absensi/core/storage/secure_storage.dart';
import 'package:absensi/features/dashboard/data/dashboard_repository.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _Storage extends SecureStorage {
  @override
  Future<String?> getToken() async => 'test-token';

  @override
  Future<String?> getTenantId() async => 'another-tenant';
}

class _Adapter implements HttpClientAdapter {
  final requests = <RequestOptions>[];
  bool invalid = false;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final Map<String, Object> data = switch (options.path) {
      '/reports/employees/active' => {'active': invalid ? 'bad' : 12},
      '/reports/attendance/daily' => {'records': 7},
      '/reports/leave' => {
        'counts': {'pending': 2},
      },
      '/reports/payslips' => {'published': 5},
      _ => throw StateError('Unexpected request: ${options.path}'),
    };
    return ResponseBody.fromString(
      jsonEncode({'data': data}),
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
  test('requests exact tenant and selected reporting periods', () async {
    final adapter = _Adapter();
    final dio = Dio()..httpClientAdapter = adapter;
    dio.interceptors.add(ApiInterceptors(_Storage()));
    final repository = DashboardRepository(dio);

    expect(await repository.activeEmployees('tenant-a'), 12);
    final report = await repository.report(
      'tenant-a',
      DateTimeRange(start: DateTime(2026, 1, 2), end: DateTime(2026, 2, 3)),
    );
    expect(report.recordedAttendance, 7);
    expect(report.pendingLeave, 2);
    expect(report.publishedPayslips, 5);
    expect(
      adapter.requests.every(
        (request) => request.headers['X-Tenant-ID'] == 'tenant-a',
      ),
      isTrue,
    );
    expect(adapter.requests[1].queryParameters, {'date': '2026-02-03'});
    expect(adapter.requests[2].queryParameters, {
      'from': '2026-01-02',
      'to': '2026-02-03',
    });
    expect(adapter.requests[3].queryParameters, {'month': '2026-02'});
  });

  test('rejects malformed report counts', () async {
    final adapter = _Adapter()..invalid = true;
    final dio = Dio()..httpClientAdapter = adapter;
    await expectLater(
      DashboardRepository(dio).activeEmployees('tenant-a'),
      throwsFormatException,
    );
  });
}

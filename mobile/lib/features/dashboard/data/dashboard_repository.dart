import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../auth/providers/auth_providers.dart';

final dashboardRepositoryProvider = Provider<DashboardRepository>((ref) {
  return DashboardRepository(ref.watch(apiClientProvider).dio);
});

class DashboardReport {
  final int recordedAttendance;
  final int pendingLeave;
  final int publishedPayslips;

  const DashboardReport({
    required this.recordedAttendance,
    required this.pendingLeave,
    required this.publishedPayslips,
  });
}

class DashboardRepository {
  final Dio _dio;

  DashboardRepository(this._dio);

  Future<int> activeEmployees(String tenantId) async {
    final data = await _get('/reports/employees/active', tenantId);
    return _count(data, 'active');
  }

  Future<DashboardReport> report(String tenantId, DateTimeRange range) async {
    final from = _date(range.start);
    final to = _date(range.end);
    final results = await Future.wait([
      _get('/reports/attendance/daily', tenantId, {'date': to}),
      _get('/reports/leave', tenantId, {'from': from, 'to': to}),
      _get('/reports/payslips', tenantId, {'month': to.substring(0, 7)}),
    ]);
    final counts = results[1]['counts'];
    if (counts is! Map<String, dynamic>) {
      throw const FormatException('Invalid leave report counts.');
    }
    return DashboardReport(
      recordedAttendance: _count(results[0], 'records'),
      pendingLeave: _count(counts, 'pending'),
      publishedPayslips: _count(results[2], 'published'),
    );
  }

  Future<Map<String, dynamic>> _get(
    String path,
    String tenantId, [
    Map<String, String>? query,
  ]) async {
    final response = await _dio.get<Object?>(
      path,
      queryParameters: query,
      options: Options(headers: {'X-Tenant-ID': tenantId}),
    );
    final body = response.data;
    if (body is! Map<String, dynamic> ||
        body['data'] is! Map<String, dynamic>) {
      throw const FormatException('Invalid report response.');
    }
    return body['data'] as Map<String, dynamic>;
  }

  int _count(Map<String, dynamic> data, String key) {
    final value = data[key];
    if (value is! int || value < 0) {
      throw FormatException('Invalid count: $key.');
    }
    return value;
  }

  String _date(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-'
      '${value.month.toString().padLeft(2, '0')}-'
      '${value.day.toString().padLeft(2, '0')}';
}

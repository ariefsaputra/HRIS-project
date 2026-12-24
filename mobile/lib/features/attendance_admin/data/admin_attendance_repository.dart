import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/providers/auth_providers.dart';

final adminAttendanceRepositoryProvider = Provider<AdminAttendanceRepository>(
  (ref) => AdminAttendanceRepository(ref.watch(apiClientProvider).dio),
);

class AdminAttendanceRecord {
  final String employeeName;
  final String employeeNumber;
  final String workDate;
  final String status;
  final String? arrivalStatus;

  const AdminAttendanceRecord({
    required this.employeeName,
    required this.employeeNumber,
    required this.workDate,
    required this.status,
    required this.arrivalStatus,
  });

  factory AdminAttendanceRecord.fromJson(Object? value) {
    if (value is! Map<String, dynamic> ||
        value['employee'] is! Map<String, dynamic> ||
        value['work_date'] is! String ||
        value['status'] is! String ||
        (value['arrival_status'] != null &&
            value['arrival_status'] is! String)) {
      throw const FormatException('Invalid attendance record.');
    }
    final employee = value['employee'] as Map<String, dynamic>;
    if (employee['name'] is! String || employee['employee_number'] is! String) {
      throw const FormatException('Invalid attendance employee.');
    }
    return AdminAttendanceRecord(
      employeeName: employee['name'] as String,
      employeeNumber: employee['employee_number'] as String,
      workDate: value['work_date'] as String,
      status: value['status'] as String,
      arrivalStatus: value['arrival_status'] as String?,
    );
  }
}

class AdminAttendancePage {
  final List<AdminAttendanceRecord> records;
  final int page;
  final int lastPage;
  final int total;

  const AdminAttendancePage({
    required this.records,
    required this.page,
    required this.lastPage,
    required this.total,
  });
}

class AdminAttendanceSummary {
  final int recorded;
  final int late;

  const AdminAttendanceSummary({required this.recorded, required this.late});
}

class AdminAttendanceRepository {
  final Dio _dio;

  AdminAttendanceRepository(this._dio);

  String _date(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  Future<AdminAttendanceSummary> summary({
    required String tenantId,
    required DateTime date,
  }) async {
    final response = await _dio.get<Object?>(
      '/reports/attendance/daily',
      queryParameters: {'date': _date(date)},
      options: Options(headers: {'X-Tenant-ID': tenantId}),
    );
    final body = response.data;
    if (body is! Map<String, dynamic> ||
        body['data'] is! Map<String, dynamic>) {
      throw const FormatException('Invalid attendance summary.');
    }
    final data = body['data'] as Map<String, dynamic>;
    final recorded = data['records'];
    final late = data['late'];
    if (recorded is! int || recorded < 0 || late is! int || late < 0) {
      throw const FormatException('Invalid attendance summary counts.');
    }
    return AdminAttendanceSummary(recorded: recorded, late: late);
  }

  Future<AdminAttendancePage> records({
    required String tenantId,
    required DateTime date,
    required int page,
  }) async {
    final formatted = _date(date);
    final response = await _dio.get<Object?>(
      '/attendance/records',
      queryParameters: {
        'from': formatted,
        'to': formatted,
        'page': page,
        'per_page': 20,
      },
      options: Options(headers: {'X-Tenant-ID': tenantId}),
    );
    final body = response.data;
    if (body is! Map<String, dynamic> ||
        body['data'] is! List ||
        body['meta'] is! Map<String, dynamic>) {
      throw const FormatException('Invalid attendance response.');
    }
    final meta = body['meta'] as Map<String, dynamic>;
    final current = meta['current_page'];
    final last = meta['last_page'];
    final total = meta['total'];
    if (current is! int ||
        current != page ||
        current < 1 ||
        last is! int ||
        last < 1 ||
        total is! int ||
        total < 0) {
      throw const FormatException('Invalid attendance pagination.');
    }
    return AdminAttendancePage(
      records: (body['data'] as List)
          .map(AdminAttendanceRecord.fromJson)
          .toList(growable: false),
      page: current,
      lastPage: last,
      total: total,
    );
  }
}

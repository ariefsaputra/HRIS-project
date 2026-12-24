import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/providers/auth_providers.dart';

final adminOvertimeRepositoryProvider = Provider<AdminOvertimeRepository>(
  (ref) => AdminOvertimeRepository(ref.watch(apiClientProvider).dio),
);

class AdminOvertimeRequest {
  final String employeeName;
  final String employeeNumber;
  final String plannedStart;
  final String plannedEnd;
  final String status;

  const AdminOvertimeRequest({
    required this.employeeName,
    required this.employeeNumber,
    required this.plannedStart,
    required this.plannedEnd,
    required this.status,
  });

  factory AdminOvertimeRequest.fromJson(Object? value) {
    if (value is! Map<String, dynamic> ||
        value['employee'] is! Map<String, dynamic> ||
        value['planned_start_at'] is! String ||
        value['planned_end_at'] is! String ||
        value['status'] is! String) {
      throw const FormatException('Invalid overtime request.');
    }
    final employee = value['employee'] as Map<String, dynamic>;
    if (employee['name'] is! String || employee['employee_number'] is! String) {
      throw const FormatException('Invalid overtime employee.');
    }
    return AdminOvertimeRequest(
      employeeName: employee['name'] as String,
      employeeNumber: employee['employee_number'] as String,
      plannedStart: value['planned_start_at'] as String,
      plannedEnd: value['planned_end_at'] as String,
      status: value['status'] as String,
    );
  }
}

class AdminOvertimePage {
  final List<AdminOvertimeRequest> requests;
  final int page;
  final int lastPage;
  final int total;

  const AdminOvertimePage({
    required this.requests,
    required this.page,
    required this.lastPage,
    required this.total,
  });
}

class AdminOvertimeRepository {
  final Dio _dio;

  AdminOvertimeRepository(this._dio);

  Future<AdminOvertimePage> list({
    required String tenantId,
    required int page,
  }) async {
    final response = await _dio.get<Object?>(
      '/overtime/requests',
      queryParameters: {'page': page, 'per_page': 20},
      options: Options(headers: {'X-Tenant-ID': tenantId}),
    );
    final body = response.data;
    if (body is! Map<String, dynamic> ||
        body['data'] is! List ||
        body['meta'] is! Map<String, dynamic>) {
      throw const FormatException('Invalid overtime response.');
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
      throw const FormatException('Invalid overtime pagination.');
    }
    return AdminOvertimePage(
      requests: (body['data'] as List)
          .map(AdminOvertimeRequest.fromJson)
          .toList(growable: false),
      page: current,
      lastPage: last,
      total: total,
    );
  }
}

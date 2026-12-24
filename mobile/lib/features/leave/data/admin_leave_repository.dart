import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/providers/auth_providers.dart';

final adminLeaveRepositoryProvider = Provider<AdminLeaveRepository>(
  (ref) => AdminLeaveRepository(ref.watch(apiClientProvider).dio),
);

class AdminLeaveRequest {
  final String employeeName;
  final String employeeNumber;
  final String type;
  final String startDate;
  final String endDate;
  final String status;

  const AdminLeaveRequest({
    required this.employeeName,
    required this.employeeNumber,
    required this.type,
    required this.startDate,
    required this.endDate,
    required this.status,
  });

  factory AdminLeaveRequest.fromJson(Object? value) {
    if (value is! Map<String, dynamic> ||
        value['employee'] is! Map<String, dynamic> ||
        value['leave_type'] is! Map<String, dynamic> ||
        value['start_date'] is! String ||
        value['end_date'] is! String ||
        value['status'] is! String) {
      throw const FormatException('Invalid leave request.');
    }
    final employee = value['employee'] as Map<String, dynamic>;
    final type = value['leave_type'] as Map<String, dynamic>;
    if (employee['name'] is! String ||
        employee['employee_number'] is! String ||
        type['name'] is! String) {
      throw const FormatException('Invalid leave request fields.');
    }
    return AdminLeaveRequest(
      employeeName: employee['name'] as String,
      employeeNumber: employee['employee_number'] as String,
      type: type['name'] as String,
      startDate: value['start_date'] as String,
      endDate: value['end_date'] as String,
      status: value['status'] as String,
    );
  }
}

class AdminLeavePage {
  final List<AdminLeaveRequest> requests;
  final int page;
  final int lastPage;
  final int total;

  const AdminLeavePage({
    required this.requests,
    required this.page,
    required this.lastPage,
    required this.total,
  });
}

class AdminLeaveRepository {
  final Dio _dio;

  AdminLeaveRepository(this._dio);

  Future<AdminLeavePage> list({
    required String tenantId,
    required int page,
  }) async {
    final response = await _dio.get<Object?>(
      '/leave/requests',
      queryParameters: {'page': page, 'per_page': 20},
      options: Options(headers: {'X-Tenant-ID': tenantId}),
    );
    final body = response.data;
    if (body is! Map<String, dynamic> ||
        body['data'] is! List ||
        body['meta'] is! Map<String, dynamic>) {
      throw const FormatException('Invalid leave response.');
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
      throw const FormatException('Invalid leave pagination.');
    }
    return AdminLeavePage(
      requests: (body['data'] as List)
          .map(AdminLeaveRequest.fromJson)
          .toList(growable: false),
      page: current,
      lastPage: last,
      total: total,
    );
  }
}

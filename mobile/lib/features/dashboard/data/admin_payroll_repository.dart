import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/providers/auth_providers.dart';

final adminPayrollRepositoryProvider = Provider<AdminPayrollRepository>(
  (ref) => AdminPayrollRepository(ref.watch(apiClientProvider).dio),
);

class AdminPayslip {
  final String employeeName;
  final String employeeNumber;
  final String period;
  final String status;
  final String currency;
  final String netAmount;

  const AdminPayslip({
    required this.employeeName,
    required this.employeeNumber,
    required this.period,
    required this.status,
    required this.currency,
    required this.netAmount,
  });

  factory AdminPayslip.fromJson(Object? value) {
    if (value is! Map<String, dynamic> ||
        value['employee'] is! Map<String, dynamic> ||
        value['period'] is! String ||
        value['status'] is! String ||
        value['currency'] is! String ||
        value['net_amount'] is! String) {
      throw const FormatException('Invalid payslip.');
    }
    final employee = value['employee'] as Map<String, dynamic>;
    if (employee['name'] is! String || employee['employee_number'] is! String) {
      throw const FormatException('Invalid payslip employee.');
    }
    return AdminPayslip(
      employeeName: employee['name'] as String,
      employeeNumber: employee['employee_number'] as String,
      period: value['period'] as String,
      status: value['status'] as String,
      currency: value['currency'] as String,
      netAmount: value['net_amount'] as String,
    );
  }
}

class AdminPayslipPage {
  final List<AdminPayslip> payslips;
  final int page;
  final int lastPage;
  final int total;

  const AdminPayslipPage({
    required this.payslips,
    required this.page,
    required this.lastPage,
    required this.total,
  });
}

class AdminPayrollRepository {
  final Dio _dio;

  AdminPayrollRepository(this._dio);

  Future<AdminPayslipPage> list({
    required String tenantId,
    required int page,
  }) async {
    final response = await _dio.get<Object?>(
      '/payroll/payslips',
      queryParameters: {'page': page, 'per_page': 20},
      options: Options(headers: {'X-Tenant-ID': tenantId}),
    );
    final body = response.data;
    if (body is! Map<String, dynamic> ||
        body['data'] is! List ||
        body['meta'] is! Map<String, dynamic>) {
      throw const FormatException('Invalid payslip response.');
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
      throw const FormatException('Invalid payslip pagination.');
    }
    return AdminPayslipPage(
      payslips: (body['data'] as List)
          .map(AdminPayslip.fromJson)
          .toList(growable: false),
      page: current,
      lastPage: last,
      total: total,
    );
  }
}

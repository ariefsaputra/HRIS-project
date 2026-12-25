import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/private_file_link.dart';
import '../../auth/providers/auth_providers.dart';

final employeePayslipRepositoryProvider = Provider<EmployeePayslipRepository>(
  (ref) => EmployeePayslipRepository(ref.watch(apiClientProvider).dio),
);

typedef PayslipLine = ({String name, String amount});

class EmployeePayslip {
  final String id;
  final DateTime period;
  final int paidWorkdays;
  final int totalWorkdays;
  final String baseAmount;
  final String overtimeAmount;
  final String grossAmount;
  final String deductionAmount;
  final String netAmount;
  final List<PayslipLine> allowances;
  final List<PayslipLine> deductions;

  const EmployeePayslip({
    required this.id,
    required this.period,
    required this.paidWorkdays,
    required this.totalWorkdays,
    required this.baseAmount,
    required this.overtimeAmount,
    required this.grossAmount,
    required this.deductionAmount,
    required this.netAmount,
    required this.allowances,
    required this.deductions,
  });

  factory EmployeePayslip.fromJson(Object? value) {
    if (value is! Map<String, dynamic> ||
        value['id'] is! String ||
        value['period'] is! String ||
        value['paid_workdays'] is! int ||
        value['total_workdays'] is! int) {
      throw const FormatException('Invalid payslip.');
    }
    String amount(String key) => switch (value[key]) {
      final String amount => amount,
      _ => throw FormatException('Invalid payslip amount.', key),
    };
    return EmployeePayslip(
      id: value['id'] as String,
      period: DateTime.parse('${value['period']}-01'),
      paidWorkdays: value['paid_workdays'] as int,
      totalWorkdays: value['total_workdays'] as int,
      baseAmount: amount('base_amount'),
      overtimeAmount: amount('overtime_amount'),
      grossAmount: amount('gross_amount'),
      deductionAmount: amount('deduction_amount'),
      netAmount: amount('net_amount'),
      allowances: _lines(value['allowances']),
      deductions: [
        ..._lines(value['deductions']),
        ..._lines(value['statutory_deductions']),
      ],
    );
  }

  static List<PayslipLine> _lines(Object? value) {
    if (value is! List) throw const FormatException('Invalid payslip lines.');
    return value
        .map((line) {
          if (line is! Map<String, dynamic> ||
              line['name'] is! String ||
              line['amount'] is! String) {
            throw const FormatException('Invalid payslip line.');
          }
          return (
            name: line['name'] as String,
            amount: line['amount'] as String,
          );
        })
        .toList(growable: false);
  }
}

class EmployeePayslipPage {
  final List<EmployeePayslip> payslips;
  final int page;
  final int lastPage;

  const EmployeePayslipPage({
    required this.payslips,
    required this.page,
    required this.lastPage,
  });
}

class EmployeePayslipRepository {
  final Dio _dio;

  EmployeePayslipRepository(this._dio);

  Future<EmployeePayslipPage> list(String tenantId, int page) async {
    final response = await _dio.get<Object?>(
      '/payroll/me/payslips',
      queryParameters: {'page': page, 'per_page': 12},
      options: Options(headers: {'X-Tenant-ID': tenantId}),
    );
    final body = response.data;
    final meta = body is Map<String, dynamic> ? body['meta'] : null;
    if (body is! Map<String, dynamic> ||
        body['data'] is! List ||
        meta is! Map<String, dynamic> ||
        meta['current_page'] != page ||
        meta['last_page'] is! int) {
      throw const FormatException('Invalid payslip list.');
    }
    return EmployeePayslipPage(
      payslips: (body['data'] as List)
          .map(EmployeePayslip.fromJson)
          .toList(growable: false),
      page: page,
      lastPage: meta['last_page'] as int,
    );
  }

  Future<Uri> pdfLink(String tenantId, String payslipId) =>
      createPrivateFileLink(
        _dio,
        '/payroll/me/payslips/$payslipId/link',
        tenantId,
      );
}

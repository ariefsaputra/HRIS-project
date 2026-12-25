import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/report_period.dart';
import '../../../core/widgets/self_service_request_list.dart';
import '../../auth/providers/auth_providers.dart';

final employeeLeaveRepositoryProvider = Provider<EmployeeLeaveRepository>(
  (ref) => EmployeeLeaveRepository(ref.watch(apiClientProvider).dio),
);

class EmployeeLeaveType {
  final String id;
  final String name;
  final bool tracksBalance;

  const EmployeeLeaveType({
    required this.id,
    required this.name,
    required this.tracksBalance,
  });

  factory EmployeeLeaveType.fromJson(Object? value) {
    if (value is! Map<String, dynamic> ||
        value['id'] is! String ||
        value['name'] is! String ||
        value['tracks_balance'] is! bool) {
      throw const FormatException('Invalid leave type.');
    }
    return EmployeeLeaveType(
      id: value['id'] as String,
      name: value['name'] as String,
      tracksBalance: value['tracks_balance'] as bool,
    );
  }
}

class EmployeeLeaveBalance {
  final String leaveTypeId;
  final int year;
  final int availableDays;

  const EmployeeLeaveBalance({
    required this.leaveTypeId,
    required this.year,
    required this.availableDays,
  });

  factory EmployeeLeaveBalance.fromJson(Object? value) {
    if (value is! Map<String, dynamic> ||
        value['leave_type_id'] is! String ||
        value['year'] is! int ||
        value['available_days'] is! int) {
      throw const FormatException('Invalid leave balance.');
    }
    return EmployeeLeaveBalance(
      leaveTypeId: value['leave_type_id'] as String,
      year: value['year'] as int,
      availableDays: value['available_days'] as int,
    );
  }
}

class EmployeeLeaveOptions {
  final List<EmployeeLeaveType> types;
  final List<EmployeeLeaveBalance> balances;

  const EmployeeLeaveOptions({required this.types, required this.balances});

  int? availableDays(String leaveTypeId, int year) {
    for (final balance in balances) {
      if (balance.leaveTypeId == leaveTypeId && balance.year == year) {
        return balance.availableDays;
      }
    }
    return null;
  }
}

/// Jumlah hari kalender termasuk hari pertama dan terakhir.
int leaveCalendarDays(DateTime start, DateTime end) =>
    DateTime.utc(
      end.year,
      end.month,
      end.day,
    ).difference(DateTime.utc(start.year, start.month, start.day)).inDays +
    1;

class EmployeeLeaveRepository {
  final Dio _dio;

  EmployeeLeaveRepository(this._dio);

  Future<EmployeeLeaveOptions> options(String tenantId) async {
    final results = await Future.wait([
      _all('/leave/me/types', tenantId),
      _all('/leave/me/balances', tenantId),
    ]);
    return EmployeeLeaveOptions(
      types: results[0].map(EmployeeLeaveType.fromJson).toList(growable: false),
      balances: results[1]
          .map(EmployeeLeaveBalance.fromJson)
          .toList(growable: false),
    );
  }

  /// Hari kerja yang akan memotong saldo menurut jadwal dan hari libur.
  Future<int> chargedDays({
    required String tenantId,
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    final response = await _dio.get<Object?>(
      '/leave/me/day-count',
      queryParameters: {
        'start_date': _apiDate(startDate),
        'end_date': _apiDate(endDate),
      },
      options: _tenant(tenantId),
    );
    final body = response.data;
    final data = body is Map<String, dynamic> ? body['data'] : null;
    if (data is! Map<String, dynamic> || data['charged_days'] is! int) {
      throw const FormatException('Invalid leave day count.');
    }
    return data['charged_days'] as int;
  }

  Future<SelfServiceRequestPage> list({
    required String tenantId,
    required int page,
  }) async {
    final response = await _dio.get<Object?>(
      '/leave/me/requests',
      queryParameters: {'page': page, 'per_page': 20},
      options: _tenant(tenantId),
    );
    return SelfServiceRequestPage.fromJson(response.data, page, _parseRequest);
  }

  Future<void> create({
    required String tenantId,
    required String leaveTypeId,
    required DateTime startDate,
    required DateTime endDate,
    required String reason,
  }) async {
    final response = await _dio.post<Object?>(
      '/leave/me/requests',
      data: {
        'leave_type_id': leaveTypeId,
        'start_date': _apiDate(startDate),
        'end_date': _apiDate(endDate),
        'reason': reason,
      },
      options: _tenant(tenantId),
    );
    final body = response.data;
    if (response.statusCode != 201 || body is! Map<String, dynamic>) {
      throw const FormatException('Invalid leave submission response.');
    }
    _parseRequest(body['data']);
  }

  Future<void> cancel({required String tenantId, required String id}) async {
    final response = await _dio.post<Object?>(
      '/leave/me/requests/$id/cancel',
      options: _tenant(tenantId),
    );
    final body = response.data;
    final data = body is Map<String, dynamic> ? body['data'] : null;
    if (data is! Map<String, dynamic> || data['status'] != 'cancelled') {
      throw const FormatException('Invalid leave cancellation response.');
    }
  }

  Future<List<Object?>> _all(String path, String tenantId) async {
    final items = <Object?>[];
    var page = 1;
    var lastPage = 1;
    do {
      final response = await _dio.get<Object?>(
        path,
        queryParameters: {'page': page, 'per_page': 100},
        options: _tenant(tenantId),
      );
      final body = response.data;
      final meta = body is Map<String, dynamic> ? body['meta'] : null;
      if (body is! Map<String, dynamic> ||
          body['data'] is! List ||
          meta is! Map<String, dynamic> ||
          meta['last_page'] is! int) {
        throw const FormatException('Invalid leave options.');
      }
      items.addAll(body['data'] as List);
      lastPage = meta['last_page'] as int;
      page++;
    } while (page <= lastPage);
    return items;
  }

  static SelfServiceRequest _parseRequest(Object? value) {
    if (value is! Map<String, dynamic> ||
        value['id'] is! String ||
        value['leave_type'] is! Map<String, dynamic> ||
        value['start_date'] is! String ||
        value['end_date'] is! String ||
        value['reason'] is! String ||
        value['status'] is! String) {
      throw const FormatException('Invalid leave request.');
    }
    final type = (value['leave_type'] as Map<String, dynamic>)['name'];
    if (type is! String) {
      throw const FormatException('Invalid leave request type.');
    }
    final start = DateTime.parse(value['start_date'] as String);
    final end = DateTime.parse(value['end_date'] as String);
    final steps = readApprovalSteps(value);
    return SelfServiceRequest(
      id: value['id'] as String,
      title: type,
      period:
          '${start == end ? formatReportDate(start) : '${formatReportDate(start)} – ${formatReportDate(end)}'}'
          ' · ${leaveCalendarDays(start, end)} hari kalender',
      reason: value['reason'] as String,
      status: value['status'] as String,
      currentStep: steps.current,
      stepCount: steps.count,
      rejectionReason: steps.rejection,
      canCancel: value['status'] == 'pending',
    );
  }

  static Options _tenant(String tenantId) =>
      Options(headers: {'X-Tenant-ID': tenantId});

  static String _apiDate(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}

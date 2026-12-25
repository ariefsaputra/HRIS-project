import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/report_period.dart';
import '../../../core/widgets/self_service_request_list.dart';
import '../../auth/providers/auth_providers.dart';

final employeeOvertimeRepositoryProvider = Provider<EmployeeOvertimeRepository>(
  (ref) => EmployeeOvertimeRepository(ref.watch(apiClientProvider).dio),
);

/// Waktu lokal beserta selisih UTC, misalnya `2027-01-04T17:00:00+07:00`.
String overtimeApiTimestamp(DateTime value) {
  String two(int number) => number.toString().padLeft(2, '0');
  final offset = value.timeZoneOffset;
  final minutes = offset.inMinutes.abs();
  return '${value.year.toString().padLeft(4, '0')}-${two(value.month)}-'
      '${two(value.day)}T${two(value.hour)}:${two(value.minute)}:00'
      '${offset.isNegative ? '-' : '+'}${two(minutes ~/ 60)}:'
      '${two(minutes % 60)}';
}

String formatOvertimePeriod(DateTime start, DateTime end) {
  String time(DateTime value) =>
      '${value.hour.toString().padLeft(2, '0')}.'
      '${value.minute.toString().padLeft(2, '0')}';
  final startDate = formatReportDate(start);
  final endDate = formatReportDate(end);
  return startDate == endDate
      ? '$startDate, ${time(start)}–${time(end)}'
      : '$startDate, ${time(start)} – $endDate, ${time(end)}';
}

String formatOvertimeDuration(Duration duration) {
  final hours = duration.inHours;
  final minutes = duration.inMinutes % 60;
  return [
    if (hours > 0) '$hours jam',
    if (minutes > 0) '$minutes menit',
  ].join(' ');
}

class EmployeeOvertimeRepository {
  final Dio _dio;

  EmployeeOvertimeRepository(this._dio);

  Future<SelfServiceRequestPage> list({
    required String tenantId,
    required int page,
  }) async {
    final response = await _dio.get<Object?>(
      '/overtime/me/requests',
      queryParameters: {'page': page, 'per_page': 20},
      options: _tenant(tenantId),
    );
    return SelfServiceRequestPage.fromJson(response.data, page, _parseRequest);
  }

  Future<void> create({
    required String tenantId,
    required DateTime start,
    required DateTime end,
    required String reason,
  }) async {
    final response = await _dio.post<Object?>(
      '/overtime/me/requests',
      data: {
        'planned_start_at': overtimeApiTimestamp(start),
        'planned_end_at': overtimeApiTimestamp(end),
        'reason': reason,
      },
      options: _tenant(tenantId),
    );
    final body = response.data;
    if (response.statusCode != 201 || body is! Map<String, dynamic>) {
      throw const FormatException('Invalid overtime submission response.');
    }
    _parseRequest(body['data']);
  }

  Future<void> cancel({required String tenantId, required String id}) async {
    final response = await _dio.post<Object?>(
      '/overtime/me/requests/$id/cancel',
      options: _tenant(tenantId),
    );
    final body = response.data;
    final data = body is Map<String, dynamic> ? body['data'] : null;
    if (data is! Map<String, dynamic> || data['status'] != 'cancelled') {
      throw const FormatException('Invalid overtime cancellation response.');
    }
  }

  static SelfServiceRequest _parseRequest(Object? value) {
    if (value is! Map<String, dynamic> ||
        value['id'] is! String ||
        value['source'] is! String ||
        value['planned_start_at'] is! String ||
        value['planned_end_at'] is! String ||
        value['reason'] is! String ||
        value['status'] is! String) {
      throw const FormatException('Invalid overtime request.');
    }
    final start = DateTime.parse(value['planned_start_at'] as String).toLocal();
    final end = DateTime.parse(value['planned_end_at'] as String).toLocal();
    final steps = readApprovalSteps(value);
    final ownRequest = value['source'] == 'employee';
    return SelfServiceRequest(
      id: value['id'] as String,
      title: ownRequest ? 'Lembur' : 'Lembur ditugaskan perusahaan',
      period:
          '${formatOvertimePeriod(start, end)}'
          ' · ${formatOvertimeDuration(end.difference(start))}',
      reason: value['reason'] as String,
      status: value['status'] as String,
      currentStep: steps.current,
      stepCount: steps.count,
      rejectionReason: steps.rejection,
      canCancel: ownRequest && value['status'] == 'pending',
    );
  }

  static Options _tenant(String tenantId) =>
      Options(headers: {'X-Tenant-ID': tenantId});
}

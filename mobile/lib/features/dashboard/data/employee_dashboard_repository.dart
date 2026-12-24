import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/providers/auth_providers.dart';

final employeeDashboardRepositoryProvider =
    Provider<EmployeeDashboardRepository>(
      (ref) => EmployeeDashboardRepository(ref.watch(apiClientProvider).dio),
    );

class EmployeeAttendanceToday {
  final String? workDate;
  final String? timezone;
  final String? shiftName;
  final String? locationName;
  final String? clockedInAt;
  final String? clockedOutAt;
  final String? occurrenceStatus;
  final bool canClockIn;
  final bool canClockOut;
  final String? reason;

  const EmployeeAttendanceToday({
    required this.workDate,
    required this.timezone,
    required this.shiftName,
    required this.locationName,
    required this.clockedInAt,
    required this.clockedOutAt,
    required this.occurrenceStatus,
    required this.canClockIn,
    required this.canClockOut,
    required this.reason,
  });

  factory EmployeeAttendanceToday.fromJson(Map<String, dynamic> json) {
    String? nullableString(Map<String, dynamic> source, String key) {
      if (!source.containsKey(key) ||
          (source[key] != null && source[key] is! String)) {
        throw FormatException('Invalid attendance field: $key.');
      }
      return source[key] as String?;
    }

    final occurrence = json['occurrence'];
    if (!json.containsKey('occurrence') ||
        (occurrence != null && occurrence is! Map<String, dynamic>) ||
        json['can_clock_in'] is! bool ||
        json['can_clock_out'] is! bool) {
      throw const FormatException('Invalid attendance today response.');
    }

    String? shiftName;
    String? locationName;
    String? clockedInAt;
    String? clockedOutAt;
    String? occurrenceStatus;
    if (occurrence is Map<String, dynamic>) {
      final shift = occurrence['shift'];
      if (shift is! Map<String, dynamic>) {
        throw const FormatException('Invalid attendance shift.');
      }
      shiftName = nullableString(shift, 'name');
      final location = occurrence['work_location'];
      if (location is! Map<String, dynamic>) {
        throw const FormatException('Invalid attendance location.');
      }
      locationName = nullableString(location, 'name');
      clockedInAt = nullableString(occurrence, 'clocked_in_at');
      clockedOutAt = nullableString(occurrence, 'clocked_out_at');
      occurrenceStatus = nullableString(occurrence, 'status');
      if (occurrenceStatus == null) {
        throw const FormatException('Invalid attendance status.');
      }
    }

    return EmployeeAttendanceToday(
      workDate: nullableString(json, 'candidate_work_date'),
      timezone: nullableString(json, 'timezone'),
      shiftName: shiftName,
      locationName: locationName,
      clockedInAt: clockedInAt,
      clockedOutAt: clockedOutAt,
      occurrenceStatus: occurrenceStatus,
      canClockIn: json['can_clock_in'] as bool,
      canClockOut: json['can_clock_out'] as bool,
      reason: nullableString(json, 'reason'),
    );
  }
}

class EmployeeDashboardRepository {
  final Dio _dio;

  EmployeeDashboardRepository(this._dio);

  Future<EmployeeAttendanceToday> today(String tenantId) async {
    final response = await _dio.get<Object?>(
      '/attendance/me/today',
      options: Options(headers: {'X-Tenant-ID': tenantId}),
    );
    final body = response.data;
    if (body is! Map<String, dynamic> ||
        body['data'] is! Map<String, dynamic>) {
      throw const FormatException('Invalid attendance today response.');
    }
    return EmployeeAttendanceToday.fromJson(
      body['data'] as Map<String, dynamic>,
    );
  }
}

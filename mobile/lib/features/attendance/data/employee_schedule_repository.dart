import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/providers/auth_providers.dart';

final employeeScheduleRepositoryProvider = Provider<EmployeeScheduleRepository>(
  (ref) => EmployeeScheduleRepository(ref.watch(apiClientProvider).dio),
);

class EmployeeScheduleDay {
  final DateTime date;

  /// `working`, `day_off`, atau `unscheduled`.
  final String status;
  final String? timezone;
  final String? location;
  final String? shiftName;

  /// Kosong untuk shift fleksibel, yang tidak punya jam tetap.
  final DateTime? start;
  final DateTime? end;
  final int? requiredMinutes;

  const EmployeeScheduleDay({
    required this.date,
    required this.status,
    this.timezone,
    this.location,
    this.shiftName,
    this.start,
    this.end,
    this.requiredMinutes,
  });

  factory EmployeeScheduleDay.fromJson(Object? json) {
    if (json is! Map<String, dynamic> ||
        json['work_date'] is! String ||
        !const ['working', 'day_off', 'unscheduled'].contains(json['status']) ||
        (json['status'] == 'working' &&
            json['shift'] is! Map<String, dynamic>)) {
      throw const FormatException('Invalid schedule day.');
    }
    final shift = json['shift'] as Map<String, dynamic>?;
    DateTime? time(String key) => shift?[key] == null
        ? null
        : DateTime.parse(shift![key] as String).toLocal();
    return EmployeeScheduleDay(
      date: DateTime.parse(json['work_date'] as String),
      status: json['status'] as String,
      timezone: json['timezone'] as String?,
      location: json['work_location'] as String?,
      shiftName: shift?['name'] as String?,
      start: time('start_at'),
      end: time('end_at'),
      requiredMinutes: shift?['required_work_minutes'] as int?,
    );
  }
}

class EmployeeScheduleRepository {
  final Dio _dio;

  EmployeeScheduleRepository(this._dio);

  /// Tanpa [from], server memulai dari hari ini di zona waktu perusahaan.
  Future<List<EmployeeScheduleDay>> days(
    String tenantId, {
    DateTime? from,
  }) async {
    final response = await _dio.get<Object?>(
      '/attendance/me/schedule',
      queryParameters: {
        if (from != null) 'from': from.toIso8601String().substring(0, 10),
      },
      options: Options(headers: {'X-Tenant-ID': tenantId}),
    );
    final body = response.data;
    if (body is! Map<String, dynamic> ||
        body['data'] is! List ||
        (body['data'] as List).isEmpty) {
      throw const FormatException('Invalid schedule response.');
    }
    return (body['data'] as List)
        .map(EmployeeScheduleDay.fromJson)
        .toList(growable: false);
  }
}

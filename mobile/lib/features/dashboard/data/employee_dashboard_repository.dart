import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/location/device_location_service.dart';
import '../../auth/providers/auth_providers.dart';

final employeeDashboardRepositoryProvider =
    Provider<EmployeeDashboardRepository>(
      (ref) => EmployeeDashboardRepository(ref.watch(apiClientProvider).dio),
    );

/// Area absensi yang berlaku saat ini. Hanya untuk ditampilkan; server tetap
/// memeriksa setiap lokasi yang dikirim.
class AttendanceGeofence {
  final String? name;
  final GeoPoint center;
  final double radiusMeters;
  final double maxAccuracyMeters;

  const AttendanceGeofence({
    this.name,
    required this.center,
    required this.radiusMeters,
    required this.maxAccuracyMeters,
  });

  static AttendanceGeofence? fromJson(Object? value) {
    // Server lama belum mengirim area; absensi tetap berjalan tanpa pratinjau.
    if (value == null) return null;
    if (value is! Map<String, dynamic> ||
        value['latitude'] is! num ||
        value['longitude'] is! num ||
        value['radius_meters'] is! num ||
        value['max_accuracy_meters'] is! num) {
      throw const FormatException('Invalid attendance geofence.');
    }
    final center = GeoPoint(
      (value['latitude'] as num).toDouble(),
      (value['longitude'] as num).toDouble(),
    );
    final radius = (value['radius_meters'] as num).toDouble();
    if (!validCoordinates(center.latitude, center.longitude) || radius <= 0) {
      throw const FormatException('Invalid attendance geofence.');
    }
    final name = value['name'];
    return AttendanceGeofence(
      name: name is String ? name : null,
      center: center,
      radiusMeters: radius,
      maxAccuracyMeters: (value['max_accuracy_meters'] as num).toDouble(),
    );
  }

  /// Semua area yang berlaku. Server lama hanya mengirim satu di `geofence`.
  static List<AttendanceGeofence> listFromJson(Map<String, dynamic> json) {
    final values = json['geofences'] ?? [json['geofence']];
    if (values is! List) {
      throw const FormatException('Invalid attendance geofences.');
    }
    return [for (final value in values) ?fromJson(value)];
  }

  double distanceTo(GeoPoint point) => distanceMeters(center, point);

  bool contains(GeoPoint point) => distanceTo(point) <= radiusMeters;
}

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

  /// Syarat yang tidak terpenuhi di balik [reason]; null dari server lama.
  final String? reasonDetail;
  final DateTime? clockInOpensAt;
  final DateTime? clockInClosesAt;

  /// Mulai waktu ini absensi pulang tidak dihitung lebih awal. Null bila belum
  /// bisa absensi pulang atau server lama belum mengirimnya.
  final DateTime? clockOutOnTimeFrom;

  /// Lokasi utama dan lokasi tambahan yang menerima absensi saat ini.
  final List<AttendanceGeofence> geofences;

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
    this.reasonDetail,
    this.clockInOpensAt,
    this.clockInClosesAt,
    this.clockOutOnTimeFrom,
    this.geofences = const [],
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

    // Server lama belum mengirim waktu ini.
    DateTime? optionalInstant(String key) {
      final value = json[key];
      final parsed = value is String ? DateTime.tryParse(value) : null;
      if (value != null && parsed == null) {
        throw FormatException('Invalid attendance time: $key.');
      }
      return parsed;
    }

    final detail = json['reason_detail'];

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
      reasonDetail: detail is String ? detail : null,
      clockInOpensAt: optionalInstant('clock_in_opens_at'),
      clockInClosesAt: optionalInstant('clock_in_closes_at'),
      clockOutOnTimeFrom: optionalInstant('clock_out_on_time_from'),
      geofences: AttendanceGeofence.listFromJson(json),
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

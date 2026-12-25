import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/providers/auth_providers.dart';

final adminAttendanceConfigurationRepositoryProvider =
    Provider<AdminAttendanceConfigurationRepository>(
      (ref) => AdminAttendanceConfigurationRepository(
        ref.watch(apiClientProvider).dio,
      ),
    );

class AttendanceConfigurationDay {
  final int dayOfWeek;
  final bool isWorkingDay;
  final String? shiftId;

  const AttendanceConfigurationDay({
    required this.dayOfWeek,
    required this.isWorkingDay,
    required this.shiftId,
  });

  factory AttendanceConfigurationDay.fromJson(Object? value) {
    if (value is! Map<String, dynamic> ||
        value['day_of_week'] is! int ||
        value['is_working_day'] is! bool ||
        (value['shift_id'] != null && value['shift_id'] is! String)) {
      throw const FormatException('Jadwal absensi tidak valid.');
    }
    return AttendanceConfigurationDay(
      dayOfWeek: value['day_of_week'] as int,
      isWorkingDay: value['is_working_day'] as bool,
      shiftId: value['shift_id'] as String?,
    );
  }
}

class AttendanceConfigurationLocation {
  final String id;
  final String code;
  final String name;
  final String? address;
  final double latitude;
  final double longitude;
  final int geofenceRadiusMeters;
  final String? timezone;

  const AttendanceConfigurationLocation({
    required this.id,
    required this.code,
    required this.name,
    required this.address,
    required this.latitude,
    required this.longitude,
    required this.geofenceRadiusMeters,
    required this.timezone,
  });

  factory AttendanceConfigurationLocation.fromJson(
    Object? value, {
    required String? timezone,
  }) {
    if (value is! Map<String, dynamic> ||
        value['id'] is! String ||
        value['code'] is! String ||
        value['name'] is! String ||
        (value['address'] != null && value['address'] is! String) ||
        value['latitude'] is! num ||
        value['longitude'] is! num ||
        value['geofence_radius_meters'] is! int ||
        value['is_active'] is! bool ||
        value['is_active'] != true ||
        (timezone != null && timezone.isEmpty)) {
      throw const FormatException('Lokasi absensi tidak valid.');
    }
    return AttendanceConfigurationLocation(
      id: value['id'] as String,
      code: value['code'] as String,
      name: value['name'] as String,
      address: value['address'] as String?,
      latitude: (value['latitude'] as num).toDouble(),
      longitude: (value['longitude'] as num).toDouble(),
      geofenceRadiusMeters: value['geofence_radius_meters'] as int,
      timezone: timezone,
    );
  }
}

class AttendanceConfigurationShift {
  final String id;
  final String name;
  final String kind;
  final String? startTime;
  final String? endTime;
  final int lateGraceMinutes;
  final int earlyDepartureGraceMinutes;

  const AttendanceConfigurationShift({
    required this.id,
    required this.name,
    required this.kind,
    required this.startTime,
    required this.endTime,
    required this.lateGraceMinutes,
    required this.earlyDepartureGraceMinutes,
  });

  factory AttendanceConfigurationShift.fromJson(Object? value) {
    if (value is! Map<String, dynamic> ||
        value['id'] is! String ||
        value['name'] is! String ||
        value['kind'] is! String ||
        (value['start_time'] != null && value['start_time'] is! String) ||
        (value['end_time'] != null && value['end_time'] is! String) ||
        value['late_grace_minutes'] is! int ||
        value['early_departure_grace_minutes'] is! int ||
        value['is_active'] is! bool ||
        value['is_active'] != true) {
      throw const FormatException('Shift absensi tidak valid.');
    }
    return AttendanceConfigurationShift(
      id: value['id'] as String,
      name: value['name'] as String,
      kind: value['kind'] as String,
      startTime: value['start_time'] as String?,
      endTime: value['end_time'] as String?,
      lateGraceMinutes: value['late_grace_minutes'] as int,
      earlyDepartureGraceMinutes: value['early_departure_grace_minutes'] as int,
    );
  }
}

class AttendanceConfigurationSchedule {
  final String id;
  final String code;
  final String name;
  final List<AttendanceConfigurationDay> days;

  const AttendanceConfigurationSchedule({
    required this.id,
    required this.code,
    required this.name,
    required this.days,
  });

  factory AttendanceConfigurationSchedule.fromJson(Object? value) {
    if (value is! Map<String, dynamic> ||
        value['id'] is! String ||
        value['code'] is! String ||
        value['name'] is! String ||
        value['is_active'] is! bool ||
        value['is_active'] != true ||
        value['days'] is! List) {
      throw const FormatException('Jadwal kerja tidak valid.');
    }
    final days = (value['days'] as List)
        .map(AttendanceConfigurationDay.fromJson)
        .toList(growable: false);
    if (days.length != 7 ||
        days.map((day) => day.dayOfWeek).toSet().length != 7 ||
        days.any(
          (day) =>
              day.dayOfWeek < 1 ||
              day.dayOfWeek > 7 ||
              day.isWorkingDay != (day.shiftId != null),
        )) {
      throw const FormatException(
        'Jadwal kerja harus memuat tujuh hari valid.',
      );
    }
    return AttendanceConfigurationSchedule(
      id: value['id'] as String,
      code: value['code'] as String,
      name: value['name'] as String,
      days: days,
    );
  }
}

class AttendanceDefaultVersion {
  final String id;
  final String effectiveFrom;
  final String companyTimezone;
  final AttendanceConfigurationLocation location;
  final AttendanceConfigurationSchedule schedule;

  const AttendanceDefaultVersion({
    required this.id,
    required this.effectiveFrom,
    required this.companyTimezone,
    required this.location,
    required this.schedule,
  });

  factory AttendanceDefaultVersion.fromJson(Object? value) {
    if (value is! Map<String, dynamic> ||
        value['id'] is! String ||
        value['effective_from'] is! String ||
        value['company_timezone'] is! String) {
      throw const FormatException('Konfigurasi default absensi tidak valid.');
    }
    return AttendanceDefaultVersion(
      id: value['id'] as String,
      effectiveFrom: value['effective_from'] as String,
      companyTimezone: value['company_timezone'] as String,
      location: AttendanceConfigurationLocation.fromJson(
        value['work_location'],
        timezone: value['company_timezone'] as String,
      ),
      schedule: AttendanceConfigurationSchedule.fromJson(
        value['work_schedule'],
      ),
    );
  }
}

class AdminAttendanceConfiguration {
  final AttendanceDefaultVersion? active;
  final AttendanceDefaultVersion? upcoming;
  final String? nextEffectiveFrom;
  final List<AttendanceConfigurationLocation> locations;
  final List<AttendanceConfigurationLocation> locationsWithoutTimezone;
  final List<AttendanceConfigurationSchedule> schedules;
  final List<AttendanceConfigurationShift> shifts;

  const AdminAttendanceConfiguration({
    required this.active,
    required this.upcoming,
    required this.nextEffectiveFrom,
    required this.locations,
    required this.locationsWithoutTimezone,
    required this.schedules,
    required this.shifts,
  });
}

class AdminAttendanceConfigurationRepository {
  final Dio _dio;

  AdminAttendanceConfigurationRepository(this._dio);

  Future<AdminAttendanceConfiguration> read(String tenantId) async {
    final options = Options(headers: {'X-Tenant-ID': tenantId});
    final results = await Future.wait<Object?>([
      _dio.get<Object?>('/attendance/default-configurations', options: options),
      _listAll('/work-locations', options),
      _listAll('/attendance/schedules', options),
      _listAll('/attendance/shifts', options),
    ]);

    final defaults = _mapData(
      (results[0] as Response<Object?>).data,
      'Konfigurasi default absensi',
    );
    final active = _optionalVersion(defaults['active']);
    final upcoming = _optionalVersion(defaults['upcoming']);
    final nextEffectiveFrom = defaults['next_effective_from'];
    if (nextEffectiveFrom != null && nextEffectiveFrom is! String) {
      throw const FormatException(
        'Tanggal konfigurasi berikutnya tidak valid.',
      );
    }

    final locationData = results[1] as List<Object?>;
    final locations = await Future.wait(
      locationData.map((value) => _loadLocation(value, options)),
    );
    final allSchedules = (results[2] as List<Object?>)
        .map(AttendanceConfigurationSchedule.fromJson)
        .toList(growable: false);
    final shifts = (results[3] as List<Object?>)
        .map(AttendanceConfigurationShift.fromJson)
        .toList(growable: false);
    final activeShiftIds = shifts.map((shift) => shift.id).toSet();
    final schedules = allSchedules
        .where(
          (schedule) => schedule.days.every(
            (day) => !day.isWorkingDay || activeShiftIds.contains(day.shiftId),
          ),
        )
        .toList(growable: false);

    return AdminAttendanceConfiguration(
      active: active,
      upcoming: upcoming,
      nextEffectiveFrom: nextEffectiveFrom as String?,
      locations: locations
          .whereType<AttendanceConfigurationLocation>()
          .where((location) => location.timezone != null)
          .toList(growable: false),
      locationsWithoutTimezone: locations
          .whereType<AttendanceConfigurationLocation>()
          .where((location) => location.timezone == null)
          .toList(growable: false),
      schedules: schedules,
      shifts: shifts,
    );
  }

  Future<List<AttendanceConfigurationSchedule>> activeSchedules(
    String tenantId,
  ) async => (await _listAll(
    '/attendance/schedules',
    Options(headers: {'X-Tenant-ID': tenantId}),
  )).map(AttendanceConfigurationSchedule.fromJson).toList(growable: false);

  Future<void> assignSchedule({
    required String tenantId,
    required String employeeId,
    required String scheduleId,
    required DateTime from,
    required DateTime? to,
  }) => _dio.post<Object?>(
    '/attendance/employees/${Uri.encodeComponent(employeeId)}/schedule-assignments',
    data: {
      'work_schedule_id': scheduleId,
      'effective_from': from.toIso8601String().substring(0, 10),
      'effective_to': to?.toIso8601String().substring(0, 10),
    },
    options: Options(headers: {'X-Tenant-ID': tenantId}),
  );

  Future<AttendanceDefaultVersion> create({
    required String tenantId,
    required String workLocationId,
    required String workScheduleId,
  }) async {
    final response = await _dio.post<Object?>(
      '/attendance/default-configurations',
      data: {
        'work_location_id': workLocationId,
        'work_schedule_id': workScheduleId,
      },
      options: Options(headers: {'X-Tenant-ID': tenantId}),
    );
    final body = _mapData(response.data, 'Konfigurasi default absensi');
    return AttendanceDefaultVersion.fromJson(body);
  }

  Future<void> createLocation({
    required String tenantId,
    required String code,
    required String name,
    required String address,
    required double latitude,
    required double longitude,
    required int radius,
  }) async {
    final response = await _dio.post<Object?>(
      '/work-locations',
      data: {
        'code': code,
        'name': name,
        'address': address,
        'latitude': latitude,
        'longitude': longitude,
        'geofence_radius_meters': radius,
      },
      options: Options(headers: {'X-Tenant-ID': tenantId}),
    );
    final data = _mapData(response.data, 'Lokasi kerja');
    if (data['id'] is! String || (data['id'] as String).isEmpty) {
      throw const FormatException('Respons lokasi kerja tidak valid.');
    }
  }

  Future<void> saveLocationTimezone({
    required String tenantId,
    required String locationId,
    required String timezone,
  }) async {
    final response = await _dio.put<Object?>(
      '/attendance/locations/$locationId/settings',
      data: {'timezone': timezone},
      options: Options(headers: {'X-Tenant-ID': tenantId}),
    );
    final data = _mapData(response.data, 'Zona waktu lokasi');
    if (data['work_location_id'] != locationId ||
        data['timezone'] != timezone) {
      throw const FormatException('Respons zona waktu lokasi tidak valid.');
    }
  }

  Future<void> createFixedShift({
    required String tenantId,
    required String code,
    required String name,
    required String startTime,
    required String endTime,
    required bool endsNextDay,
    required int lateGraceMinutes,
    required int earlyDepartureGraceMinutes,
  }) async {
    final response = await _dio.post<Object?>(
      '/attendance/shifts',
      data: {
        'code': code,
        'name': name,
        'kind': 'fixed',
        'start_time': startTime,
        'end_time': endTime,
        'ends_next_day': endsNextDay,
        'late_grace_minutes': lateGraceMinutes,
        'early_departure_grace_minutes': earlyDepartureGraceMinutes,
        'breaks': <Object>[],
      },
      options: Options(headers: {'X-Tenant-ID': tenantId}),
    );
    AttendanceConfigurationShift.fromJson(
      _mapData(response.data, 'Shift absensi'),
    );
  }

  Future<void> createSchedule({
    required String tenantId,
    required String code,
    required String name,
    required String? shiftId,
    required Set<int> workingDays,
  }) async {
    final response = await _dio.post<Object?>(
      '/attendance/schedules',
      data: {
        'code': code,
        'name': name,
        'days': [
          for (var day = 1; day <= 7; day++)
            {
              'day_of_week': day,
              'is_working_day': workingDays.contains(day),
              'shift_id': workingDays.contains(day) ? shiftId : null,
            },
        ],
      },
      options: Options(headers: {'X-Tenant-ID': tenantId}),
    );
    AttendanceConfigurationSchedule.fromJson(
      _mapData(response.data, 'Jadwal kerja'),
    );
  }

  AttendanceDefaultVersion? _optionalVersion(Object? value) =>
      value == null ? null : AttendanceDefaultVersion.fromJson(value);

  Future<AttendanceConfigurationLocation?> _loadLocation(
    Object? value,
    Options options,
  ) async {
    if (value is! Map<String, dynamic> || value['id'] is! String) {
      throw const FormatException('Lokasi kerja tidak valid.');
    }
    if (value['is_active'] != true ||
        value['latitude'] == null ||
        value['longitude'] == null ||
        value['geofence_radius_meters'] == null ||
        value['geofence_radius_meters'] is! int ||
        (value['geofence_radius_meters'] as int) <= 0) {
      return null;
    }
    final id = value['id'] as String;
    try {
      final response = await _dio.get<Object?>(
        '/attendance/locations/$id/settings',
        options: options,
      );
      final settings = _mapData(response.data, 'Zona waktu lokasi');
      if (settings['work_location_id'] != id ||
          settings['timezone'] is! String) {
        throw const FormatException('Zona waktu lokasi tidak valid.');
      }
      return AttendanceConfigurationLocation.fromJson(
        value,
        timezone: settings['timezone'] as String,
      );
    } on DioException catch (error) {
      if (error.response?.statusCode == 404) {
        return AttendanceConfigurationLocation.fromJson(value, timezone: null);
      }
      rethrow;
    }
  }

  Future<List<Object?>> _listAll(String path, Options options) async {
    final result = <Object?>[];
    var page = 1;
    var lastPage = 1;
    do {
      final response = await _dio.get<Object?>(
        path,
        queryParameters: {'is_active': '1', 'page': page, 'per_page': 100},
        options: options,
      );
      final body = response.data;
      if (body is! Map<String, dynamic> ||
          body['data'] is! List ||
          body['meta'] is! Map<String, dynamic>) {
        throw const FormatException('Daftar konfigurasi absensi tidak valid.');
      }
      final meta = body['meta'] as Map<String, dynamic>;
      final currentPage = meta['current_page'];
      final responseLastPage = meta['last_page'];
      if (currentPage is! int ||
          currentPage != page ||
          responseLastPage is! int ||
          responseLastPage < currentPage) {
        throw const FormatException('Halaman konfigurasi absensi tidak valid.');
      }
      result.addAll((body['data'] as List).cast<Object?>());
      lastPage = responseLastPage;
      page++;
    } while (page <= lastPage);
    return result;
  }

  Map<String, dynamic> _mapData(Object? value, String label) {
    if (value is! Map<String, dynamic> ||
        value['data'] is! Map<String, dynamic>) {
      throw FormatException('Respons $label tidak valid.');
    }
    return value['data'] as Map<String, dynamic>;
  }
}

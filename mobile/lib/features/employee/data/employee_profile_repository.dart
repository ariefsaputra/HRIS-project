import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/private_file_link.dart';
import '../../auth/providers/auth_providers.dart';
import 'employee_list_repository.dart';

final employeeProfileRepositoryProvider = Provider<EmployeeProfileRepository>(
  (ref) => EmployeeProfileRepository(ref.watch(apiClientProvider).dio),
);

class EmployeeAssignment {
  final String? departmentId;
  final String? positionId;
  final String? locationId;
  final String from;
  final String? to;

  const EmployeeAssignment({
    required this.departmentId,
    required this.positionId,
    required this.locationId,
    required this.from,
    required this.to,
  });

  factory EmployeeAssignment.fromJson(Object? value) {
    if (value is! Map<String, dynamic>) {
      throw const FormatException('Invalid assignment.');
    }
    String? optional(String key) {
      final item = value[key];
      if (item != null && item is! String) {
        throw const FormatException('Invalid assignment field.');
      }
      return item as String?;
    }

    final from = value['effective_from'];
    if (from is! String || from.isEmpty) {
      throw const FormatException('Invalid assignment date.');
    }
    return EmployeeAssignment(
      departmentId: optional('department_id'),
      positionId: optional('position_id'),
      locationId: optional('work_location_id'),
      from: from,
      to: optional('effective_to'),
    );
  }
}

class EmployeeProfile {
  final EmployeeListItem employee;
  final String firstName;
  final String? lastName;
  final String? displayName;
  final String? phone;
  final String joinDate;
  final bool hasPhoto;
  final EmployeeAssignment? currentAssignment;

  const EmployeeProfile({
    required this.employee,
    required this.firstName,
    required this.lastName,
    required this.displayName,
    required this.phone,
    required this.joinDate,
    required this.hasPhoto,
    required this.currentAssignment,
  });
}

class AssignmentDisplay {
  final EmployeeAssignment assignment;
  final String? department;
  final String? position;
  final String? location;

  const AssignmentDisplay({
    required this.assignment,
    this.department,
    this.position,
    this.location,
  });
}

class EmployeeWorkLocation {
  final String name;
  final String? address;
  final int? radiusMeters;
  final bool isActive;

  const EmployeeWorkLocation({
    required this.name,
    required this.address,
    required this.radiusMeters,
    required this.isActive,
  });
}

class EmployeeAdditionalLocation {
  final String id;
  final String locationName;
  final String from;
  final String? to;

  EmployeeAdditionalLocation.fromJson(Map<String, dynamic> data)
    : id = _requiredString(data, 'id'),
      locationName = _requiredString(data, 'work_location_name'),
      from = _requiredString(data, 'effective_from'),
      to = _optionalString(data, 'effective_to');
}

class EmployeeScheduleAssignment {
  final String? name;
  final String from;
  final String? to;

  const EmployeeScheduleAssignment({
    required this.name,
    required this.from,
    required this.to,
  });
}

class EmployeeSchedulePage {
  final List<EmployeeScheduleAssignment> assignments;
  final int page;
  final int lastPage;

  const EmployeeSchedulePage({
    required this.assignments,
    required this.page,
    required this.lastPage,
  });
}

class EmployeeContract {
  final String number;
  final String type;
  final String start;
  final String? end;
  final String status;
  final String? notes;

  EmployeeContract.fromJson(Map<String, dynamic> data)
    : number = _requiredString(data, 'contract_number'),
      type = _requiredString(data, 'contract_type'),
      start = _requiredString(data, 'start_date'),
      end = _optionalString(data, 'end_date'),
      status = _requiredString(data, 'status'),
      notes = _optionalString(data, 'notes');
}

class EmployeeDocument {
  final String id;
  final String title;
  final String type;
  final String filename;

  EmployeeDocument.fromJson(Map<String, dynamic> data)
    : id = _requiredString(data, 'id'),
      title = _requiredString(data, 'title'),
      type = _requiredString(data, 'document_type'),
      filename = _requiredString(data, 'original_filename');
}

String _requiredString(Map<String, dynamic> data, String key) {
  final value = data[key];
  if (value is! String || value.isEmpty) {
    throw const FormatException('Invalid employee record.');
  }
  return value;
}

String? _optionalString(Map<String, dynamic> data, String key) {
  final value = data[key];
  if (value != null && value is! String) {
    throw const FormatException('Invalid employee record.');
  }
  return value as String?;
}

List<T> _parseList<T>(Object? body, T Function(Map<String, dynamic>) parse) {
  final data = body is Map<String, dynamic> ? body['data'] : null;
  if (data is! List) throw const FormatException('Invalid employee records.');
  return data.map((item) {
    if (item is! Map<String, dynamic>) {
      throw const FormatException('Invalid employee record.');
    }
    return parse(item);
  }).toList();
}

String _apiDate(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

class EmployeeProfileRepository {
  final Dio _dio;

  EmployeeProfileRepository(this._dio);

  Options _options(String tenantId) =>
      Options(headers: {'X-Tenant-ID': tenantId});

  Future<void> updateProfile({
    required String tenantId,
    required String employeeId,
    required Map<String, String?> changes,
  }) async {
    final response = await _dio.patch<Object?>(
      '/employees/${Uri.encodeComponent(employeeId)}',
      data: changes,
      options: _options(tenantId),
    );
    final body = response.data;
    final data = body is Map<String, dynamic> ? body['data'] : null;
    if (data is! Map<String, dynamic> || data['id'] != employeeId) {
      throw const FormatException('Invalid employee update response.');
    }
  }

  Future<EmployeeWorkLocation> workLocation(
    String tenantId,
    String locationId,
  ) async {
    final response = await _dio.get<Object?>(
      '/work-locations/${Uri.encodeComponent(locationId)}',
      options: _options(tenantId),
    );
    final body = response.data;
    final data = body is Map<String, dynamic> ? body['data'] : null;
    if (data is! Map<String, dynamic> ||
        data['id'] != locationId ||
        data['name'] is! String ||
        (data['name'] as String).trim().isEmpty ||
        (data['address'] != null && data['address'] is! String) ||
        (data['geofence_radius_meters'] != null &&
            data['geofence_radius_meters'] is! int) ||
        data['is_active'] is! bool) {
      throw const FormatException('Invalid work location.');
    }
    return EmployeeWorkLocation(
      name: data['name'] as String,
      address: data['address'] as String?,
      radiusMeters: data['geofence_radius_meters'] as int?,
      isActive: data['is_active'] as bool,
    );
  }

  String _additionalLocationsPath(String employeeId) =>
      '/attendance/employees/${Uri.encodeComponent(employeeId)}'
      '/additional-locations';

  Future<List<EmployeeAdditionalLocation>> additionalLocations(
    String tenantId,
    String employeeId,
  ) async {
    final response = await _dio.get<Object?>(
      _additionalLocationsPath(employeeId),
      options: _options(tenantId),
    );
    return _parseList(response.data, EmployeeAdditionalLocation.fromJson);
  }

  Future<void> addAdditionalLocation({
    required String tenantId,
    required String employeeId,
    required String locationId,
    required DateTime from,
    DateTime? to,
  }) async {
    await _dio.post<Object?>(
      _additionalLocationsPath(employeeId),
      data: {
        'work_location_id': locationId,
        'effective_from': _apiDate(from),
        'effective_to': to == null ? null : _apiDate(to),
      },
      options: _options(tenantId),
    );
  }

  Future<void> removeAdditionalLocation(
    String tenantId,
    String employeeId,
    String assignmentId,
  ) => _dio.delete<Object?>(
    '${_additionalLocationsPath(employeeId)}'
    '/${Uri.encodeComponent(assignmentId)}',
    options: _options(tenantId),
  );

  /// Lokasi aktif yang sudah punya radius, sehingga dapat dipakai absen.
  Future<List<({String id, String name})>> clockableLocations(
    String tenantId,
  ) async {
    final result = <({String id, String name})>[];
    for (var page = 1, lastPage = 1; page <= lastPage; page++) {
      final response = await _dio.get<Object?>(
        '/work-locations',
        queryParameters: {'is_active': '1', 'page': page, 'per_page': 100},
        options: _options(tenantId),
      );
      final body = response.data;
      final meta = body is Map<String, dynamic> ? body['meta'] : null;
      final last = meta is Map<String, dynamic> ? meta['last_page'] : null;
      if (last is! int) throw const FormatException('Invalid location page.');
      lastPage = last;
      for (final item in _parseList(body, (data) => data)) {
        if (item['geofence_radius_meters'] == null) continue;
        result.add((
          id: _requiredString(item, 'id'),
          name: _requiredString(item, 'name'),
        ));
      }
    }
    return result;
  }

  Future<EmployeeSchedulePage> schedules(
    String tenantId,
    String employeeId,
    int page,
  ) async {
    final response = await _dio.get<Object?>(
      '/attendance/employees/${Uri.encodeComponent(employeeId)}/schedule-assignments',
      queryParameters: {'page': page, 'per_page': 20},
      options: _options(tenantId),
    );
    final body = response.data;
    final data = body is Map<String, dynamic> ? body['data'] : null;
    final meta = body is Map<String, dynamic> ? body['meta'] : null;
    if (data is! List ||
        meta is! Map<String, dynamic> ||
        meta['current_page'] != page ||
        meta['last_page'] is! int ||
        (meta['last_page'] as int) < 1) {
      throw const FormatException('Invalid schedule history.');
    }
    final assignments = data
        .map((item) {
          if (item is! Map<String, dynamic> ||
              item['employee_id'] != employeeId ||
              (item['work_schedule_name'] != null &&
                  item['work_schedule_name'] is! String) ||
              item['effective_from'] is! String ||
              (item['effective_from'] as String).isEmpty ||
              (item['effective_to'] != null &&
                  item['effective_to'] is! String)) {
            throw const FormatException('Invalid schedule assignment.');
          }
          return EmployeeScheduleAssignment(
            name: item['work_schedule_name'] as String?,
            from: item['effective_from'] as String,
            to: item['effective_to'] as String?,
          );
        })
        .toList(growable: false);
    return EmployeeSchedulePage(
      assignments: assignments,
      page: page,
      lastPage: meta['last_page'] as int,
    );
  }

  Future<List<T>> _records<T>(
    String tenantId,
    String employeeId,
    String path,
    T Function(Map<String, dynamic>) parse,
  ) async {
    final response = await _dio.get<Object?>(
      '/employees/${Uri.encodeComponent(employeeId)}/$path',
      options: _options(tenantId),
    );
    return _parseList(response.data, parse);
  }

  Future<List<EmployeeContract>> contracts(
    String tenantId,
    String employeeId,
  ) => _records(tenantId, employeeId, 'contracts', EmployeeContract.fromJson);

  Future<List<EmployeeDocument>> documents(
    String tenantId,
    String employeeId,
  ) => _records(tenantId, employeeId, 'documents', EmployeeDocument.fromJson);

  Future<Uri> documentLink(
    String tenantId,
    String employeeId,
    String documentId,
  ) => createPrivateFileLink(
    _dio,
    '/employees/${Uri.encodeComponent(employeeId)}/documents/$documentId/link',
    tenantId,
  );

  Future<EmployeeProfile> profile(String tenantId, String employeeId) async {
    final response = await _dio.get<Object?>(
      '/employees/${Uri.encodeComponent(employeeId)}',
      options: _options(tenantId),
    );
    final body = response.data;
    final data = body is Map<String, dynamic> ? body['data'] : null;
    if (data is! Map<String, dynamic>) {
      throw const FormatException('Invalid employee profile.');
    }
    final employee = EmployeeListItem.fromJson(data);
    final phone = data['phone'];
    final joinDate = data['join_date'];
    final hasPhoto = data['has_profile_photo'];
    final assignment = data['current_assignment'];
    if (employee.id != employeeId ||
        (phone != null && phone is! String) ||
        joinDate is! String ||
        joinDate.isEmpty ||
        hasPhoto is! bool) {
      throw const FormatException('Invalid employee profile fields.');
    }
    return EmployeeProfile(
      employee: employee,
      firstName: data['first_name'] as String,
      lastName: data['last_name'] as String?,
      displayName: data['display_name'] as String?,
      phone: phone as String?,
      joinDate: joinDate,
      hasPhoto: hasPhoto,
      currentAssignment: assignment == null
          ? null
          : EmployeeAssignment.fromJson(assignment),
    );
  }

  Future<List<AssignmentDisplay>> assignments(
    String tenantId,
    String employeeId,
  ) async {
    final response = await _dio.get<Object?>(
      '/employees/${Uri.encodeComponent(employeeId)}/assignments',
      options: _options(tenantId),
    );
    final body = response.data;
    final data = body is Map<String, dynamic> ? body['data'] : null;
    if (data is! List) {
      throw const FormatException('Invalid assignment history.');
    }
    final names = <String, String>{};
    final result = <AssignmentDisplay>[];
    for (final item in data) {
      result.add(
        await resolve(
          tenantId,
          EmployeeAssignment.fromJson(item),
          names: names,
        ),
      );
    }
    return result;
  }

  Future<AssignmentDisplay> resolve(
    String tenantId,
    EmployeeAssignment assignment, {
    Map<String, String>? names,
  }) async {
    final cache = names ?? <String, String>{};
    Future<String?> name(String path, String? id) async {
      if (id == null) return null;
      final key = '$path/${Uri.encodeComponent(id)}';
      if (cache.containsKey(key)) return cache[key];
      final response = await _dio.get<Object?>(
        key,
        options: _options(tenantId),
      );
      final body = response.data;
      final data = body is Map<String, dynamic> ? body['data'] : null;
      if (data is! Map<String, dynamic> ||
          data['id'] != id ||
          data['name'] is! String) {
        throw const FormatException('Invalid organization response.');
      }
      return cache[key] = data['name'] as String;
    }

    return AssignmentDisplay(
      assignment: assignment,
      department: await name('/departments', assignment.departmentId),
      position: await name('/positions', assignment.positionId),
      location: await name('/work-locations', assignment.locationId),
    );
  }

  Future<Uint8List> photo(String tenantId, String employeeId) async {
    final response = await _dio.get<List<int>>(
      '/employees/${Uri.encodeComponent(employeeId)}/photo',
      options: Options(
        headers: {'X-Tenant-ID': tenantId},
        responseType: ResponseType.bytes,
      ),
    );
    final bytes = response.data;
    if (bytes == null || bytes.isEmpty || bytes.length > 5 * 1024 * 1024) {
      throw const FormatException('Invalid employee photo.');
    }
    return Uint8List.fromList(bytes);
  }
}

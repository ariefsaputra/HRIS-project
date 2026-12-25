import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/api_timestamp.dart';
import '../../auth/providers/auth_providers.dart';

final attendanceHistoryRepositoryProvider =
    Provider<AttendanceHistoryRepository>(
      (ref) => AttendanceHistoryRepository(ref.watch(apiClientProvider).dio),
    );

class AttendanceHistoryRecord {
  final String id;
  final String workDate;
  final String timezone;
  final String status;
  final String? shiftName;
  final String? locationName;
  final String? clockedInAt;
  final String? clockedOutAt;
  final String? photoEventId;

  AttendanceHistoryRecord.fromJson(Map<String, dynamic> json)
    : id = _requiredString(json, 'id'),
      workDate = _requiredString(json, 'work_date'),
      timezone = _requiredString(json, 'timezone'),
      status = _requiredString(json, 'status'),
      shiftName = _nestedOptionalString(json, 'shift', 'name'),
      locationName = _nestedOptionalString(json, 'work_location', 'name'),
      clockedInAt = _optionalString(json, 'clocked_in_at'),
      clockedOutAt = _optionalString(json, 'clocked_out_at'),
      photoEventId = _photoEventId(json);
}

class AttendanceCorrectionStatus {
  final String status;
  final String proposedClockOut;
  final String? decisionReason;

  const AttendanceCorrectionStatus({
    required this.status,
    required this.proposedClockOut,
    required this.decisionReason,
  });
}

String _requiredString(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! String || value.isEmpty) {
    throw FormatException('Invalid attendance record: $key.');
  }
  return value;
}

String? _optionalString(Map<String, dynamic> json, String key) {
  if (!json.containsKey(key) || (json[key] != null && json[key] is! String)) {
    throw FormatException('Invalid attendance record: $key.');
  }
  return json[key] as String?;
}

String? _nestedOptionalString(
  Map<String, dynamic> json,
  String objectKey,
  String key,
) {
  final object = json[objectKey];
  if (object is! Map<String, dynamic>) {
    throw FormatException('Invalid attendance record: $objectKey.');
  }
  return _optionalString(object, key);
}

String? _photoEventId(Map<String, dynamic> json) {
  final photo = json['selfie'];
  if (photo is! Map<String, dynamic> || photo['available'] is! bool) {
    throw const FormatException('Invalid attendance photo.');
  }
  final eventId = _optionalString(photo, 'event_id');
  if (photo['available'] == true && (eventId == null || eventId.isEmpty)) {
    throw const FormatException('Invalid attendance photo event.');
  }
  return photo['available'] == true ? eventId : null;
}

class AttendanceHistoryPage {
  final List<AttendanceHistoryRecord> records;
  final int page;
  final int lastPage;

  const AttendanceHistoryPage({
    required this.records,
    required this.page,
    required this.lastPage,
  });
}

class AttendanceHistoryRepository {
  final Dio _dio;

  AttendanceHistoryRepository(this._dio);

  Future<AttendanceHistoryPage> history(String tenantId, int page) async {
    final response = await _dio.get<Object?>(
      '/attendance/me/records',
      queryParameters: {'page': page},
      options: Options(headers: {'X-Tenant-ID': tenantId}),
    );
    final body = response.data;
    if (body is! Map<String, dynamic> ||
        body['data'] is! List ||
        body['meta'] is! Map<String, dynamic>) {
      throw const FormatException('Invalid attendance history response.');
    }
    final meta = body['meta'] as Map<String, dynamic>;
    if (meta['current_page'] is! int || meta['last_page'] is! int) {
      throw const FormatException('Invalid attendance pagination.');
    }
    final records = (body['data'] as List).map((value) {
      if (value is! Map<String, dynamic>) {
        throw const FormatException('Invalid attendance record.');
      }
      return AttendanceHistoryRecord.fromJson(value);
    }).toList();
    return AttendanceHistoryPage(
      records: records,
      page: meta['current_page'] as int,
      lastPage: meta['last_page'] as int,
    );
  }

  /// Pengajuan koreksi terbaru untuk satu absensi, bila ada.
  Future<AttendanceCorrectionStatus?> latestCorrection(
    String tenantId,
    String recordId,
  ) async {
    final response = await _dio.get<Object?>(
      '/attendance/me/correction-requests',
      queryParameters: {'per_page': 100},
      options: Options(headers: {'X-Tenant-ID': tenantId}),
    );
    final body = response.data;
    if (body is! Map<String, dynamic> || body['data'] is! List) {
      throw const FormatException('Invalid correction request list.');
    }
    for (final item in (body['data'] as List).cast<Map<String, dynamic>>()) {
      if (item['attendance_record_id'] == recordId) {
        return AttendanceCorrectionStatus(
          status: item['status'] as String,
          proposedClockOut: item['proposed_clocked_out_at'] as String,
          decisionReason: item['decision_reason'] as String?,
        );
      }
    }
    return null;
  }

  Future<void> requestCorrection({
    required String tenantId,
    required String recordId,
    required DateTime clockedOutAt,
    required String reason,
  }) async {
    final response = await _dio.post<Object?>(
      '/attendance/me/records/$recordId/correction-requests',
      data: {'clocked_out_at': apiTimestamp(clockedOutAt), 'reason': reason},
      options: Options(headers: {'X-Tenant-ID': tenantId}),
    );
    if (response.statusCode != 201) {
      throw const FormatException('Invalid correction submission response.');
    }
  }

  Future<Uint8List> photo(
    String tenantId,
    String recordId,
    String eventId,
  ) async {
    final idPattern = RegExp(r'^[A-Za-z0-9-]+$');
    if (!idPattern.hasMatch(recordId) || !idPattern.hasMatch(eventId)) {
      throw const FormatException('Invalid attendance photo identifier.');
    }
    final response = await _dio.get<List<int>>(
      '/attendance/records/$recordId/events/$eventId/photo',
      options: Options(
        headers: {'X-Tenant-ID': tenantId},
        responseType: ResponseType.bytes,
      ),
    );
    final bytes = response.data;
    if (bytes == null || bytes.isEmpty) {
      throw const FormatException('Invalid attendance photo response.');
    }
    return Uint8List.fromList(bytes);
  }
}

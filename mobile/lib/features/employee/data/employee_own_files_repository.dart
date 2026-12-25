import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/private_file_link.dart';
import '../../auth/providers/auth_providers.dart';

final employeeOwnFilesRepositoryProvider = Provider<EmployeeOwnFilesRepository>(
  (ref) => EmployeeOwnFilesRepository(ref.watch(apiClientProvider).dio),
);

class EmployeeOwnProfile {
  final String number;
  final String name;
  final String status;
  final DateTime? joinDate;

  const EmployeeOwnProfile({
    required this.number,
    required this.name,
    required this.status,
    required this.joinDate,
  });
}

class EmployeeOwnContract {
  final String number;
  final String type;
  final DateTime start;
  final DateTime? end;
  final String status;

  const EmployeeOwnContract({
    required this.number,
    required this.type,
    required this.start,
    required this.end,
    required this.status,
  });
}

class EmployeeOwnDocument {
  final String id;
  final String title;
  final String filename;
  final int sizeBytes;

  const EmployeeOwnDocument({
    required this.id,
    required this.title,
    required this.filename,
    required this.sizeBytes,
  });
}

class EmployeeOwnFilesRepository {
  final Dio _dio;

  EmployeeOwnFilesRepository(this._dio);

  Future<EmployeeOwnProfile> profile(String tenantId) async {
    final response = await _dio.get<Object?>(
      '/attendance/me/profile',
      options: Options(headers: {'X-Tenant-ID': tenantId}),
    );
    final body = response.data;
    final data = body is Map<String, dynamic> ? body['data'] : null;
    if (data is! Map<String, dynamic> ||
        data['employee_number'] is! String ||
        data['display_name'] is! String ||
        data['status'] is! String) {
      throw const FormatException('Invalid employee profile.');
    }
    final joinDate = data['join_date'] as String?;
    return EmployeeOwnProfile(
      number: data['employee_number'] as String,
      name: data['display_name'] as String,
      status: data['status'] as String,
      joinDate: joinDate == null ? null : DateTime.parse(joinDate),
    );
  }

  Future<List<EmployeeOwnContract>> contracts(String tenantId) async =>
      (await _list('/me/contracts', tenantId))
          .map((json) {
            final end = json['end_date'] as String?;
            return EmployeeOwnContract(
              number: json['contract_number'] as String,
              type: json['contract_type'] as String,
              start: DateTime.parse(json['start_date'] as String),
              end: end == null ? null : DateTime.parse(end),
              status: json['status'] as String,
            );
          })
          .toList(growable: false);

  Future<List<EmployeeOwnDocument>> documents(String tenantId) async =>
      (await _list('/me/documents', tenantId))
          .map(
            (json) => EmployeeOwnDocument(
              id: json['id'] as String,
              title: json['title'] as String,
              filename: json['original_filename'] as String,
              sizeBytes: json['size_bytes'] as int,
            ),
          )
          .toList(growable: false);

  Future<Uri> documentLink(String tenantId, String documentId) =>
      createPrivateFileLink(_dio, '/me/documents/$documentId/link', tenantId);

  Future<List<Map<String, dynamic>>> _list(String path, String tenantId) async {
    final response = await _dio.get<Object?>(
      path,
      options: Options(headers: {'X-Tenant-ID': tenantId}),
    );
    final body = response.data;
    if (body is! Map<String, dynamic> || body['data'] is! List) {
      throw const FormatException('Invalid employee files response.');
    }
    return (body['data'] as List).cast<Map<String, dynamic>>();
  }
}

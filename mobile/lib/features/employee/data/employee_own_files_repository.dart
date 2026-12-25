import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/providers/auth_providers.dart';

final employeeOwnFilesRepositoryProvider = Provider<EmployeeOwnFilesRepository>(
  (ref) => EmployeeOwnFilesRepository(ref.watch(apiClientProvider).dio),
);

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

  /// Tautan singkat yang bisa dibuka peramban tanpa token aplikasi.
  Future<Uri> documentLink(String tenantId, String documentId) async {
    final response = await _dio.post<Object?>(
      '/me/documents/$documentId/link',
      options: _tenant(tenantId),
    );
    final body = response.data;
    final data = body is Map<String, dynamic> ? body['data'] : null;
    final url = data is Map<String, dynamic> ? data['url'] : null;
    final link = url is String ? Uri.tryParse(url) : null;
    if (link == null || !const ['http', 'https'].contains(link.scheme)) {
      throw const FormatException('Invalid document link.');
    }
    return link;
  }

  Future<List<Map<String, dynamic>>> _list(String path, String tenantId) async {
    final response = await _dio.get<Object?>(path, options: _tenant(tenantId));
    final body = response.data;
    if (body is! Map<String, dynamic> || body['data'] is! List) {
      throw const FormatException('Invalid employee files response.');
    }
    return (body['data'] as List).cast<Map<String, dynamic>>();
  }

  static Options _tenant(String tenantId) =>
      Options(headers: {'X-Tenant-ID': tenantId});
}

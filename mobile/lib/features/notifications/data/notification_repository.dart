import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/providers/auth_providers.dart';

final notificationRepositoryProvider = Provider<NotificationRepository>(
  (ref) => NotificationRepository(ref.watch(apiClientProvider).dio),
);

class AppNotification {
  final String id;
  final String eventType;
  final String? subjectId;
  final Map<String, dynamic> details;
  final DateTime createdAt;
  final bool isRead;

  const AppNotification({
    required this.id,
    required this.eventType,
    this.subjectId,
    required this.details,
    required this.createdAt,
    required this.isRead,
  });

  factory AppNotification.fromJson(Object? value) {
    if (value is! Map<String, dynamic> ||
        value['id'] is! String ||
        value['event_type'] is! String ||
        value['created_at'] is! String) {
      throw const FormatException('Invalid notification.');
    }
    final details = value['details'];
    return AppNotification(
      id: value['id'] as String,
      eventType: value['event_type'] as String,
      subjectId: value['subject_id'] as String?,
      // PHP mengirim array kosong sebagai list.
      details: details is Map<String, dynamic> ? details : const {},
      createdAt: DateTime.parse(value['created_at'] as String).toLocal(),
      isRead: value['read_at'] != null,
    );
  }
}

class NotificationRepository {
  final Dio _dio;

  NotificationRepository(this._dio);

  Future<List<AppNotification>> latest(String tenantId) async {
    final response = await _dio.get<Object?>(
      '/notifications',
      queryParameters: {'per_page': 20},
      options: _tenant(tenantId),
    );
    final body = response.data;
    if (body is! Map<String, dynamic> || body['data'] is! List) {
      throw const FormatException('Invalid notification list.');
    }
    return (body['data'] as List)
        .map(AppNotification.fromJson)
        .toList(growable: false);
  }

  Future<void> markRead(String tenantId, String id) => _dio.patch<Object?>(
    '/notifications/$id/read',
    options: _tenant(tenantId),
  );

  static Options _tenant(String tenantId) =>
      Options(headers: {'X-Tenant-ID': tenantId});
}

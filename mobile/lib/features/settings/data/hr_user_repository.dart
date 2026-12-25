import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/providers/auth_providers.dart';

final hrUserRepositoryProvider = Provider<HrUserRepository>(
  (ref) => HrUserRepository(ref.watch(apiClientProvider).dio),
);

class HrUser {
  final String id;
  final String name;
  final String email;
  final bool isActive;

  const HrUser({
    required this.id,
    required this.name,
    required this.email,
    required this.isActive,
  });
}

class HrInvitation {
  final String id;
  final String email;
  final bool isExpired;
  final bool emailSent;
  final DateTime expiresAt;

  const HrInvitation({
    required this.id,
    required this.email,
    required this.isExpired,
    required this.emailSent,
    required this.expiresAt,
  });
}

class HrUserRepository {
  final Dio _dio;

  HrUserRepository(this._dio);

  Future<List<HrUser>> users(String tenantId) async {
    final result = <HrUser>[];
    for (var page = 1, lastPage = 1; page <= lastPage; page++) {
      final response = await _dio.get<Object?>(
        '/hr-users',
        queryParameters: {'page': page, 'per_page': 100},
        options: _tenant(tenantId),
      );
      final body = response.data;
      final meta = body is Map<String, dynamic> ? body['meta'] : null;
      final last = meta is Map<String, dynamic> ? meta['last_page'] : null;
      if (last is! int) throw const FormatException('Invalid HR user page.');
      lastPage = last;
      result.addAll(
        _items(body).map((item) {
          if (item['id'] is! String ||
              item['name'] is! String ||
              item['email'] is! String ||
              item['account_active'] is! bool) {
            throw const FormatException('Invalid HR user.');
          }
          return HrUser(
            id: item['id'] as String,
            name: item['name'] as String,
            email: item['email'] as String,
            isActive: item['account_active'] as bool,
          );
        }),
      );
    }
    return result;
  }

  Future<List<HrInvitation>> invitations(String tenantId) async {
    final response = await _dio.get<Object?>(
      '/hr-users/invitations',
      options: _tenant(tenantId),
    );
    return _items(response.data)
        .map((item) {
          if (item['id'] is! String ||
              item['email'] is! String ||
              item['status'] is! String ||
              item['email_sent'] is! bool ||
              item['expires_at'] is! String) {
            throw const FormatException('Invalid HR invitation.');
          }
          return HrInvitation(
            id: item['id'] as String,
            email: item['email'] as String,
            isExpired: item['status'] == 'expired',
            emailSent: item['email_sent'] as bool,
            expiresAt: DateTime.parse(item['expires_at'] as String).toLocal(),
          );
        })
        .toList(growable: false);
  }

  Future<void> invite(String tenantId, String email) => _dio.post<Object?>(
    '/hr-users/invitations',
    data: {'email': email},
    options: _tenant(tenantId),
  );

  Future<void> resend(String tenantId, String invitationId) =>
      _dio.post<Object?>(
        '/hr-users/invitations/${Uri.encodeComponent(invitationId)}/resend',
        options: _tenant(tenantId),
      );

  Future<void> cancel(String tenantId, String invitationId) =>
      _dio.post<Object?>(
        '/hr-users/invitations/${Uri.encodeComponent(invitationId)}/cancel',
        options: _tenant(tenantId),
      );

  Future<void> revoke(String tenantId, String userId) => _dio.post<Object?>(
    '/hr-users/${Uri.encodeComponent(userId)}/revoke',
    options: _tenant(tenantId),
  );

  List<Map<String, dynamic>> _items(Object? body) {
    if (body is! Map<String, dynamic> || body['data'] is! List) {
      throw const FormatException('Invalid HR user list.');
    }
    return (body['data'] as List).cast<Map<String, dynamic>>();
  }

  Options _tenant(String tenantId) =>
      Options(headers: {'X-Tenant-ID': tenantId});
}

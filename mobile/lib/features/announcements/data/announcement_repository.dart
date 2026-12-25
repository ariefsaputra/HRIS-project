import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/providers/auth_providers.dart';

final announcementRepositoryProvider = Provider<AnnouncementRepository>(
  (ref) => AnnouncementRepository(ref.watch(apiClientProvider).dio),
);

class Announcement {
  final String id;
  final String type;
  final String title;
  final String body;
  final String? location;
  final String? senderName;
  final DateTime? startsAt;
  final DateTime? endsAt;
  final DateTime? remindAt;

  /// Zona waktu perusahaan, misalnya `Asia/Jakarta`.
  final String? timezone;
  final DateTime createdAt;
  final bool isCancelled;
  final bool isRead;

  const Announcement({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    required this.location,
    required this.senderName,
    required this.startsAt,
    required this.endsAt,
    required this.remindAt,
    required this.timezone,
    required this.createdAt,
    required this.isCancelled,
    required this.isRead,
  });

  factory Announcement.fromJson(Object? value) {
    if (value is! Map<String, dynamic> ||
        value['id'] is! String ||
        value['type'] is! String ||
        value['title'] is! String ||
        value['body'] is! String ||
        value['created_at'] is! String) {
      throw const FormatException('Invalid announcement.');
    }
    DateTime? time(String key) => switch (value[key]) {
      final String time => DateTime.parse(time).toLocal(),
      _ => null,
    };
    return Announcement(
      id: value['id'] as String,
      type: value['type'] as String,
      title: value['title'] as String,
      body: value['body'] as String,
      location: value['location'] as String?,
      senderName: value['sender_name'] as String?,
      startsAt: time('starts_at'),
      endsAt: time('ends_at'),
      remindAt: time('remind_at'),
      timezone: value['timezone'] as String?,
      createdAt: time('created_at')!,
      isCancelled: value['cancelled_at'] != null,
      isRead: value['read_at'] != null,
    );
  }
}

class AnnouncementPage {
  final List<Announcement> announcements;
  final int page;
  final int lastPage;

  const AnnouncementPage({
    required this.announcements,
    required this.page,
    required this.lastPage,
  });
}

class AnnouncementRepository {
  final Dio _dio;

  AnnouncementRepository(this._dio);

  Future<AnnouncementPage> list(String tenantId, int page) =>
      _page(tenantId, {'page': page, 'per_page': 15});

  /// Semua acara yang belum mulai, termasuk yang dibatalkan.
  Future<List<Announcement>> upcoming(String tenantId) async {
    final now = DateTime.now();
    final result = <Announcement>[];
    for (var page = 1, last = 1; page <= last; page++) {
      final response = await _page(tenantId, {
        'page': page,
        'per_page': 100,
        'upcoming': 1,
      });
      last = response.lastPage;
      result.addAll(
        response.announcements.where(
          (item) => item.startsAt?.isAfter(now) ?? false,
        ),
      );
    }
    return result;
  }

  Future<AnnouncementPage> _page(
    String tenantId,
    Map<String, int> query,
  ) async {
    final response = await _dio.get<Object?>(
      '/me/announcements',
      queryParameters: query,
      options: _tenant(tenantId),
    );
    final body = response.data;
    final meta = body is Map<String, dynamic> ? body['meta'] : null;
    if (body is! Map<String, dynamic> ||
        body['data'] is! List ||
        meta is! Map<String, dynamic> ||
        meta['current_page'] != query['page'] ||
        meta['last_page'] is! int) {
      throw const FormatException('Invalid announcement list.');
    }
    return AnnouncementPage(
      announcements: (body['data'] as List)
          .map(Announcement.fromJson)
          .toList(growable: false),
      page: meta['current_page'] as int,
      lastPage: meta['last_page'] as int,
    );
  }

  /// Membuka satu pesan dan menandainya sudah dibaca.
  Future<Announcement> read(String tenantId, String id) async {
    final response = await _dio.patch<Object?>(
      '/me/announcements/$id/read',
      options: _tenant(tenantId),
    );
    final body = response.data;
    return Announcement.fromJson(
      body is Map<String, dynamic> ? body['data'] : null,
    );
  }

  static Options _tenant(String tenantId) =>
      Options(headers: {'X-Tenant-ID': tenantId});
}

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/providers/auth_providers.dart';

final organizationRepositoryProvider = Provider<OrganizationRepository>(
  (ref) => OrganizationRepository(ref.watch(apiClientProvider).dio),
);

enum OrganizationKind { department, position }

class OrganizationItem {
  final String id;
  final String code;
  final String name;
  final bool isActive;

  const OrganizationItem({
    required this.id,
    required this.code,
    required this.name,
    required this.isActive,
  });

  factory OrganizationItem.fromJson(Object? value) {
    if (value is! Map<String, dynamic> ||
        value['id'] is! String ||
        (value['id'] as String).isEmpty ||
        value['code'] is! String ||
        value['name'] is! String ||
        value['is_active'] is! bool) {
      throw const FormatException('Invalid organization item.');
    }
    return OrganizationItem(
      id: value['id'] as String,
      code: value['code'] as String,
      name: value['name'] as String,
      isActive: value['is_active'] as bool,
    );
  }
}

class OrganizationPage {
  final List<OrganizationItem> items;
  final int currentPage;
  final int lastPage;
  final int total;

  const OrganizationPage({
    required this.items,
    required this.currentPage,
    required this.lastPage,
    required this.total,
  });
}

class OrganizationRepository {
  final Dio _dio;

  OrganizationRepository(this._dio);

  Future<OrganizationPage> list({
    required String tenantId,
    required OrganizationKind kind,
    required int page,
    required String search,
  }) async {
    final response = await _dio.get<Object?>(
      switch (kind) {
        OrganizationKind.department => '/departments',
        OrganizationKind.position => '/positions',
      },
      queryParameters: {
        'page': page,
        'per_page': 20,
        if (search.isNotEmpty) 'search': search,
      },
      options: Options(headers: {'X-Tenant-ID': tenantId}),
    );
    final body = response.data;
    if (body is! Map<String, dynamic> ||
        body['data'] is! List ||
        body['meta'] is! Map<String, dynamic>) {
      throw const FormatException('Invalid organization response.');
    }
    final data = body['data'] as List;
    final meta = body['meta'] as Map<String, dynamic>;
    final current = meta['current_page'];
    final last = meta['last_page'];
    final total = meta['total'];
    if (current is! int ||
        current != page ||
        current < 1 ||
        last is! int ||
        last < 1 ||
        total is! int ||
        total < 0) {
      throw const FormatException('Invalid organization pagination.');
    }
    return OrganizationPage(
      items: data.map(OrganizationItem.fromJson).toList(growable: false),
      currentPage: current,
      lastPage: last,
      total: total,
    );
  }
}

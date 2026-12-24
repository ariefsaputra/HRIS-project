import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/providers/auth_providers.dart';

final employeeListRepositoryProvider = Provider<EmployeeListRepository>(
  (ref) => EmployeeListRepository(ref.watch(apiClientProvider).dio),
);

class EmployeeListItem {
  final String id;
  final String number;
  final String name;
  final String? email;
  final String status;
  final bool hasPhoto;

  const EmployeeListItem({
    required this.id,
    required this.number,
    required this.name,
    required this.email,
    required this.status,
    required this.hasPhoto,
  });

  factory EmployeeListItem.fromJson(Object? value) {
    if (value is! Map<String, dynamic>) {
      throw const FormatException('Invalid employee.');
    }
    final id = value['id'];
    final number = value['employee_number'];
    final firstName = value['first_name'];
    final lastName = value['last_name'];
    final displayName = value['display_name'];
    final email = value['email'];
    final status = value['status'];
    final hasPhoto = value['has_profile_photo'];
    if (id is! String ||
        id.isEmpty ||
        number is! String ||
        number.isEmpty ||
        firstName is! String ||
        firstName.trim().isEmpty ||
        (lastName != null && lastName is! String) ||
        (displayName != null && displayName is! String) ||
        (email != null && email is! String) ||
        status is! String ||
        status.isEmpty ||
        hasPhoto is! bool) {
      throw const FormatException('Invalid employee fields.');
    }
    final fullName = [
      firstName,
      if (lastName is String) lastName,
    ].where((part) => part.trim().isNotEmpty).join(' ');
    return EmployeeListItem(
      id: id,
      number: number,
      name: displayName is String && displayName.trim().isNotEmpty
          ? displayName
          : fullName,
      email: email as String?,
      status: status,
      hasPhoto: hasPhoto,
    );
  }
}

class EmployeeListPage {
  final List<EmployeeListItem> employees;
  final int currentPage;
  final int lastPage;
  final int total;

  const EmployeeListPage({
    required this.employees,
    required this.currentPage,
    required this.lastPage,
    required this.total,
  });
}

class EmployeeListRepository {
  final Dio _dio;

  EmployeeListRepository(this._dio);

  Future<EmployeeListPage> list({
    required String tenantId,
    required int page,
    required String search,
    String? status,
  }) async {
    final response = await _dio.get<Object?>(
      '/employees',
      queryParameters: {
        'page': page,
        'per_page': 20,
        if (search.isNotEmpty) 'search': search,
        'status': ?status,
      },
      options: Options(headers: {'X-Tenant-ID': tenantId}),
    );
    final body = response.data;
    if (body is! Map<String, dynamic>) {
      throw const FormatException('Invalid employee list response.');
    }
    final data = body['data'];
    final meta = body['meta'];
    if (data is! List || meta is! Map<String, dynamic>) {
      throw const FormatException('Invalid employee list response.');
    }
    final current = meta['current_page'];
    final last = meta['last_page'];
    final total = meta['total'];
    if (current is! int ||
        current < 1 ||
        last is! int ||
        last < 1 ||
        total is! int ||
        total < 0 ||
        current != page) {
      throw const FormatException('Invalid employee pagination.');
    }
    return EmployeeListPage(
      employees: data.map(EmployeeListItem.fromJson).toList(growable: false),
      currentPage: current,
      lastPage: last,
      total: total,
    );
  }
}

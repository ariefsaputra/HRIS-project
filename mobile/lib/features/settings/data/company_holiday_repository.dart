import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/providers/auth_providers.dart';

final companyHolidayRepositoryProvider = Provider<CompanyHolidayRepository>(
  (ref) => CompanyHolidayRepository(ref.watch(apiClientProvider).dio),
);

class CompanyHoliday {
  final String id;
  final DateTime date;
  final String name;

  const CompanyHoliday({
    required this.id,
    required this.date,
    required this.name,
  });
}

class CompanyHolidayRepository {
  final Dio _dio;

  CompanyHolidayRepository(this._dio);

  Future<List<CompanyHoliday>> forYear(String tenantId, int year) async {
    final response = await _dio.get<Object?>(
      '/company-holidays',
      queryParameters: {'year': year},
      options: _tenant(tenantId),
    );
    final body = response.data;
    if (body is! Map<String, dynamic> || body['data'] is! List) {
      throw const FormatException('Invalid holiday list.');
    }
    return (body['data'] as List)
        .map((item) {
          if (item is! Map<String, dynamic> ||
              item['id'] is! String ||
              item['date'] is! String ||
              item['name'] is! String) {
            throw const FormatException('Invalid holiday.');
          }
          return CompanyHoliday(
            id: item['id'] as String,
            date: DateTime.parse(item['date'] as String),
            name: item['name'] as String,
          );
        })
        .toList(growable: false);
  }

  Future<void> save(String tenantId, DateTime date, String name) =>
      _dio.post<Object?>(
        '/company-holidays',
        data: {
          'holidays': [
            {'date': date.toIso8601String().substring(0, 10), 'name': name},
          ],
        },
        options: _tenant(tenantId),
      );

  Future<void> delete(String tenantId, String id) => _dio.delete<Object?>(
    '/company-holidays/${Uri.encodeComponent(id)}',
    options: _tenant(tenantId),
  );

  Options _tenant(String tenantId) =>
      Options(headers: {'X-Tenant-ID': tenantId});
}

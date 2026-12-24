import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/providers/auth_providers.dart';

final employeeCreationRepositoryProvider = Provider<EmployeeCreationRepository>(
  (ref) {
    return EmployeeCreationRepository(ref.watch(apiClientProvider).dio);
  },
);

class EmployeeCreationRepository {
  final Dio _dio;

  EmployeeCreationRepository(this._dio);

  Future<void> create({
    required String tenantId,
    required String employeeNumber,
    required String firstName,
    required String email,
    required String joinDate,
  }) async {
    final response = await _dio.post<Object?>(
      '/employees',
      data: {
        'employee_number': employeeNumber,
        'first_name': firstName,
        'email': email,
        'join_date': joinDate,
      },
      options: Options(headers: {'X-Tenant-ID': tenantId}),
    );
    final body = response.data;
    final data = body is Map<String, dynamic> ? body['data'] : null;
    final id = data is Map<String, dynamic> ? data['id'] : null;
    if (response.statusCode != 201 || id is! String || id.isEmpty) {
      throw const FormatException('Invalid employee creation response.');
    }
  }
}

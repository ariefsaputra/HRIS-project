import 'package:dio/dio.dart';
import '../storage/secure_storage.dart';

class ApiInterceptors extends Interceptor {
  final SecureStorage storage;

  ApiInterceptors(this.storage);

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    try {
      final token = await storage.getToken();
      final tenantId = await storage.getTenantId();

      if (token != null &&
          token.isNotEmpty &&
          !options.headers.containsKey('Authorization')) {
        options.headers['Authorization'] = 'Bearer $token';
      }

      if (tenantId != null &&
          tenantId.isNotEmpty &&
          !options.headers.containsKey('X-Tenant-ID')) {
        options.headers['X-Tenant-ID'] = tenantId;
      }

      options.headers['Accept'] = 'application/json';

      handler.next(options);
    } catch (error) {
      handler.reject(DioException(requestOptions: options, error: error));
    }
  }
}

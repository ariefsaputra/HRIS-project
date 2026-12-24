import 'package:dio/dio.dart';

import '../config/api_config.dart';
import '../storage/secure_storage.dart';
import 'api_interceptors.dart';

class ApiClient {
  late final Dio dio;

  ApiClient(SecureStorage storage) {
    dio = Dio(
      BaseOptions(
        baseUrl: ApiConfig.baseUrl,
        connectTimeout: ApiConfig.connectTimeout,
        receiveTimeout: ApiConfig.receiveTimeout,
        sendTimeout: const Duration(seconds: 30),
        headers: {
          'Accept': 'application/json',
          'Content-Type': 'application/json',
          'Host': 'absensi.test',
        },
      ),
    );

    dio.interceptors.add(ApiInterceptors(storage));
  }
}

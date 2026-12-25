import 'package:absensi/core/config/api_config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('uses the local server unless the build sets an address', () {
    expect(ApiConfig.baseUrl, 'http://127.0.0.1:8080/api/v1');
  });

  test('removes spaces and trailing slashes from the address', () {
    expect(
      ApiConfig.normalizeBaseUrl(' https://hris.example.test/api/v1// '),
      'https://hris.example.test/api/v1',
    );
  });
}

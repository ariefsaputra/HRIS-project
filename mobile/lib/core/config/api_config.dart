class ApiConfig {
  /// Alamat API, termasuk `/api/v1`. Diatur saat build dengan
  /// `--dart-define=API_BASE_URL=https://...`; bawaannya server lokal.
  static final String baseUrl = normalizeBaseUrl(
    const String.fromEnvironment(
      'API_BASE_URL',
      defaultValue: 'http://127.0.0.1:8080/api/v1',
    ),
  );

  static const Duration connectTimeout = Duration(seconds: 30);

  static const Duration receiveTimeout = Duration(seconds: 30);

  /// Path permintaan selalu diawali garis miring.
  static String normalizeBaseUrl(String value) =>
      value.trim().replaceFirst(RegExp(r'/+$'), '');
}

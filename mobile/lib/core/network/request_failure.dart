import 'package:dio/dio.dart';

const _definiteRejections = [400, 401, 403, 404, 409, 422, 429];

/// Menjelaskan kegagalan permintaan yang mengubah data. Kegagalan tanpa
/// jawaban pasti dari server ditandai agar pengguna memeriksa daftar dahulu.
String describeRequestFailure(
  Object error, {
  required Map<String, String> codes,
  required String invalidInput,
}) {
  const uncertain =
      'Hasil pengiriman belum diketahui. Periksa daftar pengajuan sebelum '
      'mengirim ulang.';
  if (error is! DioException) return uncertain;
  final status = error.response?.statusCode;
  if (!_definiteRejections.contains(status)) return uncertain;
  final body = error.response?.data;
  final code = body is Map<String, dynamic> ? body['code'] : null;
  return codes[code] ??
      switch (status) {
        401 => 'Sesi tidak berlaku. Silakan masuk kembali.',
        403 => 'Anda tidak memiliki izin untuk tindakan ini.',
        422 => invalidInput,
        429 => 'Terlalu banyak permintaan. Coba lagi nanti.',
        _ => 'Permintaan ditolak server. Muat ulang lalu coba lagi.',
      };
}

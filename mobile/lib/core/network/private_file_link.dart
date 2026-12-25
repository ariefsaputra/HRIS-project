import 'package:dio/dio.dart';
import 'package:url_launcher/url_launcher.dart';

typedef OpenLink = Future<bool> Function(Uri link);

/// Meminta tautan singkat yang bisa dibuka peramban tanpa token aplikasi.
Future<Uri> createPrivateFileLink(Dio dio, String path, String tenantId) async {
  final response = await dio.post<Object?>(
    path,
    options: Options(headers: {'X-Tenant-ID': tenantId}),
  );
  final body = response.data;
  final data = body is Map<String, dynamic> ? body['data'] : null;
  final url = data is Map<String, dynamic> ? data['url'] : null;
  final link = url is String ? Uri.tryParse(url) : null;
  if (link == null || !const ['http', 'https'].contains(link.scheme)) {
    throw const FormatException('Invalid private file link.');
  }
  return link;
}

/// Membuka berkas lewat peramban. Mengembalikan false bila server menolak
/// atau peramban tidak tersedia.
Future<bool> openPrivateFile(
  Future<Uri> Function() createLink, {
  OpenLink? openLink,
}) async {
  try {
    return await (openLink ?? _launch)(await createLink());
  } catch (_) {
    return false;
  }
}

Future<bool> _launch(Uri link) =>
    launchUrl(link, mode: LaunchMode.externalApplication);

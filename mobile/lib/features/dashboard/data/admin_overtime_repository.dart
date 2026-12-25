import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/report_period.dart';
import '../../../core/widgets/approval_request_list.dart';
import '../../auth/providers/auth_providers.dart';

final adminOvertimeRepositoryProvider = Provider<AdminOvertimeRepository>(
  (ref) => AdminOvertimeRepository(ref.watch(apiClientProvider).dio),
);

class AdminOvertimeRepository implements ApprovalRepository {
  final Dio _dio;

  AdminOvertimeRepository(this._dio);

  @override
  Future<ApprovalRequestPage> list({
    required String tenantId,
    required int page,
  }) async {
    final response = await _dio.get<Object?>(
      '/overtime/requests',
      queryParameters: {'page': page, 'per_page': 20},
      options: Options(headers: {'X-Tenant-ID': tenantId}),
    );
    return ApprovalRequestPage.fromJson(response.data, page, _parse);
  }

  @override
  Future<void> decide({
    required String tenantId,
    required String requestId,
    String? rejectionReason,
  }) => _dio.post<Object?>(
    '/overtime/requests/$requestId/decision',
    data: {
      'decision': rejectionReason == null ? 'approve' : 'reject',
      'reason': ?rejectionReason,
    },
    options: Options(headers: {'X-Tenant-ID': tenantId}),
  );

  static ApprovalRequest _parse(Object? value) {
    if (value is! Map<String, dynamic> ||
        value['planned_start_at'] is! String ||
        value['planned_end_at'] is! String) {
      throw const FormatException('Invalid overtime request.');
    }
    final start = DateTime.parse(value['planned_start_at'] as String).toLocal();
    final end = DateTime.parse(value['planned_end_at'] as String).toLocal();
    return ApprovalRequest.fromJson(
      value,
      detail: '${_moment(start)} – ${_moment(end)}',
    );
  }

  static String _moment(DateTime time) =>
      '${formatReportDate(time)} '
      '${time.hour.toString().padLeft(2, '0')}.'
      '${time.minute.toString().padLeft(2, '0')}';
}

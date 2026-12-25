import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/report_period.dart';
import '../../../core/widgets/approval_request_list.dart';
import '../../auth/providers/auth_providers.dart';

final adminLeaveRepositoryProvider = Provider<AdminLeaveRepository>(
  (ref) => AdminLeaveRepository(ref.watch(apiClientProvider).dio),
);

class AdminLeaveRepository implements ApprovalRepository {
  final Dio _dio;

  AdminLeaveRepository(this._dio);

  @override
  Future<ApprovalRequestPage> list({
    required String tenantId,
    required int page,
  }) async {
    final response = await _dio.get<Object?>(
      '/leave/requests',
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
    '/leave/requests/$requestId/decision',
    data: {
      'decision': rejectionReason == null ? 'approve' : 'reject',
      'reason': ?rejectionReason,
    },
    options: Options(headers: {'X-Tenant-ID': tenantId}),
  );

  static ApprovalRequest _parse(Object? value) {
    if (value is! Map<String, dynamic> ||
        value['leave_type'] is! Map<String, dynamic> ||
        value['start_date'] is! String ||
        value['end_date'] is! String) {
      throw const FormatException('Invalid leave request.');
    }
    final type = (value['leave_type'] as Map<String, dynamic>)['name'];
    if (type is! String) throw const FormatException('Invalid leave type.');
    final start = DateTime.parse(value['start_date'] as String);
    final end = DateTime.parse(value['end_date'] as String);
    return ApprovalRequest.fromJson(
      value,
      detail:
          '$type\n${formatReportDate(start)}'
          '${end == start ? '' : ' – ${formatReportDate(end)}'}',
    );
  }
}

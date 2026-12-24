import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/providers/auth_providers.dart';

final adminSettingsRepositoryProvider = Provider<AdminSettingsRepository>(
  (ref) => AdminSettingsRepository(ref.watch(apiClientProvider).dio),
);

class AdminSettings {
  final String? companyName;
  final String? legalName;
  final String? companyCode;
  final String? timezone;
  final num gpsAccuracy;
  final int captureFreshness;
  final int earlyClockIn;
  final int lateCutoff;
  final int missingClockOutGrace;
  final int selfieMaxBytes;

  const AdminSettings({
    required this.companyName,
    required this.legalName,
    required this.companyCode,
    required this.timezone,
    required this.gpsAccuracy,
    required this.captureFreshness,
    required this.earlyClockIn,
    required this.lateCutoff,
    required this.missingClockOutGrace,
    required this.selfieMaxBytes,
  });
}

class AdminSettingsRepository {
  final Dio _dio;

  AdminSettingsRepository(this._dio);

  Future<AdminSettings> read(String tenantId) async {
    final options = Options(headers: {'X-Tenant-ID': tenantId});
    final companyResponse = await _dio.get<Object?>(
      '/company-profile',
      options: options,
    );
    final policyResponse = await _dio.get<Object?>(
      '/attendance/settings',
      options: options,
    );
    final companyBody = companyResponse.data;
    final policyBody = policyResponse.data;
    if (companyBody is! Map<String, dynamic> ||
        companyBody['data'] is! Map<String, dynamic> ||
        policyBody is! Map<String, dynamic> ||
        policyBody['data'] is! Map<String, dynamic>) {
      throw const FormatException('Invalid settings response.');
    }
    final company = companyBody['data'] as Map<String, dynamic>;
    final policy = policyBody['data'] as Map<String, dynamic>;
    for (final field in [
      'company_name',
      'legal_name',
      'company_code',
      'timezone',
    ]) {
      if (!company.containsKey(field) ||
          (company[field] != null && company[field] is! String)) {
        throw const FormatException('Invalid company profile.');
      }
    }
    final gps = policy['max_gps_accuracy_meters'];
    final capture = policy['capture_freshness_seconds'];
    final early = policy['early_clock_in_minutes'];
    final late = policy['late_clock_in_cutoff_minutes'];
    final grace = policy['missing_clock_out_grace_minutes'];
    final selfie = policy['selfie_max_bytes'];
    if (gps is! num ||
        capture is! int ||
        early is! int ||
        late is! int ||
        grace is! int ||
        selfie is! int) {
      throw const FormatException('Invalid attendance settings.');
    }
    return AdminSettings(
      companyName: company['company_name'] as String?,
      legalName: company['legal_name'] as String?,
      companyCode: company['company_code'] as String?,
      timezone: company['timezone'] as String?,
      gpsAccuracy: gps,
      captureFreshness: capture,
      earlyClockIn: early,
      lateCutoff: late,
      missingClockOutGrace: grace,
      selfieMaxBytes: selfie,
    );
  }
}

import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:absensi/core/theme/app_icons.dart';

import '../theme/app_colors.dart';
import '../theme/app_typography.dart';

class SelfServiceRequest {
  final String id;
  final String title;
  final String period;
  final String reason;
  final String status;
  final int? currentStep;
  final int stepCount;
  final String? rejectionReason;
  final bool canCancel;

  const SelfServiceRequest({
    required this.id,
    required this.title,
    required this.period,
    required this.reason,
    required this.status,
    required this.currentStep,
    required this.stepCount,
    required this.rejectionReason,
    required this.canCancel,
  });
}

class SelfServiceRequestPage {
  final List<SelfServiceRequest> requests;
  final int page;
  final int lastPage;
  final int total;

  const SelfServiceRequestPage({
    required this.requests,
    required this.page,
    required this.lastPage,
    required this.total,
  });

  /// Membaca respons berhalaman Laravel dan memastikan halamannya sesuai.
  factory SelfServiceRequestPage.fromJson(
    Object? body,
    int page,
    SelfServiceRequest Function(Object? value) parse,
  ) {
    if (body is! Map<String, dynamic> ||
        body['data'] is! List ||
        body['meta'] is! Map<String, dynamic>) {
      throw const FormatException('Invalid request list.');
    }
    final meta = body['meta'] as Map<String, dynamic>;
    final last = meta['last_page'];
    final total = meta['total'];
    if (meta['current_page'] != page ||
        last is! int ||
        last < 1 ||
        total is! int ||
        total < 0) {
      throw const FormatException('Invalid request pagination.');
    }
    return SelfServiceRequestPage(
      requests: (body['data'] as List).map(parse).toList(growable: false),
      page: page,
      lastPage: last,
      total: total,
    );
  }
}

/// Tahap berjalan dan alasan penolakan dari `approval_steps`.
({int? current, int count, String? rejection}) readApprovalSteps(
  Map<String, dynamic> json,
) {
  final steps = json['approval_steps'];
  final current = json['current_approval_step'];
  if (steps is! List || current is! int?) {
    throw const FormatException('Invalid approval steps.');
  }
  String? rejection;
  for (final step in steps) {
    if (step is! Map<String, dynamic>) {
      throw const FormatException('Invalid approval step.');
    }
    if (step['status'] == 'rejected') {
      rejection = step['decision_reason'] as String?;
    }
  }
  return (current: current, count: steps.length, rejection: rejection);
}

class SelfServiceRequestList extends StatefulWidget {
  final String noun;
  final Future<SelfServiceRequestPage> Function(int page) load;
  final Future<void> Function(String id) cancel;
  final String Function(Object error) describeCancelFailure;

  const SelfServiceRequestList({
    super.key,
    required this.noun,
    required this.load,
    required this.cancel,
    required this.describeCancelFailure,
  });

  @override
  State<SelfServiceRequestList> createState() => SelfServiceRequestListState();
}

class SelfServiceRequestListState extends State<SelfServiceRequestList> {
  SelfServiceRequestPage? _result;
  String? _error;
  String? _cancelError;
  String? _cancellingId;
  bool _loading = false;
  int _requestId = 0;
  int _page = 1;

  @override
  void initState() {
    super.initState();
    _load(1);
  }

  void reload() {
    _cancelError = null;
    _load(1);
  }

  Future<void> _load(int page) async {
    final requestId = ++_requestId;
    setState(() {
      _page = page;
      _loading = true;
      _result = null;
      _error = null;
    });
    String? error;
    SelfServiceRequestPage? result;
    try {
      result = await widget.load(page);
    } on DioException catch (exception) {
      error = switch (exception.response?.statusCode) {
        401 => 'Sesi tidak berlaku. Silakan masuk kembali.',
        403 || 404 =>
          'Akun Anda belum tertaut ke data karyawan aktif. Hubungi administrator.',
        429 => 'Terlalu banyak permintaan. Coba lagi nanti.',
        _ => 'Pengajuan gagal dimuat. Periksa koneksi dan coba lagi.',
      };
    } on FormatException {
      error = 'Respons server tidak valid.';
    }
    if (!mounted || requestId != _requestId) return;
    setState(() {
      _loading = false;
      _result = result;
      _error = error;
    });
  }

  Future<void> _cancel(SelfServiceRequest request) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Batalkan pengajuan ${widget.noun}?'),
        content: Text('${request.title}\n${request.period}'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Kembali'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Ya, batalkan'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted || _cancellingId != null) return;
    setState(() {
      _cancellingId = request.id;
      _cancelError = null;
    });
    String? error;
    try {
      await widget.cancel(request.id);
    } catch (exception) {
      error = widget.describeCancelFailure(exception);
    }
    if (!mounted) return;
    setState(() {
      _cancellingId = null;
      _cancelError = error;
    });
    await _load(_page);
  }

  @override
  Widget build(BuildContext context) {
    final result = _result;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Riwayat pengajuan',
          style: TextStyle(
            fontFamily: AppTypography.headingFont,
            color: AppColors.textPrimary,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 14),
        if (_cancelError != null) ...[
          Text(_cancelError!, style: const TextStyle(color: AppColors.error)),
          const SizedBox(height: 12),
        ],
        if (_loading)
          const Center(child: CircularProgressIndicator())
        else if (_error != null) ...[
          Text(_error!),
          TextButton(
            onPressed: () => _load(_page),
            child: const Text('Coba lagi'),
          ),
        ] else if (result != null) ...[
          if (result.requests.isEmpty)
            Text('Belum ada pengajuan ${widget.noun}.')
          else
            for (final request in result.requests)
              _RequestCard(
                request: request,
                cancelling: _cancellingId == request.id,
                onCancel: request.canCancel && _cancellingId == null
                    ? () => _cancel(request)
                    : null,
              ),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text('${result.total} pengajuan · Halaman ${result.page}'),
              Wrap(
                children: [
                  TextButton(
                    onPressed: result.page > 1
                        ? () => _load(result.page - 1)
                        : null,
                    child: const Text('Sebelumnya'),
                  ),
                  TextButton(
                    onPressed: result.page < result.lastPage
                        ? () => _load(result.page + 1)
                        : null,
                    child: const Text('Berikutnya'),
                  ),
                ],
              ),
            ],
          ),
          TextButton.icon(
            onPressed: reload,
            icon: const Icon(AppIcons.refreshRounded),
            label: const Text('Muat ulang'),
          ),
        ],
      ],
    );
  }
}

class _RequestCard extends StatelessWidget {
  final SelfServiceRequest request;
  final bool cancelling;
  final VoidCallback? onCancel;

  const _RequestCard({
    required this.request,
    required this.cancelling,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    final (label, color, background) = switch (request.status) {
      'pending' => (
        'Menunggu',
        const Color(0xFF9A681A),
        AppColors.warningBackground,
      ),
      'approved' => (
        'Disetujui',
        AppColors.primary,
        AppColors.successBackground,
      ),
      'rejected' => (
        'Ditolak',
        const Color(0xFFB42318),
        AppColors.errorBackground,
      ),
      'cancelled' => (
        'Dibatalkan',
        AppColors.textSecondary,
        AppColors.surfaceVariant,
      ),
      _ => (request.status, AppColors.textSecondary, AppColors.surfaceVariant),
    };
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  request.title,
                  style: const TextStyle(
                    fontFamily: AppTypography.headingFont,
                    color: AppColors.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: background,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  label,
                  style: TextStyle(
                    color: color,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(request.period, style: const TextStyle(fontSize: 13)),
          const SizedBox(height: 6),
          Text(
            request.reason,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12,
              height: 1.5,
            ),
          ),
          if (request.currentStep != null && request.stepCount > 1) ...[
            const SizedBox(height: 6),
            Text(
              'Persetujuan tahap ${request.currentStep} dari '
              '${request.stepCount}',
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12,
              ),
            ),
          ],
          if (request.rejectionReason != null) ...[
            const SizedBox(height: 6),
            Text(
              'Alasan penolakan: ${request.rejectionReason}',
              style: const TextStyle(color: Color(0xFFB42318), fontSize: 12),
            ),
          ],
          if (request.canCancel)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: onCancel,
                child: Text(cancelling ? 'Membatalkan...' : 'Batalkan'),
              ),
            ),
        ],
      ),
    );
  }
}

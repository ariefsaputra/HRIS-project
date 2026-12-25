import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:absensi/core/theme/app_icons.dart';

import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import 'app_badge.dart';
import 'app_card.dart';
import 'app_loading.dart';
import 'load_failure.dart';
import 'page_parts.dart';
import 'reveal.dart';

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
        const SectionTitle('Riwayat pengajuan'),
        const SizedBox(height: 14),
        if (_cancelError != null) ...[
          InlineNotice.error(_cancelError!),
          const SizedBox(height: 12),
        ],
        if (_loading)
          const AppSkeleton()
        else if (_error != null)
          LoadFailure(message: _error!, onRetry: () => _load(_page))
        else if (result != null) ...[
          if (result.requests.isEmpty)
            EmptyState(
              'Belum ada pengajuan ${widget.noun}.',
              icon: AppIcons.eventNoteOutlined,
            )
          else
            for (final (index, request) in result.requests.indexed)
              Reveal(
                index: index,
                child: _RequestCard(
                  request: request,
                  cancelling: _cancellingId == request.id,
                  onCancel: request.canCancel && _cancellingId == null
                      ? () => _cancel(request)
                      : null,
                ),
              ),
          ListPager(
            summary: '${result.total} pengajuan',
            page: result.page,
            lastPage: result.lastPage,
            onPage: _load,
            onReload: reload,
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
    final label = switch (request.status) {
      'pending' => 'Menunggu',
      'approved' => 'Disetujui',
      'rejected' => 'Ditolak',
      'cancelled' => 'Dibatalkan',
      _ => request.status,
    };
    return AppCard(
      margin: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(request.title, style: AppTypography.cardTitle),
              ),
              const SizedBox(width: 12),
              StatusBadge(label, tone: requestTone(request.status)),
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
              style: const TextStyle(color: AppColors.errorDeep, fontSize: 12),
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

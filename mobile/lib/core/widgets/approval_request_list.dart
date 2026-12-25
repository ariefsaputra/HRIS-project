import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:absensi/core/theme/app_icons.dart';

import '../network/request_failure.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import 'self_service_request_list.dart';

class ApprovalRequest {
  final String id;
  final String employeeName;
  final String employeeNumber;
  final String detail;
  final String reason;
  final String status;
  final int? currentStep;
  final int stepCount;
  final String? rejectionReason;
  final bool canDecide;

  const ApprovalRequest({
    required this.id,
    required this.employeeName,
    required this.employeeNumber,
    required this.detail,
    required this.reason,
    required this.status,
    required this.currentStep,
    required this.stepCount,
    required this.rejectionReason,
    required this.canDecide,
  });

  /// Membaca bagian yang sama pada pengajuan cuti dan lembur.
  factory ApprovalRequest.fromJson(Object? value, {required String detail}) {
    if (value is! Map<String, dynamic> ||
        value['id'] is! String ||
        value['employee'] is! Map<String, dynamic> ||
        value['reason'] is! String ||
        value['status'] is! String ||
        value['can_decide'] is! bool) {
      throw const FormatException('Invalid approval request.');
    }
    final employee = value['employee'] as Map<String, dynamic>;
    if (employee['name'] is! String || employee['employee_number'] is! String) {
      throw const FormatException('Invalid approval request employee.');
    }
    final steps = readApprovalSteps(value);
    return ApprovalRequest(
      id: value['id'] as String,
      employeeName: employee['name'] as String,
      employeeNumber: employee['employee_number'] as String,
      detail: detail,
      reason: value['reason'] as String,
      status: value['status'] as String,
      currentStep: steps.current,
      stepCount: steps.count,
      rejectionReason: steps.rejection,
      canDecide: value['can_decide'] as bool,
    );
  }
}

class ApprovalRequestPage {
  final List<ApprovalRequest> requests;
  final int page;
  final int lastPage;
  final int total;

  const ApprovalRequestPage({
    required this.requests,
    required this.page,
    required this.lastPage,
    required this.total,
  });

  factory ApprovalRequestPage.fromJson(
    Object? body,
    int page,
    ApprovalRequest Function(Object? value) parse,
  ) {
    final meta = body is Map<String, dynamic> ? body['meta'] : null;
    if (body is! Map<String, dynamic> ||
        body['data'] is! List ||
        meta is! Map<String, dynamic>) {
      throw const FormatException('Invalid approval list.');
    }
    final last = meta['last_page'];
    final total = meta['total'];
    if (meta['current_page'] != page ||
        last is! int ||
        last < 1 ||
        total is! int ||
        total < 0) {
      throw const FormatException('Invalid approval pagination.');
    }
    return ApprovalRequestPage(
      requests: (body['data'] as List).map(parse).toList(growable: false),
      page: page,
      lastPage: last,
      total: total,
    );
  }
}

abstract interface class ApprovalRepository {
  Future<ApprovalRequestPage> list({
    required String tenantId,
    required int page,
  });

  /// Menyetujui bila [rejectionReason] kosong, atau menolak dengan alasan itu.
  Future<void> decide({
    required String tenantId,
    required String requestId,
    String? rejectionReason,
  });
}

/// Daftar pengajuan untuk admin. Tombol keputusan hanya muncul pada pengajuan
/// yang menurut server sedang menunggu pengguna ini.
class ApprovalRequestList extends StatefulWidget {
  final String tenantId;
  final String noun;
  final bool isOwner;
  final ApprovalRepository repository;

  const ApprovalRequestList({
    super.key,
    required this.tenantId,
    required this.noun,
    required this.isOwner,
    required this.repository,
  });

  @override
  State<ApprovalRequestList> createState() => _ApprovalRequestListState();
}

class _ApprovalRequestListState extends State<ApprovalRequestList> {
  ApprovalRequestPage? _result;
  String? _error;
  String? _decisionError;
  String? _decidingId;
  bool _loading = false;
  int _requestId = 0;
  int _page = 1;

  @override
  void initState() {
    super.initState();
    _load(1);
  }

  @override
  void didUpdateWidget(covariant ApprovalRequestList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tenantId != widget.tenantId ||
        oldWidget.repository != widget.repository) {
      _decisionError = null;
      _load(1);
    }
  }

  Future<void> _load(int page) async {
    final requestId = ++_requestId;
    setState(() {
      _page = page;
      _loading = true;
      _result = null;
      _error = null;
    });
    ApprovalRequestPage? result;
    String? error;
    try {
      result = await widget.repository.list(
        tenantId: widget.tenantId,
        page: page,
      );
    } on DioException catch (exception) {
      error = switch (exception.response?.statusCode) {
        401 => 'Sesi tidak berlaku. Silakan masuk kembali.',
        403 => 'Anda tidak memiliki izin melihat ${widget.noun}.',
        400 || 404 => 'Tenant tidak tersedia. Periksa kembali akses Anda.',
        429 => 'Terlalu banyak permintaan. Coba lagi nanti.',
        _ =>
          'Daftar ${widget.noun} gagal dimuat. Periksa koneksi dan coba lagi.',
      };
    } on FormatException {
      error = 'Respons ${widget.noun} tidak valid.';
    }
    if (!mounted || requestId != _requestId) return;
    setState(() {
      _loading = false;
      _result = result;
      _error = error;
    });
  }

  Future<void> _decide(ApprovalRequest request, {required bool approve}) async {
    final decision = await showDialog<({String? rejection})>(
      context: context,
      builder: (context) => _DecisionDialog(
        request: request,
        noun: widget.noun,
        approve: approve,
      ),
    );
    if (decision == null || !mounted || _decidingId != null) return;
    setState(() {
      _decidingId = request.id;
      _decisionError = null;
    });
    String? error;
    try {
      await widget.repository.decide(
        tenantId: widget.tenantId,
        requestId: request.id,
        rejectionReason: decision.rejection,
      );
    } catch (exception) {
      const decided = 'Pengajuan ini sudah diputuskan atau dibatalkan.';
      error = describeRequestFailure(
        exception,
        codes: const {
          'LEAVE_REQUEST_NOT_PENDING': decided,
          'OVERTIME_NOT_PENDING': decided,
          'NOT_CURRENT_APPROVER':
              'Pengajuan ini sedang menunggu keputusan owner lain.',
        },
        invalidInput: 'Keputusan ditolak server. Periksa alasannya.',
      );
    }
    if (!mounted) return;
    setState(() {
      _decidingId = null;
      _decisionError = error;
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
          'Daftar pengajuan',
          style: TextStyle(
            fontFamily: AppTypography.headingFont,
            color: AppColors.textPrimary,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          widget.isOwner
              ? 'Anda dapat memutuskan pengajuan yang menunggu giliran Anda.'
              : 'HR dapat melihat pengajuan. Keputusan hanya untuk owner.',
          style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
        ),
        const SizedBox(height: 14),
        if (_decisionError != null) ...[
          Text(_decisionError!, style: const TextStyle(color: AppColors.error)),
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
            for (final request in result.requests) _card(request),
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
            onPressed: () => _load(1),
            icon: const Icon(AppIcons.refreshRounded),
            label: const Text('Muat ulang'),
          ),
        ],
      ],
    );
  }

  Widget _card(ApprovalRequest request) {
    const muted = TextStyle(color: AppColors.textSecondary, fontSize: 12);
    final status = switch (request.status) {
      'pending' => 'Menunggu',
      'approved' => 'Disetujui',
      'rejected' => 'Ditolak',
      'cancelled' => 'Dibatalkan',
      _ => request.status,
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
          Text(
            request.employeeName,
            style: const TextStyle(
              fontFamily: AppTypography.headingFont,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          Text('${request.employeeNumber} · $status', style: muted),
          const SizedBox(height: 6),
          Text(request.detail, style: const TextStyle(fontSize: 13)),
          const SizedBox(height: 6),
          Text(request.reason, style: muted),
          if (request.currentStep != null && request.stepCount > 1)
            Text(
              'Persetujuan tahap ${request.currentStep} dari '
              '${request.stepCount}',
              style: muted,
            ),
          if (request.rejectionReason != null)
            Text(
              'Alasan penolakan: ${request.rejectionReason}',
              style: const TextStyle(color: Color(0xFFB42318), fontSize: 12),
            ),
          if (widget.isOwner && request.canDecide) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton(
                  onPressed: _decidingId == null
                      ? () => _decide(request, approve: true)
                      : null,
                  child: Text(
                    _decidingId == request.id ? 'Menyimpan...' : 'Setujui',
                  ),
                ),
                OutlinedButton(
                  onPressed: _decidingId == null
                      ? () => _decide(request, approve: false)
                      : null,
                  child: const Text('Tolak'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _DecisionDialog extends StatefulWidget {
  final ApprovalRequest request;
  final String noun;
  final bool approve;

  const _DecisionDialog({
    required this.request,
    required this.noun,
    required this.approve,
  });

  @override
  State<_DecisionDialog> createState() => _DecisionDialogState();
}

class _DecisionDialogState extends State<_DecisionDialog> {
  final _reason = TextEditingController();
  bool _missingReason = false;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  void _submit() {
    final reason = _reason.text.trim();
    if (!widget.approve && reason.isEmpty) {
      setState(() => _missingReason = true);
      return;
    }
    Navigator.of(context).pop((rejection: widget.approve ? null : reason));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: Text(
        '${widget.approve ? 'Setujui' : 'Tolak'} pengajuan ${widget.noun}?',
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('${widget.request.employeeName}\n${widget.request.detail}'),
          if (!widget.approve) ...[
            const SizedBox(height: 14),
            TextField(
              controller: _reason,
              maxLength: 2000,
              minLines: 2,
              maxLines: 4,
              decoration: InputDecoration(
                labelText: 'Alasan penolakan',
                errorText: _missingReason ? 'Alasan wajib diisi.' : null,
              ),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Kembali'),
        ),
        TextButton(
          onPressed: _submit,
          child: Text(widget.approve ? 'Ya, setujui' : 'Ya, tolak'),
        ),
      ],
    );
  }
}

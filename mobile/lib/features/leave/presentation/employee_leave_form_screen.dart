import 'package:material_ui/material_ui.dart';
import 'package:absensi/core/theme/app_icons.dart';

import '../../../core/network/request_failure.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/report_period.dart';
import '../../../core/widgets/picker_form_field.dart';
import '../../../core/widgets/self_service_request_scaffold.dart';
import '../../tenant/models/tenant_model.dart';
import '../data/employee_leave_repository.dart';

class EmployeeLeaveFormScreen extends StatefulWidget {
  final TenantModel tenant;
  final EmployeeLeaveRepository repository;

  const EmployeeLeaveFormScreen({
    super.key,
    required this.tenant,
    required this.repository,
  });

  @override
  State<EmployeeLeaveFormScreen> createState() =>
      _EmployeeLeaveFormScreenState();
}

class _EmployeeLeaveFormScreenState extends State<EmployeeLeaveFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _reason = TextEditingController();
  late Future<EmployeeLeaveOptions> _options;
  EmployeeLeaveType? _type;
  DateTimeRange? _range;
  int? _chargedDays;
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  void _load() {
    _options = widget.repository.options(widget.tenant.id);
  }

  Future<void> _pickRange() async {
    final now = DateTime.now();
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 2, 12, 31),
      initialDateRange: _range,
    );
    if (!mounted || range == null) return;
    setState(() {
      _range = range;
      _chargedDays = null;
    });
    int? days;
    try {
      days = await widget.repository.chargedDays(
        tenantId: widget.tenant.id,
        startDate: range.start,
        endDate: range.end,
      );
    } catch (_) {
      // Perkiraan ini opsional; server tetap menghitung saat pengajuan.
    }
    if (mounted && _range == range) setState(() => _chargedDays = days);
  }

  Future<void> _submit() async {
    if (_submitting || !_formKey.currentState!.validate()) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    String? error;
    try {
      await widget.repository.create(
        tenantId: widget.tenant.id,
        leaveTypeId: _type!.id,
        startDate: _range!.start,
        endDate: _range!.end,
        reason: _reason.text.trim(),
      );
    } catch (exception) {
      error = describeRequestFailure(
        exception,
        codes: const {
          'LEAVE_REQUEST_OVERLAP':
              'Tanggal ini bertabrakan dengan pengajuan cuti Anda yang masih '
              'menunggu atau sudah disetujui.',
          'INSUFFICIENT_LEAVE_BALANCE': 'Sisa saldo cuti tidak mencukupi.',
          'LEAVE_NO_WORKING_DAYS': 'Tanggal ini tidak memuat hari kerja Anda.',
          'LEAVE_BALANCE_CROSS_YEAR':
              'Cuti bersaldo tidak dapat melewati pergantian tahun. Ajukan '
              'terpisah untuk setiap tahun.',
          'APPROVAL_WORKFLOW_NOT_CONFIGURED':
              'Alur persetujuan cuti belum diatur. Hubungi administrator.',
          'APPROVER_NOT_ACTIVE':
              'Pemberi persetujuan cuti sedang tidak aktif. Hubungi '
              'administrator.',
          'LEAVE_TYPE_NOT_FOUND': 'Jenis cuti ini sudah tidak tersedia.',
          'EMPLOYEE_NOT_LINKED':
              'Akun Anda belum tertaut ke data karyawan. Hubungi administrator.',
          'EMPLOYEE_NOT_ACTIVE': 'Status karyawan Anda tidak aktif.',
        },
        invalidInput: 'Data ditolak. Periksa kembali isian Anda.',
      );
    }
    if (!mounted) return;
    setState(() {
      _submitting = false;
      _error = error;
    });
    if (error == null) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_submitting,
      child: SelfServiceRequestScaffold(
        title: 'Ajukan cuti',
        description:
            'Cuti bersaldo hanya memotong hari kerja Anda. Hari libur dan akhir '
            'pekan tidak memotong saldo.',
        children: [
          FutureBuilder<EmployeeLeaveOptions>(
            future: _options,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return Column(
                  children: [
                    const Text('Jenis cuti tidak dapat dimuat.'),
                    TextButton(
                      onPressed: () => setState(_load),
                      child: const Text('Coba lagi'),
                    ),
                  ],
                );
              }
              final options = snapshot.requireData;
              if (options.types.isEmpty) {
                return const Text(
                  'Belum ada jenis cuti yang dapat diajukan. Hubungi '
                  'administrator.',
                );
              }
              return _form(options);
            },
          ),
        ],
      ),
    );
  }

  Widget _form(EmployeeLeaveOptions options) {
    final range = _range;
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DropdownButtonFormField<EmployeeLeaveType>(
            initialValue: _type,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Jenis cuti'),
            items: [
              for (final type in options.types)
                DropdownMenuItem(
                  value: type,
                  child: Text(type.name, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: _submitting
                ? null
                : (value) => setState(() => _type = value),
            validator: (value) => value == null ? 'Pilih jenis cuti.' : null,
          ),
          const SizedBox(height: 14),
          PickerFormField(
            label: 'Tanggal cuti',
            value: range == null
                ? null
                : '${formatReportDate(range.start)} – '
                      '${formatReportDate(range.end)}',
            icon: AppIcons.dateRangeRounded,
            validator: () => _range == null ? 'Pilih tanggal cuti.' : null,
            onTap: _submitting ? null : _pickRange,
          ),
          if (range != null) ...[
            const SizedBox(height: 8),
            Text(
              _balanceText(options, range),
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12,
                height: 1.5,
              ),
            ),
          ],
          const SizedBox(height: 14),
          TextFormField(
            controller: _reason,
            enabled: !_submitting,
            minLines: 3,
            maxLines: 6,
            maxLength: 2000,
            decoration: const InputDecoration(
              labelText: 'Alasan',
              alignLabelWithHint: true,
            ),
            validator: (value) =>
                (value?.trim() ?? '').isEmpty ? 'Alasan wajib diisi.' : null,
          ),
          const SizedBox(height: 14),
          if (_error != null) ...[
            Text(_error!, style: const TextStyle(color: AppColors.error)),
            const SizedBox(height: 12),
          ],
          FilledButton(
            onPressed: _submitting ? null : _submit,
            child: Text(_submitting ? 'Mengirim...' : 'Kirim pengajuan'),
          ),
        ],
      ),
    );
  }

  String _balanceText(EmployeeLeaveOptions options, DateTimeRange range) {
    final days = '${leaveCalendarDays(range.start, range.end)} hari kalender';
    final type = _type;
    if (type == null || !type.tracksBalance) return days;
    if (range.start.year != range.end.year) {
      return '$days. Cuti bersaldo tidak dapat melewati pergantian tahun.';
    }
    final available = options.availableDays(type.id, range.start.year);
    final charged = _chargedDays == null
        ? ''
        : ' Memotong saldo $_chargedDays hari.';
    return available == null
        ? '$days.$charged Saldo ${range.start.year} belum diatur.'
        : '$days.$charged Sisa saldo ${range.start.year}: $available hari.';
  }
}

import 'package:material_ui/material_ui.dart';
import 'package:absensi/core/theme/app_icons.dart';

import '../../../core/network/request_failure.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/report_period.dart';
import '../../../core/widgets/picker_form_field.dart';
import '../../../core/widgets/self_service_request_scaffold.dart';
import '../../tenant/models/tenant_model.dart';
import '../data/employee_overtime_repository.dart';

class EmployeeOvertimeFormScreen extends StatefulWidget {
  final TenantModel tenant;
  final EmployeeOvertimeRepository repository;

  const EmployeeOvertimeFormScreen({
    super.key,
    required this.tenant,
    required this.repository,
  });

  @override
  State<EmployeeOvertimeFormScreen> createState() =>
      _EmployeeOvertimeFormScreenState();
}

class _EmployeeOvertimeFormScreenState
    extends State<EmployeeOvertimeFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _reason = TextEditingController();
  DateTime? _date;
  TimeOfDay? _startTime;
  TimeOfDay? _endTime;
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  /// Jam selesai yang lebih awal dari jam mulai berarti hari berikutnya.
  ({DateTime start, DateTime end})? get _interval {
    final date = _date;
    final from = _startTime;
    final to = _endTime;
    if (date == null || from == null || to == null || from == to) return null;
    final nextDay = to.hour * 60 + to.minute < from.hour * 60 + from.minute
        ? 1
        : 0;
    return (
      start: DateTime(date.year, date.month, date.day, from.hour, from.minute),
      end: DateTime(
        date.year,
        date.month,
        date.day + nextDay,
        to.hour,
        to.minute,
      ),
    );
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: _date ?? now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 2, 12, 31),
    );
    if (mounted && date != null) setState(() => _date = date);
  }

  Future<TimeOfDay?> _pickTime(TimeOfDay? initial) => showTimePicker(
    context: context,
    initialTime: initial ?? const TimeOfDay(hour: 17, minute: 0),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
      child: child!,
    ),
  );

  Future<void> _pickStart() async {
    final time = await _pickTime(_startTime);
    if (mounted && time != null) setState(() => _startTime = time);
  }

  Future<void> _pickEnd() async {
    final time = await _pickTime(_endTime ?? _startTime);
    if (mounted && time != null) setState(() => _endTime = time);
  }

  Future<void> _submit() async {
    if (_submitting || !_formKey.currentState!.validate()) return;
    final interval = _interval!;
    setState(() {
      _submitting = true;
      _error = null;
    });
    String? error;
    try {
      await widget.repository.create(
        tenantId: widget.tenant.id,
        start: interval.start,
        end: interval.end,
        reason: _reason.text.trim(),
      );
    } catch (exception) {
      error = describeRequestFailure(
        exception,
        codes: const {
          'OVERTIME_OVERLAP':
              'Waktu ini bertabrakan dengan lembur Anda yang masih menunggu '
              'atau sudah disetujui.',
          'OVERTIME_WORKFLOW_NOT_CONFIGURED':
              'Alur persetujuan lembur belum diatur. Hubungi administrator.',
          'INVALID_APPROVER':
              'Pemberi persetujuan lembur sedang tidak aktif. Hubungi '
              'administrator.',
          'EMPLOYEE_NOT_LINKED':
              'Akun Anda belum tertaut ke data karyawan aktif. Hubungi '
              'administrator.',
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

  static String? _formatTime(TimeOfDay? time) => time == null
      ? null
      : '${time.hour.toString().padLeft(2, '0')}.'
            '${time.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final date = _date;
    final interval = _interval;
    return PopScope(
      canPop: !_submitting,
      child: SelfServiceRequestScaffold(
        title: 'Ajukan lembur',
        description:
            'Isi rencana waktu lembur. Persetujuan tidak otomatis mencatat '
            'absensi atau menghitung upah lembur.',
        children: [
          Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PickerFormField(
                  label: 'Tanggal mulai',
                  value: date == null ? null : formatReportDate(date),
                  icon: AppIcons.calendarMonthOutlined,
                  validator: () => _date == null ? 'Pilih tanggal.' : null,
                  onTap: _submitting ? null : _pickDate,
                ),
                const SizedBox(height: 14),
                PickerFormField(
                  label: 'Jam mulai',
                  value: _formatTime(_startTime),
                  icon: AppIcons.scheduleRounded,
                  validator: () =>
                      _startTime == null ? 'Pilih jam mulai.' : null,
                  onTap: _submitting ? null : _pickStart,
                ),
                const SizedBox(height: 14),
                PickerFormField(
                  label: 'Jam selesai',
                  value: _formatTime(_endTime),
                  icon: AppIcons.scheduleRounded,
                  validator: () => _endTime == null
                      ? 'Pilih jam selesai.'
                      : _endTime == _startTime
                      ? 'Jam selesai harus berbeda dari jam mulai.'
                      : null,
                  onTap: _submitting ? null : _pickEnd,
                ),
                if (interval != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    '${formatOvertimePeriod(interval.start, interval.end)} · '
                    '${formatOvertimeDuration(interval.end.difference(interval.start))}',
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
                  validator: (value) => (value?.trim() ?? '').isEmpty
                      ? 'Alasan wajib diisi.'
                      : null,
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
          ),
        ],
      ),
    );
  }
}

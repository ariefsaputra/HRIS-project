import 'package:material_ui/material_ui.dart';
import 'package:absensi/core/theme/app_icons.dart';

import '../../../core/network/request_failure.dart';
import '../../../core/utils/report_period.dart';
import '../../../core/widgets/picker_form_field.dart';
import '../../../core/widgets/self_service_request_scaffold.dart';
import '../data/attendance_history_repository.dart';
import 'attendance_punch_info.dart';
import '../../../core/widgets/load_failure.dart';

class AttendanceCorrectionFormScreen extends StatefulWidget {
  final String tenantId;
  final AttendanceHistoryRepository repository;
  final AttendanceHistoryRecord record;

  const AttendanceCorrectionFormScreen({
    super.key,
    required this.tenantId,
    required this.repository,
    required this.record,
  });

  @override
  State<AttendanceCorrectionFormScreen> createState() =>
      _AttendanceCorrectionFormScreenState();
}

class _AttendanceCorrectionFormScreenState
    extends State<AttendanceCorrectionFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _reason = TextEditingController();
  late final _clockIn = DateTime.parse(widget.record.clockedInAt!).toLocal();
  TimeOfDay? _time;
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  /// Jam yang lebih awal dari jam masuk berarti pulang keesokan harinya.
  DateTime? get _clockOut {
    final time = _time;
    if (time == null) return null;
    final sameDay = DateTime(
      _clockIn.year,
      _clockIn.month,
      _clockIn.day,
      time.hour,
      time.minute,
    );
    return sameDay.isAfter(_clockIn)
        ? sameDay
        : DateTime(
            _clockIn.year,
            _clockIn.month,
            _clockIn.day + 1,
            time.hour,
            time.minute,
          );
  }

  Future<void> _pickTime() async {
    final time = await showTimePicker(
      context: context,
      initialTime: _time ?? const TimeOfDay(hour: 17, minute: 0),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (mounted && time != null) setState(() => _time = time);
  }

  Future<void> _submit() async {
    if (_submitting || !_formKey.currentState!.validate()) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    String? error;
    try {
      await widget.repository.requestCorrection(
        tenantId: widget.tenantId,
        recordId: widget.record.id,
        clockedOutAt: _clockOut!,
        reason: _reason.text.trim(),
      );
    } catch (exception) {
      error = describeRequestFailure(
        exception,
        codes: const {
          'CORRECTION_REQUEST_PENDING':
              'Koreksi untuk absensi ini sudah diajukan dan masih menunggu.',
          'ATTENDANCE_NOT_CORRECTABLE':
              'Absensi ini sudah tidak perlu dikoreksi. Muat ulang riwayat.',
          'ATTENDANCE_STILL_OPEN':
              'Anda masih bisa absen pulang seperti biasa untuk absensi ini.',
          'INVALID_CORRECTION_TIME':
              'Jam pulang harus setelah jam masuk, sudah lewat, dan masih '
              'dalam batas waktu absen pulang shift Anda.',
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
    final clockOut = _clockOut;
    return PopScope(
      canPop: !_submitting,
      child: SelfServiceRequestScaffold(
        title: 'Ajukan koreksi',
        description:
            'Isi jam pulang Anda yang sebenarnya. Absensi berubah setelah '
            'disetujui perusahaan.',
        children: [
          InlineNotice(
            'Masuk: ${attendanceLocalTime(widget.record.clockedInAt!)}',
          ),
          const SizedBox(height: 14),
          Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PickerFormField(
                  label: 'Jam pulang',
                  value: clockOut == null
                      ? null
                      : '${formatReportDate(clockOut)}, '
                            '${clockOut.hour.toString().padLeft(2, '0')}.'
                            '${clockOut.minute.toString().padLeft(2, '0')}',
                  icon: AppIcons.scheduleRounded,
                  validator: () => _time == null ? 'Pilih jam pulang.' : null,
                  onTap: _submitting ? null : _pickTime,
                ),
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
                  validator: (value) => (value?.trim() ?? '').length < 5
                      ? 'Alasan minimal 5 karakter.'
                      : null,
                ),
                const SizedBox(height: 14),
                if (_error != null) ...[
                  InlineNotice.error(_error!),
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

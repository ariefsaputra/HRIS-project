import 'package:absensi/core/theme/app_icons.dart';
import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/network/request_failure.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/report_period.dart';
import '../../../core/widgets/load_failure.dart';
import '../../../core/widgets/picker_form_field.dart';
import '../../../core/widgets/self_service_request_scaffold.dart';
import '../../employee/data/employee_list_repository.dart';
import '../../tenant/models/tenant_model.dart';
import '../data/admin_attendance_configuration_repository.dart';

/// Memberi satu karyawan jadwal kerja khusus. Ditutup dengan `true` bila
/// tersimpan.
class EmployeeScheduleAssignmentScreen extends StatefulWidget {
  final TenantModel tenant;
  final EmployeeListItem employee;
  final AdminAttendanceConfigurationRepository repository;
  final PreferredSizeWidget? appBar;
  final Widget? bottomNavigationBar;

  const EmployeeScheduleAssignmentScreen({
    super.key,
    required this.tenant,
    required this.employee,
    required this.repository,
    this.appBar,
    this.bottomNavigationBar,
  });

  @override
  State<EmployeeScheduleAssignmentScreen> createState() =>
      _EmployeeScheduleAssignmentScreenState();
}

class _EmployeeScheduleAssignmentScreenState
    extends State<EmployeeScheduleAssignmentScreen> {
  final _formKey = GlobalKey<FormState>();
  late Future<List<AttendanceConfigurationSchedule>> _schedules;
  String? _scheduleId;
  DateTime _from = DateUtils.dateOnly(DateTime.now());
  DateTime? _to;
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _schedules = widget.repository.activeSchedules(widget.tenant.id);
  }

  Future<DateTime?> _pick(DateTime initial, DateTime first) => showDatePicker(
    context: context,
    initialDate: initial,
    firstDate: first,
    lastDate: DateTime(first.year + 10, 12, 31),
  );

  Future<void> _pickFrom() async {
    final date = await _pick(_from, DateUtils.dateOnly(DateTime.now()));
    if (!mounted || date == null) return;
    setState(() {
      _from = date;
      if (_to?.isBefore(date) ?? false) _to = null;
    });
  }

  Future<void> _pickTo() async {
    final date = await _pick(_to ?? _from, _from);
    if (mounted && date != null) setState(() => _to = date);
  }

  Future<void> _submit() async {
    if (_submitting || !_formKey.currentState!.validate()) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await widget.repository.assignSchedule(
        tenantId: widget.tenant.id,
        employeeId: widget.employee.id,
        scheduleId: _scheduleId!,
        from: _from,
        to: _to,
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (exception) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = _describe(exception);
      });
    }
  }

  String _describe(Object exception) {
    final body = exception is DioException ? exception.response?.data : null;
    final errors = body is Map<String, dynamic> ? body['errors'] : null;
    if (errors is Map<String, dynamic>) {
      for (final messages in errors.values) {
        final known = messages is List ? _rejections[messages.first] : null;
        if (known != null) return known;
      }
    }
    return describeRequestFailure(
      exception,
      codes: const {},
      invalidInput: 'Penugasan ditolak. Periksa jadwal dan tanggalnya.',
    );
  }

  @override
  Widget build(BuildContext context) {
    return SelfServiceRequestScaffold(
      title: 'Penugasan jadwal',
      description:
          'Jadwal khusus untuk ${widget.employee.name} '
          '(${widget.employee.number}). Karyawan lain tidak berubah.',
      appBar: widget.appBar,
      bottomNavigationBar: widget.bottomNavigationBar,
      children: [
        FutureBuilder<List<AttendanceConfigurationSchedule>>(
          future: _schedules,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return LoadFailure(
                message: 'Daftar jadwal tidak dapat dimuat.',
                onRetry: () => setState(_load),
              );
            }
            final schedules = snapshot.requireData;
            return schedules.isEmpty
                ? const Text(
                    'Belum ada jadwal kerja aktif. Buat jadwal di Pengaturan, '
                    'lalu Pengaturan Kerja.',
                    style: TextStyle(color: AppColors.textSecondary),
                  )
                : _form(schedules);
          },
        ),
      ],
    );
  }

  Widget _form(List<AttendanceConfigurationSchedule> schedules) {
    final to = _to;
    final error = _error;
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DropdownButtonFormField<String>(
            initialValue: _scheduleId,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Jadwal kerja'),
            items: [
              for (final schedule in schedules)
                DropdownMenuItem(
                  value: schedule.id,
                  child: Text(
                    '${schedule.name} (${schedule.code})',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: _submitting
                ? null
                : (value) => setState(() => _scheduleId = value),
            validator: (value) => value == null ? 'Pilih jadwal.' : null,
          ),
          const SizedBox(height: 14),
          PickerFormField(
            label: 'Mulai',
            value: formatReportDate(_from),
            icon: AppIcons.dateRangeRounded,
            validator: () => null,
            onTap: _submitting ? null : _pickFrom,
          ),
          const SizedBox(height: 14),
          PickerFormField(
            label: 'Sampai (opsional)',
            value: to == null ? null : formatReportDate(to),
            icon: AppIcons.dateRangeRounded,
            validator: () => null,
            onTap: _submitting ? null : _pickTo,
          ),
          const SizedBox(height: 14),
          const Text(
            'Jadwal lama yang belum punya tanggal akhir ditutup sehari sebelum '
            'jadwal ini mulai.',
            style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
          ),
          const SizedBox(height: 14),
          if (error != null) ...[
            Text(error, style: const TextStyle(color: AppColors.error)),
            const SizedBox(height: 12),
          ],
          FilledButton(
            onPressed: _submitting ? null : _submit,
            child: Text(_submitting ? 'Menyimpan...' : 'Simpan penugasan'),
          ),
        ],
      ),
    );
  }
}

const _rejections = {
  'Only active employees may receive a schedule assignment.':
      'Hanya karyawan aktif yang bisa diberi jadwal.',
  'A schedule cannot begin before the employee joining date.':
      'Jadwal tidak boleh mulai sebelum tanggal bergabung karyawan.',
  'The selected schedule is inactive.': 'Jadwal ini sudah tidak aktif.',
  'The employee must have exactly one effective HR assignment on the schedule start date.':
      'Karyawan belum punya penugasan HR yang berlaku pada tanggal mulai.',
  'The employee must have a work location on the schedule start date.':
      'Penugasan HR karyawan belum memuat lokasi kerja.',
  'The employee must have an active work location with a valid attendance timezone.':
      'Lokasi kerja karyawan harus aktif dan punya zona waktu absensi.',
  'The schedule assignment overlaps an existing effective date range.':
      'Tanggalnya bertabrakan dengan jadwal lain milik karyawan ini.',
};

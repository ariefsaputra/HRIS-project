import 'package:absensi/core/theme/app_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/network/request_failure.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/report_period.dart';
import '../../../core/widgets/load_failure.dart';
import '../../../core/widgets/picker_form_field.dart';
import '../data/employee_profile_repository.dart';

/// Lokasi lain tempat karyawan boleh absen selain lokasi penugasannya.
class EmployeeAdditionalLocations extends StatefulWidget {
  final String tenantId;
  final String employeeId;
  final EmployeeProfileRepository repository;

  const EmployeeAdditionalLocations({
    super.key,
    required this.tenantId,
    required this.employeeId,
    required this.repository,
  });

  @override
  State<EmployeeAdditionalLocations> createState() =>
      _EmployeeAdditionalLocationsState();
}

class _EmployeeAdditionalLocationsState
    extends State<EmployeeAdditionalLocations> {
  late Future<List<EmployeeAdditionalLocation>> _locations;
  String? _removingId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _locations = widget.repository.additionalLocations(
      widget.tenantId,
      widget.employeeId,
    );
  }

  void _reload() => setState(() {
    _load();
  });

  Future<void> _add() async {
    final added = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _AddLocationForm(
        tenantId: widget.tenantId,
        employeeId: widget.employeeId,
        repository: widget.repository,
      ),
    );
    if (mounted && added != null) _reload();
  }

  Future<void> _remove(EmployeeAdditionalLocation location) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus lokasi tambahan?'),
        content: Text(
          'Karyawan tidak bisa lagi absen di ${location.locationName}. '
          'Riwayat absensinya tetap tersimpan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _removingId = location.id);
    String? error;
    try {
      await widget.repository.removeAdditionalLocation(
        widget.tenantId,
        widget.employeeId,
        location.id,
      );
    } catch (exception) {
      error = describeRequestFailure(
        exception,
        codes: const {
          'OPEN_OCCURRENCE_EXISTS':
              'Karyawan masih dalam absensi berjalan. Hapus setelah absen '
              'pulang.',
        },
        invalidInput: 'Lokasi tidak dapat dihapus.',
      );
    }
    if (!mounted) return;
    _removingId = null;
    _reload();
    if (error != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            const Text(
              'Lokasi Tambahan',
              style: TextStyle(
                fontFamily: AppTypography.headingFont,
                fontWeight: FontWeight.w700,
                fontSize: 16,
              ),
            ),
            FilledButton.icon(
              onPressed: _add,
              style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
              icon: const Icon(AppIcons.add),
              label: const Text('Tambah Lokasi'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        FutureBuilder<List<EmployeeAdditionalLocation>>(
          future: _locations,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return LoadFailure(
                message: 'Lokasi tambahan tidak dapat dimuat.',
                onRetry: _reload,
              );
            }
            final locations = snapshot.requireData;
            if (locations.isEmpty) {
              return const Text(
                'Karyawan hanya bisa absen di lokasi penugasannya.',
                style: TextStyle(color: AppColors.textSecondary),
              );
            }
            return Column(
              children: [
                for (final location in locations)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(
                      AppIcons.locationOnOutlined,
                      color: AppColors.primary,
                    ),
                    title: Text(location.locationName),
                    subtitle: Text(_period(location)),
                    trailing: TextButton(
                      onPressed: _removingId == null
                          ? () => _remove(location)
                          : null,
                      child: const Text('Hapus'),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }

  String _period(EmployeeAdditionalLocation location) {
    final from = formatReportDate(DateTime.parse(location.from));
    final to = location.to;
    return to == null
        ? 'Mulai $from, tanpa tanggal akhir'
        : '$from – ${formatReportDate(DateTime.parse(to))}';
  }
}

class _AddLocationForm extends StatefulWidget {
  final String tenantId;
  final String employeeId;
  final EmployeeProfileRepository repository;

  const _AddLocationForm({
    required this.tenantId,
    required this.employeeId,
    required this.repository,
  });

  @override
  State<_AddLocationForm> createState() => _AddLocationFormState();
}

class _AddLocationFormState extends State<_AddLocationForm> {
  final _formKey = GlobalKey<FormState>();
  late Future<List<({String id, String name})>> _options;
  String? _locationId;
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
    _options = widget.repository.clockableLocations(widget.tenantId);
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
    String? error;
    try {
      await widget.repository.addAdditionalLocation(
        tenantId: widget.tenantId,
        employeeId: widget.employeeId,
        locationId: _locationId!,
        from: _from,
        to: _to,
      );
    } catch (exception) {
      error = describeRequestFailure(
        exception,
        codes: const {},
        invalidInput:
            'Lokasi ditolak. Pastikan karyawan aktif, zona waktu lokasi sudah '
            'diatur, dan tanggalnya tidak bertabrakan dengan penugasan yang '
            'sudah ada.',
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
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          20,
          20,
          20 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: FutureBuilder<List<({String id, String name})>>(
          future: _options,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(
                heightFactor: 3,
                child: CircularProgressIndicator(),
              );
            }
            if (snapshot.hasError) {
              return LoadFailure(
                message: 'Daftar lokasi tidak dapat dimuat.',
                onRetry: () => setState(() {
                  _load();
                }),
              );
            }
            final options = snapshot.requireData;
            if (options.isEmpty) {
              return const Text(
                'Belum ada lokasi aktif yang memiliki radius absensi.',
              );
            }
            return _form(options);
          },
        ),
      ),
    );
  }

  Widget _form(List<({String id, String name})> options) {
    final to = _to;
    return Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Tambah lokasi absensi',
            style: TextStyle(
              fontFamily: AppTypography.headingFont,
              fontWeight: FontWeight.w700,
              fontSize: 18,
            ),
          ),
          const SizedBox(height: 14),
          DropdownButtonFormField<String>(
            initialValue: _locationId,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Lokasi'),
            items: [
              for (final option in options)
                DropdownMenuItem(
                  value: option.id,
                  child: Text(option.name, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: _submitting
                ? null
                : (value) => setState(() => _locationId = value),
            validator: (value) => value == null ? 'Pilih lokasi.' : null,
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
          if (_error != null) ...[
            Text(_error!, style: const TextStyle(color: AppColors.error)),
            const SizedBox(height: 12),
          ],
          FilledButton(
            onPressed: _submitting ? null : _submit,
            child: Text(_submitting ? 'Menyimpan...' : 'Simpan lokasi'),
          ),
        ],
      ),
    );
  }
}

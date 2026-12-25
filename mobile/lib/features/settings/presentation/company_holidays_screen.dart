import 'package:absensi/core/theme/app_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/network/request_failure.dart';
import '../../../core/utils/report_period.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/load_failure.dart';
import '../../../core/widgets/picker_form_field.dart';
import '../../../core/widgets/self_service_request_scaffold.dart';
import '../../tenant/models/tenant_model.dart';
import '../data/company_holiday_repository.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_loading.dart';
import '../../../core/widgets/page_parts.dart';
import '../../../core/widgets/reveal.dart';

class CompanyHolidaysScreen extends StatefulWidget {
  final TenantModel tenant;
  final CompanyHolidayRepository repository;
  final PreferredSizeWidget? appBar;
  final Widget? bottomNavigationBar;

  const CompanyHolidaysScreen({
    super.key,
    required this.tenant,
    required this.repository,
    this.appBar,
    this.bottomNavigationBar,
  });

  @override
  State<CompanyHolidaysScreen> createState() => _CompanyHolidaysScreenState();
}

class _CompanyHolidaysScreenState extends State<CompanyHolidaysScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  late Future<List<CompanyHoliday>> _holidays;
  int _year = DateTime.now().year;
  DateTime? _date;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _load() {
    _holidays = widget.repository.forYear(widget.tenant.id, _year);
  }

  void _showYear(int year) => setState(() {
    _year = year;
    _load();
  });

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: _date ?? (_year == now.year ? now : DateTime(_year)),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100, 12, 31),
    );
    if (mounted && date != null) setState(() => _date = date);
  }

  Future<void> _change(
    Future<void> Function() request, {
    required String rejected,
  }) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    String? error;
    try {
      await request();
    } catch (exception) {
      error = describeRequestFailure(
        exception,
        codes: const {},
        invalidInput: rejected,
      );
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = error;
      _load();
    });
  }

  Future<void> _save() async {
    if (_busy || !_formKey.currentState!.validate()) return;
    final date = _date!;
    await _change(
      () => widget.repository.save(widget.tenant.id, date, _name.text.trim()),
      rejected: 'Hari libur ditolak. Periksa tanggal dan namanya.',
    );
    if (!mounted || _error != null) return;
    _name.clear();
    setState(() {
      _date = null;
      _year = date.year;
      _load();
    });
  }

  Future<void> _delete(CompanyHoliday holiday) async {
    final confirmed = await confirmAction(
      context,
      title: 'Hapus hari libur?',
      message:
          '${holiday.name}, ${formatReportDate(holiday.date)}, akan dihitung '
          'sebagai hari kerja biasa pada pengajuan cuti berikutnya.',
      action: 'Hapus',
    );
    if (!confirmed || !mounted) return;
    await _change(
      () => widget.repository.delete(widget.tenant.id, holiday.id),
      rejected: 'Hari libur tidak dapat dihapus.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final error = _error;
    return SelfServiceRequestScaffold(
      title: 'Hari Libur',
      description: 'Hari libur tidak memotong saldo cuti karyawan.',
      appBar: widget.appBar,
      bottomNavigationBar: widget.bottomNavigationBar,
      children: [
        if (widget.tenant.isOwner) ...[
          AppCard(padding: const EdgeInsets.all(18), child: _form()),
          const SizedBox(height: 24),
        ],
        if (error != null) ...[
          InlineNotice.error(error),
          const SizedBox(height: 12),
        ],
        Row(
          children: [
            Expanded(child: SectionTitle('Tahun $_year')),
            IconButton(
              tooltip: 'Tahun sebelumnya',
              onPressed: _year > 2000 ? () => _showYear(_year - 1) : null,
              icon: const Icon(AppIcons.chevronLeftRounded),
            ),
            IconButton(
              tooltip: 'Tahun berikutnya',
              onPressed: _year < 2100 ? () => _showYear(_year + 1) : null,
              icon: const Icon(AppIcons.chevronRightRounded),
            ),
          ],
        ),
        const SizedBox(height: 8),
        FutureBuilder<List<CompanyHoliday>>(
          future: _holidays,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const AppSkeleton();
            }
            if (snapshot.hasError) {
              return LoadFailure(
                message: 'Hari libur tidak dapat dimuat.',
                onRetry: () => _showYear(_year),
              );
            }
            final holidays = snapshot.requireData;
            if (holidays.isEmpty) {
              return const EmptyState(
                'Belum ada hari libur pada tahun ini.',
                icon: AppIcons.calendarTodayOutlined,
              );
            }
            return AppCard(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                children: revealAll([
                  for (final holiday in holidays)
                    ListTile(
                      leading: const IconTile.gold(
                        AppIcons.calendarTodayOutlined,
                      ),
                      title: Text(holiday.name),
                      subtitle: Text(formatReportDate(holiday.date)),
                      trailing: widget.tenant.isOwner
                          ? TextButton(
                              onPressed: _busy ? null : () => _delete(holiday),
                              child: const Text('Hapus'),
                            )
                          : null,
                    ),
                ]),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _form() {
    final date = _date;
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PickerFormField(
            label: 'Tanggal',
            value: date == null ? null : formatReportDate(date),
            icon: AppIcons.dateRangeRounded,
            validator: () => _date == null ? 'Pilih tanggal.' : null,
            onTap: _busy ? null : _pickDate,
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _name,
            enabled: !_busy,
            maxLength: 120,
            decoration: const InputDecoration(
              labelText: 'Nama hari libur',
              counterText: '',
            ),
            validator: (value) =>
                (value?.trim().isEmpty ?? true) ? 'Isi nama hari libur.' : null,
          ),
          const SizedBox(height: 14),
          FilledButton(
            onPressed: _busy ? null : _save,
            child: Text(_busy ? 'Menyimpan...' : 'Simpan hari libur'),
          ),
        ],
      ),
    );
  }
}

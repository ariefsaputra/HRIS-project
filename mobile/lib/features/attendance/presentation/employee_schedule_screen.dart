import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/report_period.dart';
import '../../../core/widgets/load_failure.dart';
import '../../../core/widgets/self_service_request_scaffold.dart';
import '../../tenant/models/tenant_model.dart';
import '../data/employee_schedule_repository.dart';

const _dayNames = [
  'Senin',
  'Selasa',
  'Rabu',
  'Kamis',
  'Jumat',
  'Sabtu',
  'Minggu',
];

class EmployeeScheduleScreen extends StatefulWidget {
  final TenantModel tenant;
  final EmployeeScheduleRepository repository;
  final PreferredSizeWidget? appBar;
  final Widget? bottomNavigationBar;

  const EmployeeScheduleScreen({
    super.key,
    required this.tenant,
    required this.repository,
    this.appBar,
    this.bottomNavigationBar,
  });

  @override
  State<EmployeeScheduleScreen> createState() => _EmployeeScheduleScreenState();
}

class _EmployeeScheduleScreenState extends State<EmployeeScheduleScreen> {
  late Future<List<EmployeeScheduleDay>> _days;
  DateTime? _from;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load([DateTime? from]) {
    _from = from;
    _days = widget.repository.days(widget.tenant.id, from: from);
  }

  void _move(DateTime firstShown, int days) => setState(
    () => _load(
      DateTime.utc(firstShown.year, firstShown.month, firstShown.day + days),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return SelfServiceRequestScaffold(
      title: 'Jadwal Shift',
      description:
          'Jadwal kerja Anda per dua minggu. Jam memakai zona waktu ponsel.',
      appBar: widget.appBar,
      bottomNavigationBar: widget.bottomNavigationBar,
      children: [
        FutureBuilder<List<EmployeeScheduleDay>>(
          future: _days,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return LoadFailure(
                message: 'Jadwal tidak dapat dimuat.',
                onRetry: () => setState(() => _load(_from)),
              );
            }
            final days = snapshot.requireData;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final day in days) _DayCard(day: day),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  children: [
                    TextButton(
                      onPressed: () => _move(days.first.date, -14),
                      child: const Text('Sebelumnya'),
                    ),
                    TextButton(
                      onPressed: () => setState(_load),
                      child: const Text('Hari ini'),
                    ),
                    TextButton(
                      onPressed: () => _move(days.first.date, 14),
                      child: const Text('Berikutnya'),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _DayCard extends StatelessWidget {
  final EmployeeScheduleDay day;

  const _DayCard({required this.day});

  static String _time(DateTime value) =>
      '${value.hour.toString().padLeft(2, '0')}.'
      '${value.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final working = day.status == 'working';
    final start = day.start;
    final end = day.end;
    final minutes = day.requiredMinutes;
    final hours = start != null && end != null
        ? '${_time(start)}–${_time(end)}'
        : minutes == null
        ? 'Jam fleksibel'
        : 'Jam fleksibel, wajib ${(minutes / 60).toStringAsFixed(1).replaceFirst('.0', '').replaceFirst('.', ',')} jam';
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${_dayNames[day.date.weekday - 1]}, ${formatReportDate(day.date)}',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            switch (day.status) {
              'working' => '${day.shiftName ?? 'Shift'} · $hours',
              'day_off' => 'Libur',
              _ => 'Belum ada jadwal',
            },
            style: TextStyle(
              color: working ? AppColors.textPrimary : AppColors.textSecondary,
            ),
          ),
          if (working && day.location != null)
            Text(
              day.location!,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12,
              ),
            ),
        ],
      ),
    );
  }
}

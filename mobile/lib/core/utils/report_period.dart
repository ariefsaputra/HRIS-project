import 'package:material_ui/material_ui.dart';

Future<DateTimeRange?> selectReportPeriod(
  BuildContext context, {
  DateTimeRange? initialRange,
}) async {
  final range = await showDateRangePicker(
    context: context,
    firstDate: DateTime(1000),
    lastDate: DateTime(9999, 12, 31),
    initialDateRange: initialRange,
  );
  if (!context.mounted || range == null) return null;
  final start = DateTime.utc(
    range.start.year,
    range.start.month,
    range.start.day,
  );
  final end = DateTime.utc(range.end.year, range.end.month, range.end.day);
  if (end.difference(start).inDays > 365) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Periode maksimal 366 hari.')));
    return null;
  }
  return range;
}

String formatReportDate(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}/'
    '${date.month.toString().padLeft(2, '0')}/${date.year}';

String formatMonth(DateTime date) =>
    '${_monthNames[date.month - 1]} ${date.year}';

const _monthNames = [
  'Januari',
  'Februari',
  'Maret',
  'April',
  'Mei',
  'Juni',
  'Juli',
  'Agustus',
  'September',
  'Oktober',
  'November',
  'Desember',
];

/// Waktu lokal beserta selisih UTC, misalnya `2027-01-04T17:00:00+07:00`.
String apiTimestamp(DateTime value) {
  String two(int number) => number.toString().padLeft(2, '0');
  final offset = value.timeZoneOffset;
  final minutes = offset.inMinutes.abs();
  return '${value.year.toString().padLeft(4, '0')}-${two(value.month)}-'
      '${two(value.day)}T${two(value.hour)}:${two(value.minute)}:00'
      '${offset.isNegative ? '-' : '+'}${two(minutes ~/ 60)}:'
      '${two(minutes % 60)}';
}

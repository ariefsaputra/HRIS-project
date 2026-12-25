/// Memformat nominal desimal dari server, misalnya `5505173.00`, tanpa double
/// agar nominal besar tidak dibulatkan.
String formatRupiah(String amount) {
  final match = RegExp(r'^(-?)(\d+)(?:\.(\d{1,2}))?$').firstMatch(amount);
  if (match == null) throw FormatException('Invalid amount.', amount);
  final whole = match[2]!.replaceAllMapped(
    RegExp(r'(\d)(?=(\d{3})+$)'),
    (digit) => '${digit[1]}.',
  );
  final cents = (match[3] ?? '').padRight(2, '0');
  return '${match[1]}Rp $whole${cents == '00' ? '' : ',$cents'}';
}

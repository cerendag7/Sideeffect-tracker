/// Tarihi "05.12.2026 17:04" biçiminde gösterir.
/// Tek bir biçim için ek paket (intl) eklemek yerine kendimiz yazdık.
String formatDateTime(DateTime dateTime) {
  String twoDigits(int n) => n.toString().padLeft(2, '0');

  final date =
      '${twoDigits(dateTime.day)}.${twoDigits(dateTime.month)}.${dateTime.year}';
  final time = '${twoDigits(dateTime.hour)}:${twoDigits(dateTime.minute)}';
  return '$date $time';
}

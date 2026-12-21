/// "2026-12-21": one text per calendar day, used as a key for daily records.
String dayKey(DateTime date) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${date.year}-${two(date.month)}-${two(date.day)}';
}

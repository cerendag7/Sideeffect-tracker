import 'package:side_effect_tracker/logic/week_stats.dart' show shortDate;

/// A medicine with how long the user takes it (asked when the medicine is added).
/// The type words are the ones the backend knows (POST /report).
class Medicine {
  const Medicine({
    required this.name,
    this.type = regular,
    this.startDate,
    this.endDate,
  });

  factory Medicine.fromJson(Map<String, dynamic> json) => Medicine(
        name: json['name'] as String,
        type: json['type'] as String? ?? regular,
        startDate: DateTime.tryParse(json['startDate'] as String? ?? ''),
        endDate: DateTime.tryParse(json['endDate'] as String? ?? ''),
      );

  /// Every day, for a long time.
  static const String regular = 'regular';

  /// A short course without an end date: "until I feel better".
  static const String untilBetter = 'until_better';

  /// A short course with a first and a last day.
  static const String setDays = 'set_days';

  final String name;
  final String type;
  final DateTime? startDate;
  final DateTime? endDate;

  bool get isRegular => type == regular;

  /// Short text for the medicine list ("Until I feel better (from 29 December)").
  /// Empty for a regular medicine, so the list stays quiet for most people.
  String get description {
    if (isRegular) return '';
    final from = startDate == null ? '' : ' (from ${shortDate(startDate!)})';
    if (type == untilBetter) return 'Until I feel better$from';
    if (startDate != null && endDate != null) {
      return '${shortDate(startDate!)} - ${shortDate(endDate!)}';
    }
    if (endDate != null) return 'Until ${shortDate(endDate!)}';
    return 'Short course';
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        'type': type,
        if (startDate != null) 'startDate': dateText(startDate!),
        if (endDate != null) 'endDate': dateText(endDate!),
      };

  /// As POST /report expects it: `{"name", "type", "start_date", "end_date"}`.
  ///
  /// For a set number of days the backend works out the last day from `days`
  /// (first day included), so `days` is sent next to `end_date`.
  Map<String, dynamic> toApi() => {
        'name': name,
        'type': type,
        if (startDate != null) 'start_date': dateText(startDate!),
        if (type == setDays && startDate != null && endDate != null)
          'days': _daysBetween(startDate!, endDate!) + 1,
        if (endDate != null) 'end_date': dateText(endDate!),
      };

  /// Calendar days from [a] to [b] (no shift when the clocks change).
  static int _daysBetween(DateTime a, DateTime b) =>
      DateTime.utc(b.year, b.month, b.day)
          .difference(DateTime.utc(a.year, a.month, a.day))
          .inDays;
}

/// "2026-12-29"
String dateText(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

/// A medicine given to the backend is either a name (String) or a [Medicine].
/// Plain names keep working, so older code and tests do not change.
Object medicineForApi(Object medicine) =>
    medicine is Medicine ? medicine.toApi() : medicine;

String medicineName(Object medicine) =>
    medicine is Medicine ? medicine.name : medicine.toString();

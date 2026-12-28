import 'package:side_effect_tracker/logic/alert_rules.dart';
import 'package:side_effect_tracker/logic/risk_level.dart';
import 'package:side_effect_tracker/models/check_record.dart';
import 'package:side_effect_tracker/models/diary_entry.dart';

/// One day of the week.
class DayStats {
  const DayStats({
    required this.date,
    required this.checkedNotes,
    required this.symptoms,
    required this.risk,
  });

  final DateTime date;
  final int checkedNotes;

  /// Different symptoms seen on that day (a symptom in two notes counts once).
  final List<String> symptoms;
  final RiskLevel risk;
}

/// One row of the timeline: the note and its check result, if any.
class TimelineItem {
  const TimelineItem({required this.entry, this.record});

  final DiaryEntry entry;
  final CheckRecord? record;
}

/// The numbers of one week, Monday to Sunday. Plain Dart; the screen only draws it.
class WeekStats {
  WeekStats._(this.start, this.days, this.timeline, this.medicines);

  factory WeekStats.of({
    required DateTime start,
    required List<DiaryEntry> entries,
    required List<CheckRecord> records,
  }) {
    final first = mondayOf(start);
    final recordOf = {for (final r in records) r.noteCreatedAt: r};
    final days = <DayStats>[];
    for (var i = 0; i < 7; i++) {
      // Calendar day instead of Duration(days: 1): no shift when the clocks change.
      final date = DateTime(first.year, first.month, first.day + i);
      final checked = [
        for (final e in entries)
          if (_sameDay(e.createdAt, date) && recordOf[e.createdAt] != null)
            recordOf[e.createdAt]!,
      ];
      final symptoms = [for (final r in checked) ...r.symptoms];
      days.add(DayStats(
        date: date,
        checkedNotes: checked.length,
        symptoms: {for (final s in symptoms) s.name}.toList(),
        risk: overallRisk(symptoms.map((s) => s.level)),
      ));
    }
    final end = DateTime(first.year, first.month, first.day + 7);
    final timeline = [
      for (final e in entries)
        if (!e.createdAt.isBefore(first) && e.createdAt.isBefore(end))
          TimelineItem(entry: e, record: recordOf[e.createdAt]),
    ]..sort((a, b) => b.entry.createdAt.compareTo(a.entry.createdAt));

    // Medicines of the week's checks; the newest check that knows a medicine's type decides it.
    final byName = <String, RecordMedicine>{};
    final checked = [
      for (final item in timeline.reversed)
        if (item.record != null) item.record!,
    ];
    for (final record in checked) {
      final names = record.medicineInfo.isNotEmpty
          ? record.medicineInfo
          : [for (final name in record.medicines) RecordMedicine(name: name)];
      for (final m in names) {
        final key = m.name.toLowerCase();
        if (m.type != null || byName[key] == null) byName[key] = m;
      }
    }
    return WeekStats._(first, days, timeline, byName.values.toList());
  }

  /// Monday of the week (00:00).
  final DateTime start;
  final List<DayStats> days;

  /// Notes of the week, newest first; unchecked notes are included.
  final List<TimelineItem> timeline;

  /// Medicines of the week's checked notes, with their type when known.
  final List<RecordMedicine> medicines;

  int get checkedNotes => days.fold(0, (sum, d) => sum + d.checkedNotes);

  List<DiaryEntry> get unchecked => [
        for (final item in timeline)
          if (item.record == null) item.entry,
      ];

  /// Symptom -> on how many different days it was seen; most frequent first.
  List<MapEntry<String, int>> get symptomDays {
    final counts = <String, int>{};
    for (final day in days) {
      for (final s in day.symptoms) {
        counts[s] = (counts[s] ?? 0) + 1;
      }
    }
    return counts.entries.toList()
      ..sort((a, b) => b.value != a.value
          ? b.value.compareTo(a.value)
          : a.key.compareTo(b.key));
  }

  /// Weekly summary without AI; says only what was counted.
  String get summary {
    if (checkedNotes == 0) return 'There are no checked notes in this week.';
    final activeDays = days.where((d) => d.checkedNotes > 0).length;
    final text = StringBuffer('You wrote '
        '${checkedNotes == 1 ? '1 note' : '$checkedNotes notes'} '
        'on ${_days(activeDays)}.');
    final top = symptomDays;
    if (top.isEmpty) {
      text.write(' No known symptom was found in them.');
    } else {
      final listed =
          top.take(3).map((e) => '${e.key} (${_days(e.value)})').join(', ');
      text.write(' Most often: $listed.');
    }
    final urgent = [
      for (final d in days)
        if (d.risk == RiskLevel.high) shortDate(d.date),
    ];
    if (urgent.isNotEmpty) {
      text.write(' On ${urgent.join(', ')} you wrote about a symptom that can '
          'be an emergency. If you have it now, call your local emergency '
          'number.');
    }
    text.write(medicinesText(medicines, end: days.last.date));
    return text.toString();
  }
}

/// Regular and short-term medicines kept apart (Student 2). Same sentences as the backend.
/// [end]: last day of the week; a short-term medicine that ended before it is "finished".
String medicinesText(List<RecordMedicine> medicines, {required DateTime end}) {
  final regular = [
    for (final m in medicines)
      if (m.isRegular) m.name
  ];
  final shortTerm = [
    for (final m in medicines)
      if (m.isShortTerm) m
  ];
  final other = [
    for (final m in medicines)
      if (!m.isRegular && !m.isShortTerm) m.name,
  ];
  final parts = <String>[];
  if (regular.isNotEmpty)
    parts.add('Regular medicines: ${regular.join(', ')}.');
  if (shortTerm.isNotEmpty) {
    final items = [
      for (final m in shortTerm)
        if (m.endDate == null)
          '${m.name} (until you feel better)'
        else if (m.endDate!.isBefore(end))
          '${m.name} (finished on ${shortDate(m.endDate!)})'
        else
          '${m.name} (until ${shortDate(m.endDate!)})',
    ];
    parts.add('Short-term medicines: ${items.join(', ')}.');
    if (shortTerm.any((m) => m.endDate != null && m.endDate!.isBefore(end))) {
      parts.add('Symptoms that start more than 3 days after a short-term '
          'medicine ended are not linked to it.');
    }
  }
  if (other.isNotEmpty) {
    parts.add('${parts.isEmpty ? 'Medicines' : 'Other medicines'}: '
        '${other.join(', ')}.');
  }
  return parts.isEmpty ? '' : ' ${parts.join(' ')}';
}

/// Name of the alert level the backend expects (POST /weekly-summary).
String apiLevel(RiskLevel risk) => switch (risk) {
      RiskLevel.high => AlertLevel.urgent.name,
      RiskLevel.medium => AlertLevel.warning.name,
      RiskLevel.low => AlertLevel.info.name,
      RiskLevel.none => 'none',
    };

String _days(int n) => n == 1 ? '1 day' : '$n days';

DateTime mondayOf(DateTime date) =>
    DateTime(date.year, date.month, date.day - (date.weekday - 1));

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

const List<String> weekdayNames = [
  'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun', //
];
const List<String> _monthNames = [
  'January', 'February', 'March', 'April', 'May', 'June', 'July', //
  'August', 'September', 'October', 'November', 'December',
];

/// "17 December"
String shortDate(DateTime d) => '${d.day} ${_monthNames[d.month - 1]}';

/// "14 - 20 December" or "28 December - 3 January"
String weekTitle(DateTime start) {
  final end = DateTime(start.year, start.month, start.day + 6);
  final first = start.month == end.month ? '${start.day}' : shortDate(start);
  return '$first - ${shortDate(end)}';
}

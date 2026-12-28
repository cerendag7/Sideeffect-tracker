import 'package:side_effect_tracker/logic/alert_rules.dart';
import 'package:side_effect_tracker/logic/risk_level.dart';

/// Short form of a symptom kept in the history: its name and alert level.
class CheckedSymptom {
  const CheckedSymptom({required this.name, required this.level});

  factory CheckedSymptom.fromJson(Map<String, dynamic> json) => CheckedSymptom(
        name: json['name'] as String,
        level: AlertLevel.values.asNameMap()[json['level']] ?? AlertLevel.info,
      );

  final String name;
  final AlertLevel level;

  Map<String, dynamic> toJson() => {'name': name, 'level': level.name};
}

/// A medicine of a checked note with how it is taken, for the weekly summary.
class RecordMedicine {
  const RecordMedicine({required this.name, this.type, this.endDate});

  factory RecordMedicine.fromJson(Map<String, dynamic> json) => RecordMedicine(
        name: json['name'] as String,
        type: json['type'] as String?,
        endDate: DateTime.tryParse(json['endDate'] as String? ?? ''),
      );

  final String name;

  /// regular, until_better, set_days, or null when not known.
  final String? type;
  final DateTime? endDate;

  bool get isRegular => type == 'regular';
  bool get isShortTerm => type == 'until_better' || type == 'set_days';

  Map<String, dynamic> toJson() => {
        'name': name,
        if (type != null) 'type': type,
        if (endDate != null)
          'endDate': endDate!.toIso8601String().substring(0, 10),
      };

  /// As POST /weekly-summary expects it.
  Object toApi() => type == null
      ? name
      : {
          'name': name,
          'type': type,
          if (endDate != null)
            'end_date': endDate!.toIso8601String().substring(0, 10),
        };
}

/// Result of a checked note (used by the charts and the timeline).
/// The text is not stored again; [noteCreatedAt] links it to the note in the diary.
class CheckRecord {
  const CheckRecord({
    required this.noteCreatedAt,
    required this.medicines,
    required this.symptoms,
    this.medicineInfo = const [],
  });

  factory CheckRecord.fromJson(Map<String, dynamic> json) => CheckRecord(
        noteCreatedAt: DateTime.parse(json['noteCreatedAt'] as String),
        medicines: List<String>.from(json['medicines'] as List<dynamic>),
        symptoms: [
          for (final s in json['symptoms'] as List<dynamic>)
            CheckedSymptom.fromJson(s as Map<String, dynamic>),
        ],
        medicineInfo: [
          for (final m in (json['medicineInfo'] as List<dynamic>?) ?? const [])
            RecordMedicine.fromJson(m as Map<String, dynamic>),
        ],
      );

  final DateTime noteCreatedAt;

  /// The medicines in the list at the time of the check.
  final List<String> medicines;
  final List<CheckedSymptom> symptoms;

  /// The medicines with their type and end date, when the backend sent them.
  final List<RecordMedicine> medicineInfo;

  RiskLevel get risk => overallRisk(symptoms.map((s) => s.level));

  Map<String, dynamic> toJson() => {
        'noteCreatedAt': noteCreatedAt.toIso8601String(),
        'medicines': medicines,
        'symptoms': [for (final s in symptoms) s.toJson()],
        'medicineInfo': [for (final m in medicineInfo) m.toJson()],
      };
}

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

/// Result of a checked note (used by the charts and the timeline).
/// The text is not stored again; [noteCreatedAt] links it to the note in the diary.
class CheckRecord {
  const CheckRecord({
    required this.noteCreatedAt,
    required this.medicines,
    required this.symptoms,
  });

  factory CheckRecord.fromJson(Map<String, dynamic> json) => CheckRecord(
        noteCreatedAt: DateTime.parse(json['noteCreatedAt'] as String),
        medicines: List<String>.from(json['medicines'] as List<dynamic>),
        symptoms: [
          for (final s in json['symptoms'] as List<dynamic>)
            CheckedSymptom.fromJson(s as Map<String, dynamic>),
        ],
      );

  final DateTime noteCreatedAt;

  /// The medicines in the list at the time of the check.
  final List<String> medicines;
  final List<CheckedSymptom> symptoms;

  RiskLevel get risk => overallRisk(symptoms.map((s) => s.level));

  Map<String, dynamic> toJson() => {
        'noteCreatedAt': noteCreatedAt.toIso8601String(),
        'medicines': medicines,
        'symptoms': [for (final s in symptoms) s.toJson()],
      };
}

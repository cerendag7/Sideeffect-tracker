/// One medicine from "Did you forget a medicine?" (GET /side-effects/{symptom}/drugs).
class SymptomDrug {
  const SymptomDrug({
    required this.name,
    this.reports,
    this.fdaText,
    this.frequency,
    this.mentionedInNote = false,
    this.onLabel = true,
  });

  factory SymptomDrug.fromJson(Map<String, dynamic> json) => SymptomDrug(
        name: json['name'] as String? ?? '',
        reports: (json['reports'] as num?)?.toInt(),
        fdaText: json['fda_text'] as String?,
        frequency: json['frequency'] as String?,
        mentionedInNote: json['mentioned_in_note'] as bool? ?? false,
        onLabel: json['on_label'] as bool? ?? true,
      );

  final String name;

  /// FDA reports with this symptom; null when openFDA could not be reached.
  final int? reports;
  final String? fdaText; // "Often reported"
  final String? frequency; // From the label, if known.

  /// The user wrote this medicine in the note (it comes first in the list).
  final bool mentionedInNote;

  /// The label of the medicine lists the symptom.
  final bool onLabel;
}

/// The answer of GET /side-effects/{symptom}/drugs.
class SymptomDrugs {
  const SymptomDrugs({
    required this.symptom,
    required this.drugs,
    this.source = '',
  });

  factory SymptomDrugs.fromJson(Map<String, dynamic> json) => SymptomDrugs(
        symptom: json['symptom'] as String? ?? '',
        source: json['source'] as String? ?? '',
        drugs: [
          for (final d in (json['drugs'] as List<dynamic>?) ?? const [])
            SymptomDrug.fromJson(d as Map<String, dynamic>),
        ],
      );

  final String symptom;

  /// "openfda", or "labels" when openFDA was not reachable.
  final String source;
  final List<SymptomDrug> drugs;
}

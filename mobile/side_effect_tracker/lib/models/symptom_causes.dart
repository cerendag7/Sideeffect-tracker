/// One possible cause of a symptom (POST /symptom-causes). Never a diagnosis.
class PossibleCause {
  const PossibleCause({
    required this.title,
    this.text = '',
    this.category = 'health',
    this.basedOn = const [],
    this.source = 'general',
  });

  factory PossibleCause.fromJson(Map<String, dynamic> json) => PossibleCause(
        title: json['title'] as String? ?? '',
        text: json['text'] as String? ?? '',
        category: json['category'] as String? ?? 'health',
        basedOn:
            List<String>.from((json['based_on'] as List<dynamic>?) ?? const []),
        source: json['source'] as String? ?? 'general',
      );

  /// "Not enough sleep"
  final String title;

  /// One sentence with "may" or "can"; empty for the general list.
  final String text;

  /// medicines, health or daily_life.
  final String category;

  /// The user's own words that point to this cause ("slept 3 hours"), or a saved allergy.
  final List<String> basedOn;

  /// gemini, note (added by code from the note) or general.
  final String source;
}

/// The possible causes of all symptoms of one note.
class SymptomCauses {
  const SymptomCauses({
    required this.usedAi,
    required this.bySymptom,
    this.warning,
    this.note = '',
  });

  factory SymptomCauses.fromJson(Map<String, dynamic> json) => SymptomCauses(
        usedAi: json['method'] == 'gemini',
        warning: json['warning'] as String?,
        note: json['note'] as String? ?? '',
        bySymptom: {
          for (final item in (json['symptoms'] as List<dynamic>?) ?? const [])
            (item as Map<String, dynamic>)['symptom'] as String: [
              for (final c in (item['causes'] as List<dynamic>?) ?? const [])
                PossibleCause.fromJson(c as Map<String, dynamic>),
            ],
        },
      );

  /// false: only the general list (AI not allowed or not available).
  final bool usedAi;

  /// Symptom -> causes, the ones the note supports first.
  final Map<String, List<PossibleCause>> bySymptom;

  /// Why the general list is shown, if Gemini failed.
  final String? warning;

  /// "Symptoms can have many causes. ..."
  final String note;
}

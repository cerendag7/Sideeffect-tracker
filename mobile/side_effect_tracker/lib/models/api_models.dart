import 'package:side_effect_tracker/logic/frequency_mapper.dart';
import 'package:side_effect_tracker/models/side_effect.dart';

/// The part of the GET /drugs/{name}/side-effects answer that we need.
class DrugLookup {
  const DrugLookup({required this.drug, required this.sideEffectCount});

  /// The medicine name the backend found ("aspirin", even if "Aspirn" was typed).
  final String drug;
  final int sideEffectCount;
}

/// The server could not be reached or gave an unexpected answer.
class ApiException implements Exception {
  const ApiException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// The medicine is not in the database (404). The backend suggests similar names.
class DrugNotFoundException implements Exception {
  const DrugNotFoundException(this.message, {this.suggestions = const []});

  final String message;
  final List<String> suggestions;
}

/// A match between a symptom and a medicine.
class DrugMatch {
  const DrugMatch({
    required this.drug,
    this.frequencyText,
    this.frequencyLower,
    this.frequencyUpper,
    this.boxedWarning = false,
    this.fdaReports,
  });

  factory DrugMatch.fromJson(Map<String, dynamic> json) {
    return DrugMatch(
      drug: json['drug'] as String,
      frequencyText: json['frequency'] as String?,
      frequencyLower: (json['freq_lower'] as num?)?.toDouble(),
      frequencyUpper: (json['freq_upper'] as num?)?.toDouble(),
      boxedWarning: json['boxed_warning'] as bool? ?? false,
      fdaReports: (json['fda_reports'] as num?)?.toInt(),
    );
  }

  final String drug;
  final String? frequencyText;
  final double? frequencyLower;
  final double? frequencyUpper;

  /// Named in the most serious warning section of the label (boxed warning).
  final bool boxedWarning;

  /// Number of openFDA reports; null if openFDA could not be reached.
  final int? fdaReports;

  /// The label shown on screen (Common / Rare / Unknown).
  Frequency get frequency => frequencyFromBackend(
        text: frequencyText,
        lower: frequencyLower,
        upper: frequencyUpper,
      );
}

/// Check result of one symptom found in the note.
class SymptomResult {
  const SymptomResult({
    required this.symptom,
    required this.knownTerm,
    required this.isKnownSideEffect,
    required this.matches,
  });

  factory SymptomResult.fromJson(Map<String, dynamic> json) {
    final rawMatches = (json['matches'] as List<dynamic>?) ?? const [];
    return SymptomResult(
      symptom: json['symptom'] as String,
      knownTerm: json['known_term'] as bool? ?? false,
      isKnownSideEffect: json['is_known_side_effect'] as bool? ?? false,
      matches: rawMatches
          .map((m) => DrugMatch.fromJson(m as Map<String, dynamic>))
          .toList(),
    );
  }

  final String symptom;
  final bool knownTerm;

  /// At least one of the user's medicines lists this symptom on its label.
  final bool isKnownSideEffect;
  final List<DrugMatch> matches;
}

/// How the note was processed (the `note` field of the POST /report answer).
class NoteInfo {
  const NoteInfo({
    required this.text,
    required this.method,
    required this.symptoms,
    required this.unmatched,
    this.evidence = const {},
    this.warning,
  });

  factory NoteInfo.fromJson(Map<String, dynamic> json) {
    return NoteInfo(
      text: json['text'] as String? ?? '',
      method: json['method'] as String? ?? 'dictionary',
      symptoms: List<String>.from((json['symptoms'] as List<dynamic>?) ?? const []),
      unmatched: List<String>.from((json['unmatched'] as List<dynamic>?) ?? const []),
      evidence: {
        for (final e
            in ((json['evidence'] as Map<String, dynamic>?) ?? const {})
                .entries)
          e.key: List<String>.from(e.value as List<dynamic>),
      },
      warning: json['warning'] as String?,
    );
  }

  final String text;

  /// "gemini" or "dictionary" (simple keyword matching when Gemini was not used).
  final String method;
  final List<String> symptoms;

  /// Found, but not in the database and therefore not checked.
  final List<String> unmatched;

  /// Symptom -> the words in the note that show it (for "Why this alert?").
  /// Empty if an older backend does not send it or the words are not literally in the note.
  final Map<String, List<String>> evidence;

  /// Why the fallback method was used; normally null.
  final String? warning;
}

/// The POST /report answer: note details and a result for each symptom.
class ReportResponse {
  const ReportResponse({
    required this.note,
    required this.unknownMedicines,
    required this.results,
  });

  factory ReportResponse.fromJson(Map<String, dynamic> json) {
    final unknown = (json['unknown_medicines'] as List<dynamic>?) ?? const [];
    final results = (json['results'] as List<dynamic>?) ?? const [];
    return ReportResponse(
      note: NoteInfo.fromJson(json['note'] as Map<String, dynamic>),
      unknownMedicines: unknown
          .map((m) => (m as Map<String, dynamic>)['query'] as String)
          .toList(),
      results: results
          .map((r) => SymptomResult.fromJson(r as Map<String, dynamic>))
          .toList(),
    );
  }

  final NoteInfo note;

  /// Medicines not found in the database (as the user typed them).
  final List<String> unknownMedicines;
  final List<SymptomResult> results;
}

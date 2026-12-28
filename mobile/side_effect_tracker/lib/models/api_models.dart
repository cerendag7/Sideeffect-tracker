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

/// Do the date of the symptom and the dates of the medicine fit? (`timing` of a match)
class MatchTiming {
  const MatchTiming({required this.status, this.fits, this.message});

  factory MatchTiming.fromJson(Map<String, dynamic> json) => MatchTiming(
        status: json['status'] as String? ?? 'unknown',
        fits: json['fits'] as bool?,
        message: json['message'] as String?,
      );

  /// while_taking, after_end_recent, after_end, before_start or unknown.
  final String status;

  /// false: the medicine was not taken at that time (for example a short course that ended
  /// long before), so the symptom is not linked to it. null: no dates known.
  final bool? fits;

  /// "Noted 10 days after you finished Augmentin, so Augmentin is unlikely to be the cause."
  final String? message;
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
    this.timing,
  });

  factory DrugMatch.fromJson(Map<String, dynamic> json) {
    return DrugMatch(
      drug: json['drug'] as String,
      frequencyText: json['frequency'] as String?,
      frequencyLower: (json['freq_lower'] as num?)?.toDouble(),
      frequencyUpper: (json['freq_upper'] as num?)?.toDouble(),
      boxedWarning: json['boxed_warning'] as bool? ?? false,
      fdaReports: (json['fda_reports'] as num?)?.toInt(),
      timing: json['timing'] is Map<String, dynamic>
          ? MatchTiming.fromJson(json['timing'] as Map<String, dynamic>)
          : null,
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

  /// null when the backend sent no dates.
  final MatchTiming? timing;

  /// false only when the dates show the medicine was not taken when the symptom began.
  bool get fitsDates => timing?.fits != false;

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

  /// Matches whose dates fit (or are unknown). Only these link the symptom to a medicine.
  List<DrugMatch> get linkedMatches => [
        for (final m in matches)
          if (m.fitsDates) m,
      ];

  /// Medicines that list the symptom but were not taken when it began
  /// (a short course that ended long before, or one started later).
  List<DrugMatch> get unlinkedMatches => [
        for (final m in matches)
          if (!m.fitsDates) m,
      ];

  /// A side effect of a medicine the user was taking at that time.
  bool get isLinkedSideEffect => isKnownSideEffect && linkedMatches.isNotEmpty;
}

/// Time information in the note ("since Monday", "after my dose").
class TimePhrase {
  const TimePhrase({required this.text, required this.kind, this.date});

  factory TimePhrase.fromJson(Map<String, dynamic> json) => TimePhrase(
        text: json['text'] as String? ?? '',
        kind: json['kind'] as String? ?? 'when',
        date: DateTime.tryParse(json['date'] as String? ?? ''),
      );

  /// As the user wrote it.
  final String text;

  /// since, when, after_dose or after_start.
  final String kind;

  /// The day it points to, if any.
  final DateTime? date;
}

/// A medicine written in the note that is not in the user's list.
class MentionedMedicine {
  const MentionedMedicine({
    required this.query,
    required this.drugs,
    this.lists = const [],
  });

  factory MentionedMedicine.fromJson(Map<String, dynamic> json) =>
      MentionedMedicine(
        query: json['query'] as String? ?? '',
        drugs: List<String>.from((json['drugs'] as List<dynamic>?) ?? const []),
        lists: List<String>.from((json['lists'] as List<dynamic>?) ?? const []),
      );

  /// As written in the note ("Nurofen").
  final String query;

  /// Database names ("ibuprofen").
  final List<String> drugs;

  /// Symptoms of this note that its label lists.
  final List<String> lists;
}

/// A medicine of the report with how it is taken (`medicines` of POST /report).
class ReportMedicine {
  const ReportMedicine(
      {required this.name, this.type, this.endDate, this.status});

  factory ReportMedicine.fromJson(Map<String, dynamic> json) => ReportMedicine(
        name: json['query'] as String? ?? json['drug'] as String? ?? '',
        type: json['type'] as String?,
        endDate: DateTime.tryParse(json['end_date'] as String? ?? ''),
        status: json['status'] as String?,
      );

  /// As the user typed it.
  final String name;

  /// regular, until_better, set_days, or null when the app sent only the name.
  final String? type;
  final DateTime? endDate;

  /// active, finished, not_started or null.
  final String? status;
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
    this.time = const [],
    this.mentionedMedicines = const [],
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
      time: [
        for (final t in (json['time'] as List<dynamic>?) ?? const [])
          TimePhrase.fromJson(t as Map<String, dynamic>),
      ],
      mentionedMedicines: [
        for (final m
            in (json['mentioned_medicines'] as List<dynamic>?) ?? const [])
          MentionedMedicine.fromJson(m as Map<String, dynamic>),
      ],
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

  /// Time phrases in the note, in the order written.
  final List<TimePhrase> time;

  /// Medicines written in the note that are not in the list.
  final List<MentionedMedicine> mentionedMedicines;
}

/// The POST /report answer: note details and a result for each symptom.
class ReportResponse {
  const ReportResponse({
    required this.note,
    required this.unknownMedicines,
    required this.results,
    this.medicines = const [],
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
      medicines: [
        for (final m in (json['medicines'] as List<dynamic>?) ?? const [])
          ReportMedicine.fromJson(m as Map<String, dynamic>),
      ],
    );
  }

  final NoteInfo note;

  /// Medicines not found in the database (as the user typed them).
  final List<String> unknownMedicines;
  final List<SymptomResult> results;

  /// The medicines that were found, with their type and dates when the app sent them.
  final List<ReportMedicine> medicines;
}

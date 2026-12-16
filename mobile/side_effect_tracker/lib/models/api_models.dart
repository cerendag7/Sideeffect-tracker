import 'package:side_effect_tracker/logic/frequency_mapper.dart';
import 'package:side_effect_tracker/models/side_effect.dart';

/// GET /drugs/{name}/side-effects cevabından ihtiyacımız olan kısım.
class DrugLookup {
  const DrugLookup({required this.drug, required this.sideEffectCount});

  /// Backend'in bulduğu ilaç adı ("Aspirn" yazılsa bile "aspirin").
  final String drug;
  final int sideEffectCount;
}

/// Sunucuya ulaşılamadı veya beklenmeyen cevap geldi.
class ApiException implements Exception {
  const ApiException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// İlaç veritabanında yok (404). Backend yakın adları öneri olarak gönderir.
class DrugNotFoundException implements Exception {
  const DrugNotFoundException(this.message, {this.suggestions = const []});

  final String message;
  final List<String> suggestions;
}

/// Bir belirtinin, bir ilaçla eşleşmesi.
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

  /// Etiketin en ciddi uyarı bölümünde (boxed warning) geçiyor.
  final bool boxedWarning;

  /// openFDA rapor sayısı; openFDA'ya ulaşılamadıysa null.
  final int? fdaReports;

  /// Ekranda gösterilen etiket (Common / Rare / Unknown).
  Frequency get frequency => frequencyFromBackend(
        text: frequencyText,
        lower: frequencyLower,
        upper: frequencyUpper,
      );
}

/// Notta bulunan bir belirtinin kontrol sonucu.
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

  /// Kullanıcının ilaçlarından en az biri bu belirtiyi etikette listeliyor.
  final bool isKnownSideEffect;
  final List<DrugMatch> matches;
}

/// Notun nasıl işlendiği (POST /report cevabındaki `note` alanı).
class NoteInfo {
  const NoteInfo({
    required this.text,
    required this.method,
    required this.symptoms,
    required this.unmatched,
    this.warning,
  });

  factory NoteInfo.fromJson(Map<String, dynamic> json) {
    return NoteInfo(
      text: json['text'] as String? ?? '',
      method: json['method'] as String? ?? 'dictionary',
      symptoms: List<String>.from((json['symptoms'] as List<dynamic>?) ?? const []),
      unmatched: List<String>.from((json['unmatched'] as List<dynamic>?) ?? const []),
      warning: json['warning'] as String?,
    );
  }

  final String text;

  /// "gemini" veya "dictionary" (Gemini kullanılamadıysa basit kelime eşleme).
  final String method;
  final List<String> symptoms;

  /// Bulunan ama veritabanında olmayan, bu yüzden kontrol edilmeyen belirtiler.
  final List<String> unmatched;

  /// Yedek yöntemin neden kullanıldığı; normalde null.
  final String? warning;
}

/// POST /report cevabı: not bilgisi + her belirti için sonuç.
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

  /// Veritabanında bulunamayan ilaçlar (kullanıcının yazdığı biçimde).
  final List<String> unknownMedicines;
  final List<SymptomResult> results;
}

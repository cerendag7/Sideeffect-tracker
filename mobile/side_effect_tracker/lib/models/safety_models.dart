/// The part of the POST /safety answer that the app shows.
/// Severity words come from the backend: contraindicated > boxed_warning > interaction / warning.
class SafetyReport {
  const SafetyReport({
    required this.interactions,
    required this.doubles,
    required this.allergyAlerts,
    required this.conditionAlerts,
    this.pregnancyAlerts = const [],
    required this.unknownMedicines,
    required this.unrecognizedAllergies,
    required this.unrecognizedConditions,
    required this.disclaimer,
  });

  factory SafetyReport.fromJson(Map<String, dynamic> json) {
    List<Map<String, dynamic>> maps(String key) => [
          for (final item in (json[key] as List<dynamic>?) ?? const [])
            item as Map<String, dynamic>,
        ];
    List<String> strings(Object? value) =>
        [for (final item in (value as List<dynamic>?) ?? const []) '$item'];

    final unrecognized =
        (json['unrecognized'] as Map<String, dynamic>?) ?? const {};
    return SafetyReport(
      interactions: maps('interactions').map(InteractionAlert.fromJson).toList(),
      doubles: maps('doubles').map(DoubleAlert.fromJson).toList(),
      allergyAlerts: maps('allergy_alerts').map(AllergyAlert.fromJson).toList(),
      conditionAlerts:
          maps('condition_alerts').map(ConditionAlert.fromJson).toList(),
      pregnancyAlerts:
          maps('pregnancy_alerts').map(PregnancyAlert.fromJson).toList(),
      unknownMedicines: [
        for (final m in maps('unknown_medicines')) m['query'] as String? ?? '',
      ],
      unrecognizedAllergies: strings(unrecognized['allergies']),
      unrecognizedConditions: strings(unrecognized['conditions']),
      disclaimer: json['disclaimer'] as String? ?? '',
    );
  }

  final List<InteractionAlert> interactions;
  final List<DoubleAlert> doubles;
  final List<AllergyAlert> allergyAlerts;
  final List<ConditionAlert> conditionAlerts;

  /// Medicines to avoid or ask the doctor about in pregnancy or breastfeeding.
  final List<PregnancyAlert> pregnancyAlerts;
  final List<String> unknownMedicines;
  final List<String> unrecognizedAllergies;
  final List<String> unrecognizedConditions;
  final String disclaimer;

  /// Nothing to warn about (this is NOT proof that the medicines are safe).
  bool get isEmpty =>
      interactions.isEmpty &&
      doubles.isEmpty &&
      allergyAlerts.isEmpty &&
      conditionAlerts.isEmpty &&
      pregnancyAlerts.isEmpty;
}

/// Two medicines whose labels mention each other.
class InteractionAlert {
  const InteractionAlert({
    required this.drugs,
    required this.severity,
    required this.evidence,
  });

  factory InteractionAlert.fromJson(Map<String, dynamic> json) {
    return InteractionAlert(
      drugs: [for (final d in (json['drugs'] as List<dynamic>?) ?? const []) '$d'],
      severity: json['severity'] as String? ?? 'interaction',
      evidence: [
        for (final e in (json['evidence'] as List<dynamic>?) ?? const [])
          if ((e as Map<String, dynamic>)['text'] != null) e['text'] as String,
      ],
    );
  }

  final List<String> drugs;
  final String severity;

  /// Sentences from the drug labels: they show why the warning exists.
  final List<String> evidence;
}

/// The same ingredient or the same drug class twice (for example two NSAIDs).
class DoubleAlert {
  const DoubleAlert({required this.type, required this.name, required this.drugs});

  factory DoubleAlert.fromJson(Map<String, dynamic> json) {
    return DoubleAlert(
      type: json['type'] as String? ?? '',
      name: json['name'] as String? ?? '',
      drugs: [for (final d in (json['drugs'] as List<dynamic>?) ?? const []) '$d'],
    );
  }

  /// "same_ingredient" or "same_class".
  final String type;
  final String name;
  final List<String> drugs;
}

/// A medicine that may clash with an allergy of the user.
class AllergyAlert {
  const AllergyAlert({
    required this.allergy,
    required this.drug,
    required this.message,
  });

  factory AllergyAlert.fromJson(Map<String, dynamic> json) {
    return AllergyAlert(
      allergy: json['allergy'] as String? ?? '',
      drug: json['drug'] as String? ?? '',
      message: json['message'] as String? ?? '',
    );
  }

  final String allergy;
  final String drug;
  final String message;
}

/// A medicine that is risky with a health condition (for example pregnancy).
class ConditionAlert {
  const ConditionAlert({
    required this.condition,
    required this.drug,
    required this.severity,
    required this.evidence,
  });

  factory ConditionAlert.fromJson(Map<String, dynamic> json) {
    return ConditionAlert(
      condition: json['condition'] as String? ?? '',
      drug: json['drug'] as String? ?? '',
      severity: json['severity'] as String? ?? 'warning',
      evidence: [
        for (final e in (json['evidence'] as List<dynamic>?) ?? const []) '$e',
      ],
    );
  }

  final String condition;
  final String drug;
  final String severity;
  final List<String> evidence;
}

/// A medicine that needs care in pregnancy or while breastfeeding (`pregnancy_alerts`).
/// Severity: contraindicated (do not use) > boxed_warning > warning > info (ask your doctor).
class PregnancyAlert {
  const PregnancyAlert({
    required this.status,
    required this.drug,
    required this.severity,
    required this.message,
    required this.evidence,
  });

  factory PregnancyAlert.fromJson(Map<String, dynamic> json) {
    return PregnancyAlert(
      status: json['status'] as String? ?? 'pregnant',
      drug: json['drug'] as String? ?? '',
      severity: json['severity'] as String? ?? 'warning',
      message: json['message'] as String? ?? '',
      evidence: [
        for (final e in (json['evidence'] as List<dynamic>?) ?? const []) '$e',
      ],
    );
  }

  /// "pregnant" or "breastfeeding".
  final String status;
  final String drug;
  final String severity;
  final String message;

  /// Sentences from the drug label: they show why the warning exists.
  final List<String> evidence;
}

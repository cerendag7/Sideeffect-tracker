import 'package:side_effect_tracker/logic/alert_rules.dart';
import 'package:side_effect_tracker/logic/report_summary.dart';
import 'package:side_effect_tracker/models/api_models.dart';
import 'package:side_effect_tracker/models/side_effect.dart';

/// Text for "Why this alert?": explains which rule of alertFor() was used.
/// The order of the rules must be the same as in alertFor().
String alertReason(SymptomResult result) {
  final symptom = result.symptom;
  if (isRedFlag(symptom)) return redFlagReason(symptom);
  if (!result.isKnownSideEffect) {
    return 'None of your medicines lists $symptom on its label.';
  }
  if (!result.isLinkedSideEffect) {
    final names = result.unlinkedMatches.map((m) => m.drug).join(' and ');
    return 'The label of $names lists $symptom, but the dates do not fit: you '
        'were not taking it when the symptom began, so it is not linked to it.';
  }

  final linked = result.linkedMatches;
  final boxed = [
    for (final m in linked)
      if (m.boxedWarning) m.drug,
  ];
  if (boxed.isNotEmpty) {
    return 'The label of ${boxed.join(' and ')} names $symptom in its boxed '
        'warning, the most serious kind of label warning.';
  }

  final frequency = summaryFrequency(linked);
  final drugs = [
    for (final m in linked)
      if (m.frequency == frequency) m.drug,
  ].join(' and ');
  return switch (frequency) {
    Frequency.rare =>
      'The label of $drugs lists $symptom as rare (fewer than 1 in 100 people).',
    Frequency.common =>
      'The label of $drugs lists $symptom as common (1 in 100 people or more).',
    Frequency.unknown =>
      'The label of $drugs lists $symptom, without saying how often it happens.',
  };
}

String redFlagReason(String symptom) =>
    '$symptom is on the emergency list of this app. It always gives a red '
    'alert, whatever your medicines are.';

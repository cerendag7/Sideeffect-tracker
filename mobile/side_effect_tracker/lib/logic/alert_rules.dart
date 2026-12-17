import 'package:side_effect_tracker/logic/red_flag_matcher.dart';
import 'package:side_effect_tracker/models/side_effect.dart';

/// How serious the alert is; decides the colour and icon on screen.
enum AlertLevel { info, warning, urgent }

/// The alert shown on screen.
class Alert {
  const Alert({required this.level, required this.title, required this.message});

  final AlertLevel level;
  final String title;
  final String message;
}

/// Symptoms that need a doctor immediately, whatever their frequency.
/// The first three names are the demo scenarios of the app; the last four are the (MedDRA)
/// names the backend sends. Both are listed so that "Dyspnoea" also gives a red alert.
const List<String> redFlagSymptoms = [
  'Chest pain',
  'Difficulty breathing',
  'Severe allergic reaction',
  'Dyspnoea',
  'Anaphylactic reaction',
  'Hypersensitivity',
  'Angioedema',
];

bool isRedFlag(String symptom) {
  final key = symptom.trim().toLowerCase();
  return redFlagSymptoms.any((s) => s.toLowerCase() == key);
}

/// The (MedDRA) names the backend uses for the same emergency. To avoid two alerts, the app's
/// own finding is hidden when the backend already returned a symptom of the same group.
const Map<String, List<String>> redFlagBackendNames = {
  'Chest pain': ['Chest pain'],
  'Difficulty breathing': ['Difficulty breathing', 'Dyspnoea'],
  'Severe allergic reaction': [
    'Severe allergic reaction',
    'Anaphylactic reaction',
    'Hypersensitivity',
    'Angioedema',
  ],
};

/// Safety net: the app searches the note itself, in case the backend misses an emergency.
/// The rules are in red_flag_matcher.dart (typing mistakes are found too).
/// It also warns for "no chest pain": that is the safe side.
List<String> redFlagsInNote(String note) {
  final found = {for (final hit in findRedFlags(note)) hit.flag};
  return [
    for (final flag in [chestPain, difficultyBreathing, severeAllergy])
      if (found.contains(flag)) flag,
  ];
}

/// Are [flag] ('Difficulty breathing') and [backendSymptom] ('Dyspnoea') the same emergency?
bool isSameRedFlag(String flag, String backendSymptom) {
  final key = backendSymptom.trim().toLowerCase();
  return (redFlagBackendNames[flag] ?? const <String>[])
      .any((name) => name.toLowerCase() == key);
}

/// Alert rule: first red flag, then boxed warning, then frequency.
/// [frequency] null means the symptom is not a known side effect of the medicine.
/// [boxedWarning] true means the symptom is in the most serious warning section of the label.
Alert alertFor({
  required String symptom,
  Frequency? frequency,
  bool boxedWarning = false,
}) {
  // Rule 1: red-flag symptom -> urgent alert, whatever the frequency.
  if (isRedFlag(symptom)) {
    return Alert(
      level: AlertLevel.urgent,
      title: 'Seek medical help now',
      message: '$symptom can be serious. Call emergency services or '
          'see a doctor immediately.',
    );
  }

  // Rule 2: in the boxed warning of the label -> serious warning, whatever the frequency.
  if (boxedWarning) {
    return Alert(
      level: AlertLevel.warning,
      title: 'Serious warning on the label',
      message: '$symptom is named in the boxed warning on the label of this '
          'medicine, the most serious kind of label warning. '
          'Talk to your doctor or pharmacist.',
    );
  }

  // switch expression: Dart checks at compile time that every case
  // (common, rare, unknown, null) is handled.
  return switch (frequency) {
    // Rule 3: rare side effect -> warning, ask a doctor.
    Frequency.rare => Alert(
        level: AlertLevel.warning,
        title: 'Rare side effect',
        message: '$symptom is a rare side effect. '
            'Contact your doctor or pharmacist.',
      ),
    // Rule 4: common side effect -> info note.
    Frequency.common => Alert(
        level: AlertLevel.info,
        title: 'Common side effect',
        message: '$symptom is a common side effect. '
            'Tell your doctor if it continues or gets worse.',
      ),
    // Rule 5: known side effect without a frequency on the label -> info note.
    Frequency.unknown => Alert(
        level: AlertLevel.info,
        title: 'Known side effect',
        message: '$symptom is a listed side effect, but the label gives no '
            'frequency. Tell your doctor if it continues or gets worse.',
      ),
    // Rule 6: not a known side effect -> info note.
    null => Alert(
        level: AlertLevel.info,
        title: 'Not a listed side effect',
        message: '$symptom is not listed for your medicines. '
            'Mention it to your doctor if it continues.',
      ),
  };
}

/// One row of the alert rules table (shown on screen and in the docs).
class AlertRule {
  const AlertRule({
    required this.symptomType,
    required this.frequency,
    required this.whenShown,
    required this.level,
  });

  final String symptomType;
  final String frequency;
  final String whenShown;
  final AlertLevel level;
}

/// Exactly the same rules as alertFor(); a test checks this.
const List<AlertRule> alertRulesTable = [
  AlertRule(
    symptomType: 'Red flag: chest pain, difficulty breathing (dyspnoea), '
        'severe allergic reaction (anaphylactic reaction, hypersensitivity, angioedema)',
    frequency: 'Any (Common, Rare or not listed)',
    whenShown: 'Always, immediately, in red: seek medical help now',
    level: AlertLevel.urgent,
  ),
  AlertRule(
    symptomType: 'Side effect in the boxed warning of the label',
    frequency: 'Any',
    whenShown: 'Always, in orange: serious label warning, talk to your doctor',
    level: AlertLevel.warning,
  ),
  AlertRule(
    symptomType: 'Known side effect',
    frequency: 'Rare',
    whenShown: 'Always: contact your doctor or pharmacist',
    level: AlertLevel.warning,
  ),
  AlertRule(
    symptomType: 'Known side effect',
    frequency: 'Common',
    whenShown: 'Info note: tell your doctor if it continues or gets worse',
    level: AlertLevel.info,
  ),
  AlertRule(
    symptomType: 'Known side effect',
    frequency: 'Unknown (label gives none)',
    whenShown: 'Info note: tell your doctor if it continues or gets worse',
    level: AlertLevel.info,
  ),
  AlertRule(
    symptomType: 'Not a known side effect',
    frequency: '-',
    whenShown: 'Info note: mention it to your doctor if it continues',
    level: AlertLevel.info,
  ),
];

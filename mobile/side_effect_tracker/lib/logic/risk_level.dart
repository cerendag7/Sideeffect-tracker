import 'package:side_effect_tracker/logic/alert_rules.dart';

/// Overall risk level of a note. Not a medical score: it sums up the most serious alert.
enum RiskLevel {
  none('None'),
  low('Low'),
  medium('Medium'),
  high('High');

  const RiskLevel(this.label);
  final String label;
}

RiskLevel riskForAlert(AlertLevel level) => switch (level) {
      AlertLevel.urgent => RiskLevel.high,
      AlertLevel.warning => RiskLevel.medium,
      AlertLevel.info => RiskLevel.low,
    };

/// The most serious alert decides; none if there is no alert.
RiskLevel overallRisk(Iterable<AlertLevel> levels) {
  var highest = RiskLevel.none;
  for (final level in levels) {
    final risk = riskForAlert(level);
    if (risk.index > highest.index) highest = risk;
  }
  return highest;
}

/// The single sentence under the indicator.
String riskMessage(RiskLevel level) => switch (level) {
      RiskLevel.high =>
        'An emergency symptom was found. Act on the red alert first.',
      RiskLevel.medium =>
        'At least one alert to discuss with your doctor or pharmacist.',
      RiskLevel.low => 'Nothing urgent was found. Keep an eye on it.',
      RiskLevel.none => 'No alert for this note. If you feel unwell, '
          'contact a doctor anyway.',
    };

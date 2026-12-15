import 'package:side_effect_tracker/models/side_effect.dart';

/// Uyarının önem düzeyi; ekrandaki renk ve ikon buna göre seçilir.
enum AlertLevel { info, warning, urgent }

/// Ekranda gösterilecek uyarı.
class Alert {
  const Alert({required this.level, required this.title, required this.message});

  final AlertLevel level;
  final String title;
  final String message;
}

/// Sıklıktan bağımsız olarak hemen doktora başvurulması gereken belirtiler.
/// İlk üç ad uygulamadaki örnek senaryolar; son dördü backend'in (MedDRA) gönderdiği
/// adlardır. Backend "Dyspnoea" gönderirse de kırmızı uyarı çıksın diye ikisi de listede.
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

/// Uyarı kuralı: önce red-flag kontrolü, sonra sıklık.
/// [frequency] null ise belirti, ilacın bilinen yan etkileri arasında yok demektir.
Alert alertFor({required String symptom, Frequency? frequency}) {
  // Kural 1: Red-flag belirti -> sıklık ne olursa olsun acil uyarı.
  if (isRedFlag(symptom)) {
    return Alert(
      level: AlertLevel.urgent,
      title: 'Seek medical help now',
      message: '$symptom can be serious. Call emergency services or '
          'see a doctor immediately.',
    );
  }

  // switch ifadesi: Dart her durumun (common, rare, null) ele alındığını derlerken kontrol eder.
  return switch (frequency) {
    // Kural 2: Nadir yan etki -> uyarı, doktora danış.
    Frequency.rare => Alert(
        level: AlertLevel.warning,
        title: 'Rare side effect',
        message: '$symptom is a rare side effect. '
            'Contact your doctor or pharmacist.',
      ),
    // Kural 3: Sık görülen yan etki -> bilgi notu.
    Frequency.common => Alert(
        level: AlertLevel.info,
        title: 'Common side effect',
        message: '$symptom is a common side effect. '
            'Tell your doctor if it continues or gets worse.',
      ),
    // Kural 4: Bilinen yan etki değil -> bilgi notu.
    null => Alert(
        level: AlertLevel.info,
        title: 'Not a listed side effect',
        message: '$symptom is not listed for your medicines. '
            'Mention it to your doctor if it continues.',
      ),
  };
}

/// Uyarı kuralları tablosunun bir satırı (ekranda ve dokümanda gösterilir).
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

/// alertFor() ile birebir aynı kurallar; test bu uyumu kontrol eder.
const List<AlertRule> alertRulesTable = [
  AlertRule(
    symptomType: 'Red flag: chest pain, difficulty breathing (dyspnoea), '
        'severe allergic reaction (anaphylactic reaction, hypersensitivity, angioedema)',
    frequency: 'Any (Common, Rare or not listed)',
    whenShown: 'Always, immediately, in red: seek medical help now',
    level: AlertLevel.urgent,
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
    symptomType: 'Not a known side effect',
    frequency: '-',
    whenShown: 'Info note: mention it to your doctor if it continues',
    level: AlertLevel.info,
  ),
];

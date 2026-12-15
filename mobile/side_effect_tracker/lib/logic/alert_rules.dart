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

/// Güvenlik ağı: backend'in kelime eşlemesi bir acil belirtiyi kaçırsa bile uygulama
/// notun metninde bu ifadeleri kendisi arar. Anahtar = ekranda gösterilen belirti adı.
const Map<String, List<String>> redFlagPhrases = {
  'Chest pain': [
    'chest pain',
    'chest tightness',
    'tight chest',
    'pain in my chest',
    'pressure in my chest',
  ],
  'Difficulty breathing': [
    'difficulty breathing',
    'trouble breathing',
    'hard to breathe',
    'shortness of breath',
    'short of breath',
    'cannot breathe',
    "can't breathe",
    'cant breathe',
    'dyspnea',
    'dyspnoea',
  ],
  'Severe allergic reaction': [
    'severe allergic',
    'allergic reaction',
    'anaphyla',
    'swollen face',
    'swollen tongue',
    'swollen lips',
    'swelling of the face',
    'swelling of the throat',
    'throat swelling',
  ],
};

/// Backend'in aynı acil durum için kullandığı (MedDRA) adlar; çift uyarı çıkmasın diye
/// yerel bulgu, backend aynı gruptan bir belirti döndürdüyse gösterilmez.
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

/// Notun metninde geçen acil belirtileri döndürür (büyük/küçük harf fark etmez).
/// Basit ifade araması: "no chest pain" gibi olumsuz cümlede de uyarır; güvenli taraf bu.
List<String> redFlagsInNote(String note) {
  final text = note.toLowerCase().replaceAll('’', "'");
  return [
    for (final entry in redFlagPhrases.entries)
      if (entry.value.any(text.contains)) entry.key,
  ];
}

/// [flag] (ör. 'Difficulty breathing') ile [backendSymptom] (ör. 'Dyspnoea') aynı acil durum mu?
bool isSameRedFlag(String flag, String backendSymptom) {
  final key = backendSymptom.trim().toLowerCase();
  return (redFlagBackendNames[flag] ?? const <String>[])
      .any((name) => name.toLowerCase() == key);
}

/// Uyarı kuralı: önce red-flag, sonra boxed warning, en son sıklık.
/// [frequency] null ise belirti, ilacın bilinen yan etkileri arasında yok demektir.
/// [boxedWarning] true ise belirti ilacın etiketinde en ciddi uyarı bölümünde geçer.
Alert alertFor({
  required String symptom,
  Frequency? frequency,
  bool boxedWarning = false,
}) {
  // Kural 1: Red-flag belirti -> sıklık ne olursa olsun acil uyarı.
  if (isRedFlag(symptom)) {
    return Alert(
      level: AlertLevel.urgent,
      title: 'Seek medical help now',
      message: '$symptom can be serious. Call emergency services or '
          'see a doctor immediately.',
    );
  }

  // Kural 2: Etiketin boxed warning bölümünde geçiyorsa sıklık ne olursa olsun ciddi uyarı.
  if (boxedWarning) {
    return Alert(
      level: AlertLevel.warning,
      title: 'Serious warning on the label',
      message: '$symptom is named in the boxed warning on the label of this '
          'medicine, the most serious kind of label warning. '
          'Talk to your doctor or pharmacist.',
    );
  }

  // switch ifadesi: Dart her durumun (common, rare, unknown, null) ele alındığını
  // derlerken kontrol eder.
  return switch (frequency) {
    // Kural 3: Nadir yan etki -> uyarı, doktora danış.
    Frequency.rare => Alert(
        level: AlertLevel.warning,
        title: 'Rare side effect',
        message: '$symptom is a rare side effect. '
            'Contact your doctor or pharmacist.',
      ),
    // Kural 4: Sık görülen yan etki -> bilgi notu.
    Frequency.common => Alert(
        level: AlertLevel.info,
        title: 'Common side effect',
        message: '$symptom is a common side effect. '
            'Tell your doctor if it continues or gets worse.',
      ),
    // Kural 5: Bilinen yan etki ama etikette sıklık yok -> bilgi notu.
    Frequency.unknown => Alert(
        level: AlertLevel.info,
        title: 'Known side effect',
        message: '$symptom is a listed side effect, but the label gives no '
            'frequency. Tell your doctor if it continues or gets worse.',
      ),
    // Kural 6: Bilinen yan etki değil -> bilgi notu.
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

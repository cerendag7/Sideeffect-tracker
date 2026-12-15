import 'package:side_effect_tracker/logic/alert_rules.dart';
import 'package:side_effect_tracker/models/api_models.dart';
import 'package:side_effect_tracker/models/side_effect.dart';

/// Bir belirtinin birden fazla ilaçla eşleşmesi durumunda uyarı için tek sıklık seçer:
/// en nadir olan öne çıkar (Rare > Common > Unknown), çünkü beklenmedik yan etki daha önemli.
Frequency summaryFrequency(List<DrugMatch> matches) {
  final all = matches.map((m) => m.frequency).toList();
  if (all.contains(Frequency.rare)) return Frequency.rare;
  if (all.contains(Frequency.common)) return Frequency.common;
  return Frequency.unknown;
}

/// Backend sonucundan ekranda gösterilecek uyarıyı üretir.
/// Red-flag kontrolü alertFor() içinde yapılır; belirti ilacın yan etkisi olmasa bile
/// ("nefes alamıyorum") acil uyarı çıkar.
Alert alertForResult(SymptomResult result) {
  if (!result.isKnownSideEffect) {
    return alertFor(symptom: result.symptom);
  }
  return alertFor(
    symptom: result.symptom,
    frequency: summaryFrequency(result.matches),
    boxedWarning: result.matches.any((m) => m.boxedWarning),
  );
}

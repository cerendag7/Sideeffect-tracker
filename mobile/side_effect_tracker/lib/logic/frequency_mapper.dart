import 'package:side_effect_tracker/models/side_effect.dart';

/// Backend'in sıklık alanını (`frequency`, `freq_lower`, `freq_upper`) uygulamanın
/// üç etiketinden birine çevirir: Common, Rare veya Unknown.
///
/// Backend şunları gönderebilir: "21%", "common", "rare", "postmarketing" veya null
/// (OnSIDES verisinde sıklık yoktur). Sınır: %1. %1 ve üstü Common, altı Rare
/// (etikette "uncommon", "rare", "very rare" olanlar da %1'in altındadır).
Frequency frequencyFromBackend({String? text, double? lower, double? upper}) {
  final label = (text ?? '').trim().toLowerCase();

  // Önce etiketteki kelimeye bak.
  switch (label) {
    case 'very common':
    case 'common':
    case 'frequent':
      return Frequency.common;
    case 'uncommon':
    case 'infrequent':
    case 'rare':
    case 'very rare':
      return Frequency.rare;
    case 'postmarketing':
      // Pazara çıktıktan sonra bildirilmiş; sayısal bir sıklığı yok.
      return Frequency.unknown;
  }

  // "21%" gibi yüzdeler: sayıya göre karar ver.
  final value = lower ?? upper;
  if (value == null) return Frequency.unknown;
  return value >= 0.01 ? Frequency.common : Frequency.rare;
}

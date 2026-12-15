# Uyarı kuralları tablosu (Hafta 4)

Kod karşılığı: `side_effect_tracker/lib/logic/alert_rules.dart` → `alertFor()` ve `alertRulesTable`.
Aynı tablo uygulamada **Report → Alert rules** bölümünde de görünür.

Kurallar yukarıdan aşağıya kontrol edilir; ilk uyan kural uygulanır.

| # | Belirti türü | Yan etki sıklığı | Uyarı ne zaman / nasıl gösterilir | Düzey |
|---|---|---|---|---|
| 1 | **Red flag:** göğüs ağrısı (chest pain), nefes darlığı (difficulty breathing / dyspnoea), ciddi alerjik reaksiyon (severe allergic reaction / anaphylactic reaction, hypersensitivity, angioedema) | Fark etmez (Common, Rare veya listede yok) | **Her zaman, hemen, kırmızı kartla:** "Seek medical help now" — acil servisi ara veya hemen doktora git | Urgent 🔴 |
| 2 | İlacın bilinen yan etkisi | **Rare** | Her zaman, turuncu kartla: doktoruna veya eczacına danış | Warning 🟠 |
| 3 | İlacın bilinen yan etkisi | **Common** | Bilgi notu (mavi): devam eder veya kötüleşirse doktoruna söyle | Info 🔵 |
| 4 | İlacın bilinen yan etkisi değil | — | Bilgi notu (mavi): devam ederse doktoruna söyle | Info 🔵 |

## Neden bu sıra?
- Red-flag kontrolü **sıklıktan önce** yapılır. Göğüs ağrısı bir ilaç için "Common" olarak listelenmiş olsa bile acil uyarı gösterilmelidir; sıklık bilgisi aciliyeti düşürmemelidir.
- Nadir yan etki, beklenmedik olduğu için sık görülen yan etkiden daha yüksek düzeyde uyarı alır.

## Not
Bu bir eğitim prototipidir; tıbbi tavsiye değildir. Örnek veriler elle yazılmıştır. Gerçek sıklıklar 5–6. haftada backend'den (SIDER / openFDA) gelecek.

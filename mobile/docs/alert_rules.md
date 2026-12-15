# Uyarı kuralları tablosu (Hafta 4, Hafta 6'da genişletildi)

Kod karşılığı: `side_effect_tracker/lib/logic/alert_rules.dart` → `alertFor()` ve `alertRulesTable`.
Aynı tablo uygulamada **Report → Alert rules** bölümünde de görünür.

Kurallar yukarıdan aşağıya kontrol edilir; ilk uyan kural uygulanır.

| # | Belirti türü | Yan etki sıklığı | Uyarı ne zaman / nasıl gösterilir | Düzey |
|---|---|---|---|---|
| 1 | **Red flag:** göğüs ağrısı (chest pain), nefes darlığı (difficulty breathing / dyspnoea), ciddi alerjik reaksiyon (severe allergic reaction / anaphylactic reaction, hypersensitivity, angioedema) | Fark etmez (Common, Rare, Unknown veya listede yok) | **Her zaman, hemen, kırmızı kartla:** "Seek medical help now" — acil servisi ara veya hemen doktora git | Urgent 🔴 |
| 2 | İlacın etiketinde **boxed warning** (en ciddi uyarı bölümü) içinde geçen yan etki | Fark etmez | Her zaman, turuncu kartla: "Serious warning on the label" — doktoruna veya eczacına danış | Warning 🟠 |
| 3 | İlacın bilinen yan etkisi | **Rare** (%1'in altı) | Her zaman, turuncu kartla: doktoruna veya eczacına danış | Warning 🟠 |
| 4 | İlacın bilinen yan etkisi | **Common** (%1 ve üstü) | Bilgi notu (mavi): devam eder veya kötüleşirse doktoruna söyle | Info 🔵 |
| 5 | İlacın bilinen yan etkisi | **Unknown** (etikette sıklık yok) | Bilgi notu (mavi): devam eder veya kötüleşirse doktoruna söyle | Info 🔵 |
| 6 | İlacın bilinen yan etkisi değil | — | Bilgi notu (mavi): devam ederse doktoruna söyle | Info 🔵 |

## Backend sıklığı nasıl Common / Rare / Unknown olur?
`lib/logic/frequency_mapper.dart` → `frequencyFromBackend()`. Önce etiketteki kelime, sonra sayı:

| Backend `frequency` | Etiket |
|---|---|
| `very common`, `common`, `frequent` | Common |
| `uncommon`, `infrequent`, `rare`, `very rare` | Rare |
| `postmarketing` | Unknown (sayısal sıklığı yok) |
| `"21%"` gibi yüzde | `freq_lower` ≥ 0.01 ise Common, değilse Rare |
| `null` (OnSIDES verisinde sıklık yok) | Unknown |

Bir belirti birden fazla ilaçla eşleşirse uyarı için en nadir olan seçilir (Rare > Common > Unknown), çünkü beklenmedik yan etki daha önemlidir.

## Neden bu sıra?
- Red-flag kontrolü **her şeyden önce** yapılır. Göğüs ağrısı bir ilaç için "Common" olarak listelenmiş olsa veya hiç listelenmemiş olsa bile acil uyarı gösterilmelidir; sıklık bilgisi aciliyeti düşürmemelidir.
- Boxed warning sıklıktan önce gelir: etiketin en ciddi uyarısında geçen bir yan etki, sık görülse bile ciddiye alınmalıdır.
- **Güvenlik ağı:** Backend'in kelime eşlemesi "chest pain" veya "difficulty breathing" ifadesini kaçırabilir (Gemini anahtarı yokken oldu). Bu yüzden uygulama notun metninde acil ifadeleri kendisi de arar (`redFlagsInNote`) ve bulursa kırmızı kart gösterir; internet yokken de çalışır. Backend aynı acil durumu zaten bulduysa çift kart çıkmaz. Sınırı: basit ifade araması olduğu için "no chest pain" gibi olumsuz cümlede de uyarır; güvenli taraf budur.
- Backend, kırmızı bayrak belirtilerini MedDRA adlarıyla gönderir (Dyspnoea, Anaphylactic reaction, Hypersensitivity, Angioedema); bu adlar listede olmasaydı "nefes alamıyorum" notu kırmızı uyarı üretmezdi.

## Not
Bu bir eğitim prototipidir; tıbbi tavsiye değildir. Boxed warning verisi OnSIDES'tan gelir; OnSIDES bir yapay zekâ modeliyle üretildiği için hatalar içerebilir (bkz. `backend/DATA.md`).

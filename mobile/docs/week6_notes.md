# Hafta 6 — Günlük notu → rapor (backend ile entegrasyon)

## Ne yapıldı
- Report ekranında iki görünüm: **Live** (gerçek rapor, varsayılan) ve **Sample** (4. haftadaki örnek veri ve kırmızı bayrak demosu).
- **Live:** "Check my latest note" düğmesi, kayıtlı ilaçları ve günlüğün en yeni notunu `POST /report`'a gönderir. Gelen cevap ekranda gösterilir:
  - notta bulunan her belirti için uyarı kartı (kırmızı / turuncu / mavi),
  - hangi ilaçta olduğu, etiketteki sıklık, FDA rapor sayısı, boxed warning,
  - notun nasıl işlendiği (Gemini mi, basit kelime eşleme mi) ve varsa uyarısı,
  - bulunamayan ilaçlar ve kontrol edilemeyen belirtiler.
- **Uyarı kuralları genişletildi:** backend'in MedDRA kırmızı bayrak adları (Dyspnoea, Anaphylactic reaction, Hypersensitivity, Angioedema), **boxed warning** ve **Unknown** sıklık (`docs/alert_rules.md`).
- **Sıklık eşlemesi:** backend'in `"21%"`, `"common"`, `"postmarketing"`, `null` değerleri Common / Rare / Unknown olur (`lib/logic/frequency_mapper.dart`).

## Dosyalar ve nedenleri
| Dosya | Neden |
|---|---|
| `lib/logic/frequency_mapper.dart` | Backend sıklığını uygulamanın 3 etiketine çevirir; saf Dart, testli |
| `lib/logic/report_summary.dart` | Bir belirti birden çok ilaçla eşleşirse en nadir sıklığı seçer; sonuçtan uyarı üretir |
| `lib/logic/alert_rules.dart` | `boxedWarning` parametresi, Unknown durumu, yeni kırmızı bayrak adları |
| `lib/widgets/live_report_view.dart` | Canlı raporun arayüzü: düğme, yükleniyor, hata, sonuç kartları |
| `lib/screens/side_effect_report_screen.dart` | Live / Sample geçişi (`SegmentedButton`) |
| `lib/widgets/frequency_badge.dart` | Unknown için gri rozet |
| `test/frequency_test.dart`, `test/live_report_test.dart` | Eşleme, uyarı seçimi ve ekran akışı |

## Neden böyle?
- **Karar uygulamada değil backend'de verilmez, bizde.** Backend "bu belirti bu ilacın bilinen yan etkisi mi" der; ne kadar acil olduğuna `alertFor()` karar verir. Kırmızı bayrak her zaman önce kontrol edilir.
- **Kırmızı bayrak listede olmayan belirtide de çalışır.** "Nefes alamıyorum" ilacın yan etkisi olmasa da acil uyarı çıkarır (`alertForResult`).
- **Sample görünümü durur.** Sunucu yokken veya sunumda internet yokken 4. haftanın demosu çalışır.
- **Yükleme göstergesi ve 90 sn zaman aşımı:** ilk kontrol openFDA ve Gemini yüzünden birkaç saniye sürebilir.

## Veri nerede tutuluyor?
Notlar ve ilaçlar telefonda. Rapor sonucu **saklanmaz**, her basışta backend'den yeniden istenir (ekranın state'inde, bellekte durur).

## Sunumda anlatılabilecek teknik karar
> "Backend sadece 'bu belirti bu ilacın yan etkisi mi, hangi sıklıkta' bilgisini verir. Aciliyet kararını uygulamadaki `alertFor()` fonksiyonu verir: önce kırmızı bayrak, sonra boxed warning, en son sıklık. Backend'in yeni alanları (`null` sıklık, `boxed_warning`) için kuralları genişlettim ve testlerle doğruladım."

## Demo
Backend ve Gemini anahtarı hazırken (anahtar yoksa `dictionary` yöntemi devreye girer ve ekranda yazar):
| Yap | Beklenen sonuç |
|---|---|
| Medicines: `omeprazole`, `aspirin` ekle | Eklenir |
| Diary: "Since this morning I feel dizzy and a bit sick, and my head hurts." kaydet | Not listede |
| Report → Live → **Check my latest note** | Dizziness, Nausea, Headache kartları, ilaç ve sıklık satırları |
| Diary: "I can't breathe" kaydet → tekrar kontrol et | Kırmızı "Seek medical help now" |
| Backend'i kapat → kontrol et | "Cannot reach the server. Is the backend running?" |
| Report → **Sample** | 4. haftanın örnek raporu ve senaryoları |

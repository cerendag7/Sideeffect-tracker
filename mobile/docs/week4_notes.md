# Hafta 4 — Örnek yan etki raporu ve uyarı kuralları

## Ne yapıldı
- Side-Effect Report ekranı örnek verilerle: ilaç başına yan etkiler, `Common` / `Rare` rozetleri.
- Ekranın en üstünde "Sample data … not real backend data" kutusu.
- 3 seçilebilir red-flag senaryosu: Chest pain, Difficulty breathing, Severe allergic reaction. Seçince kırmızı uyarı kartı görünür.
- Uyarı kuralları tablosu: `docs/alert_rules.md` + uygulama içinde "Alert rules" bölümü.
- Diary ve Report için kullanılan geçici sayfa (`placeholder_screen.dart`) kaldırıldı.

## Dosyalar ve nedenleri
| Dosya | Neden |
|---|---|
| `lib/models/side_effect.dart` | `Frequency` (Common/Rare), `SideEffect`, `MedicineSideEffects`, `RedFlagScenario`. |
| `lib/data/sample_report_data.dart` | Tüm örnek veri tek dosyada; 5–6. haftada sadece bu kaynak değişecek. |
| `lib/logic/alert_rules.dart` | Uyarı kuralları (`alertFor`) ve tablo verisi; Flutter'dan bağımsız, test edilebilir. |
| `lib/widgets/frequency_badge.dart` | Common = yeşil, Rare = turuncu rozet. |
| `lib/widgets/alert_card.dart` | Uyarıyı düzeye göre renkli kartta gösterir (kırmızı/turuncu/mavi). |
| `lib/screens/side_effect_report_screen.dart` | Banner + senaryo seçici + ilaç kartları + kurallar tablosu. |
| `test/report_test.dart` | Kural testleri + ekranda senaryo seçme testi. |

## Widget seçimleri
- **ChoiceChip + Wrap**: Tek seçimlik, dokunması kolay; 4 seçenek dar ekranda alt satıra kayar.
- **ListView** (tüm sayfa): Rapor uzun; tek kaydırma alanı.
- **Card + ListTile**: İlaç başına grup; yan etki adı, kısa uyarı başlığı ve sağda rozet.
- **ExpansionTile + Table**: Kurallar tablosu varsayılan kapalı, ekranı kalabalıklaştırmaz. `Table` sütun genişliklerini ekrana böler ve metni sarar (DataTable'a göre telefonda daha okunaklı).
- **Küçük private widget'lar** (`_SampleDataBanner`, `_MedicineCard`, `_AlertRulesSection`): `build` metodu kısa kalır, her parça ayrı açıklanabilir.

## Veri nerede tutuluyor?
- Örnek rapor ve senaryolar: `sample_report_data.dart` içinde `const` listeler (derleme anında sabit).
- Seçili senaryo: ekranın state'inde (`_selectedScenario`), sadece bellekte.

## Sunumda anlatılabilecek teknik karar
> "Uyarı kararını ekranda değil, `alertFor()` fonksiyonunda veriyorum. Önce red-flag kontrolü yapılıyor, sonra sıklığa bakılıyor. Dart'ın `switch` ifadesi Common, Rare ve 'listede yok' durumlarının hepsinin ele alındığını derleme sırasında kontrol ediyor. Tabloyu da aynı dosyada tuttum ve testlerle kod ile tablonun uyumunu kontrol ediyorum."

## Demo
```
cd mobile/side_effect_tracker
flutter test
flutter run
```
| Yap | Beklenen sonuç |
|---|---|
| Report sekmesi | En üstte "Sample data: … not real backend data." kutusu. |
| Aşağı kaydır | Aspirin / Ibuprofen / Amoxicillin kartları, yanlarında Common (yeşil) / Rare (turuncu). |
| **Chest pain** çipi | Kırmızı kart: "Seek medical help now", altında "Sample: reported while taking Ibuprofen." |
| **Difficulty breathing**, **Severe allergic reaction** | Aynı kırmızı uyarı, ilgili belirti ve ilaçla. |
| **None** | Uyarı kartı kaybolur. |
| **Alert rules** başlığına dokun | 3 sütunlu tablo açılır: belirti türü, sıklık, uyarının ne zaman gösterileceği. |

## Sonraki haftalar (kapsam dışı)
- Hafta 5: Medicine List → gerçek backend verisi.
- Hafta 6: Günlük notundan belirti çıkarıp otomatik rapor; kurallar gerçek veriye uygulanır.

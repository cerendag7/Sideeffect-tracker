# SideEffect Tracker — Flutter Mobil Uygulaması

İlaç listesi tutan, günlük yan etki notları alan ve örnek verilerle yan etki raporu gösteren Android uygulaması (Student 3 – Mobil).

Uygulama **tek başına** çalışır: backend veya semptom çıkarma modülü gerekmez. İlaçlar ve günlük notları telefonda saklanır, rapor ekranı örnek veri kullanır.

> Eğitim amaçlı prototiptir; tıbbi tavsiye değildir.

## Hızlı başlangıç

Kurulum, APK linki ve ayrıntılı adımlar için bir üst klasördeki [mobile/README.md](../README.md) dosyasına bak. Kısaca:

```
flutter pub get
flutter test
flutter run
```

## Ekranlar

Alt menüde üç sekme vardır (`NavigationBar`). Sekmeler arasında geçince ekranların durumu korunur (`IndexedStack`).

| Ekran | Dosya | Ne yapar |
|---|---|---|
| **Medicines** | `lib/screens/medicine_list_screen.dart` | İlaç ekler ve siler. Boş isim ve büyük/küçük harf farkıyla tekrar (Aspirin / aspirin) reddedilir. Liste cihazda saklanır. |
| **Diary** | `lib/screens/daily_diary_screen.dart` | Not + otomatik tarih/saat kaydeder, yeniden eskiye sıralar, not silinebilir. Notlar uygulama kapanıp açılsa da kalır. |
| **Report** | `lib/screens/side_effect_report_screen.dart` | Örnek ilaçların yan etkilerini **Common / Rare** etiketiyle gösterir. Kırmızı bayrak senaryosu seçilince acil uyarı çıkar. Ekranın üstünde örnek veri kullanıldığını söyleyen not vardır. |

Report ekranında seçilebilen kırmızı bayrak senaryoları: **chest pain**, **difficulty breathing**, **severe allergic reaction**. Alt kısımdaki **Alert rules** tablosu sıklığı ve "uyarı ne zaman gösterilir" bilgisini ayrı sütunlarda açıklar. Kuralların kaynağı: [docs/alert_rules.md](../docs/alert_rules.md).

## Klasör yapısı

```
lib/
├── main.dart                  # runApp
├── app.dart                   # MaterialApp ve tema (teal, Material 3)
├── screens/                   # Sadece arayüz
│   ├── home_shell.dart        # alt menü + ekran geçişi
│   ├── medicine_list_screen.dart
│   ├── daily_diary_screen.dart
│   └── side_effect_report_screen.dart
├── logic/                     # Saf Dart kurallar (arayüzsüz, test edilebilir)
│   ├── medicine_store.dart    # boş/tekrar kontrolü, ekleme-silme
│   └── alert_rules.dart       # hangi durumda hangi uyarı
├── models/                    # Veri modelleri
│   ├── diary_entry.dart       # günlük notu (JSON'a çevrilebilir)
│   └── side_effect.dart       # yan etki, sıklık (Common/Rare), kırmızı bayrak
├── data/                      # Veri katmanı
│   ├── medicine_storage.dart  # ilaçları cihazda saklar
│   ├── diary_storage.dart     # günlük notlarını cihazda saklar
│   └── sample_report_data.dart# rapor için örnek veri
├── widgets/                   # Tekrar kullanılan küçük widget'lar
│   ├── frequency_badge.dart   # Common/Rare etiketi
│   └── alert_card.dart        # uyarı kartı
└── utils/
    └── date_format.dart       # 05.12.2026 17:04 biçimi
test/                          # Birim ve widget testleri
```

Katman mantığı: **ekran** yalnızca çizer ve kullanıcı girdisini alır; **logic** kuralları bilir; **data** saklamayı yapar; **models** veriyi tanımlar. Böylece bir kuralı değiştirmek için ekran kodunu açmak gerekmez.

## Veri nerede tutulur?

| Veri | Anahtar | Yer | Biçim |
|---|---|---|---|
| İlaç listesi | `medicines` | `shared_preferences` (telefondaki uygulama deposu) | Metin listesi |
| Günlük notları | `diary_entries` | `shared_preferences` | Her not JSON metni (tarih ISO 8601) |
| Rapor verisi | — | `lib/data/sample_report_data.dart` içinde sabit | Kodda örnek veri |

**Neden `shared_preferences`?** Veri küçük ve basit (ilaç adları, kısa notlar). Veritabanı kurmak (SQLite) bu boyutta gereksiz karmaşıklık olurdu. Tek bir yerde değiştirilebildiği için ileride backend'e veya veritabanına geçmek kolaydır. Uygulama silinirse veriler de silinir.

## Kullanılan teknolojiler

| Teknoloji | Ne için |
|---|---|
| Flutter / Dart (Material 3) | Arayüz |
| `shared_preferences` | Cihazda saklama |
| `flutter_test` | Birim ve widget testleri |
| `flutter_lints` | Kod kalitesi uyarıları |

Durum yönetimi için ek paket kullanılmaz; ekranlar `StatefulWidget` ile çalışır. (Hafta 1 codelab uygulaması `namer_app` ayrıca `provider` kullanır.)

## Testler

```
flutter test
```

| Test dosyası | Neyi doğrular |
|---|---|
| `medicine_store_test.dart` | Boş isim, tekrar (büyük/küçük harf), silme |
| `medicine_persistence_test.dart` | İlaçlar saklanıp geri yüklenir |
| `diary_test.dart` | Not ekleme, silme, yeniden açınca geri gelme |
| `report_test.dart` | Common/Rare uyarıları, kırmızı bayrak kuralları |
| `widget_test.dart` | Üç sekme açılır, temel akışlar çalışır |

Beklenen sonuç: `All tests passed!`

## Haftalık notlar

Her haftanın dosya listesi, widget seçimleri, kararlar ve demo adımları:
[week1](../docs/week1_notes.md) · [week2](../docs/week2_notes.md) · [week3](../docs/week3_notes.md) · [week4](../docs/week4_notes.md). Ekran taslakları: [screen_sketches.md](../docs/screen_sketches.md).

## Henüz yapılmayanlar

- Backend bağlantısı (Hafta 5): ilaç listesinin backend'e gönderilmesi.
- Not → rapor bağlantısı (Hafta 6): günlük notlarından rapor üretmek.

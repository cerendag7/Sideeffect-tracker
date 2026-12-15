# SideEffect Tracker — Flutter Mobil Uygulaması

İlaç listesi tutan, günlük yan etki notları alan ve notlardaki belirtileri ilaçların bilinen yan etkileriyle karşılaştıran Android uygulaması (Student 3 – Mobil).

İlaçlar ve günlük notları telefonda saklanır. **Backend çalışıyorsa** ilaç adları doğrulanır ve rapor gerçek veriyle (SIDER + OnSIDES + openFDA) gelir. **Backend yoksa** uygulama yine çalışır: ilaç doğrulanmadan eklenir, rapor ekranında örnek veri (Sample) kullanılabilir.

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
| **Medicines** | `lib/screens/medicine_list_screen.dart` | İlaç ekler ve siler. Boş isim ve büyük/küçük harf farkıyla tekrar (Aspirin / aspirin) reddedilir. Ad backend'de doğrulanır: yazım hatası düzelir (`Aspirn` → `aspirin`), bulunamazsa öneriler çıkar, sunucu kapalıysa doğrulamadan eklenir. Liste cihazda saklanır. |
| **Diary** | `lib/screens/daily_diary_screen.dart` | Not + otomatik tarih/saat kaydeder, yeniden eskiye sıralar, not silinebilir. Notlar uygulama kapanıp açılsa da kalır. |
| **Report** | `lib/screens/side_effect_report_screen.dart` | İki görünüm. **Live:** son günlük notu ve ilaçlar backend'e gider, bulunan belirtiler uyarı kartlarıyla (kırmızı/turuncu/mavi), ilaç, sıklık (**Common / Rare / Unknown**), FDA rapor sayısı ve boxed warning ile gösterilir. **Sample:** elle yazılmış örnek veri ve kırmızı bayrak senaryoları (sunucu yokken demo için); ekranda örnek veri olduğu yazar. |

Report ekranında seçilebilen kırmızı bayrak senaryoları: **chest pain**, **difficulty breathing**, **severe allergic reaction**. Alt kısımdaki **Alert rules** tablosu sıklığı ve "uyarı ne zaman gösterilir" bilgisini ayrı sütunlarda açıklar. Kuralların kaynağı: [docs/alert_rules.md](../docs/alert_rules.md).

**Uyarı sırası (6 kural, ilk eşleşen kullanılır):** kırmızı bayrak → boxed warning → Rare → Common → Unknown → listede olmayan belirti.

**Acil durum güvenlik ağı:** Live raporda uygulama, notun metninde `chest pain`, `shortness of breath`, `swollen face` gibi ifadeleri kendisi de arar (`redFlagsInNote`, `lib/logic/alert_rules.dart`). Backend bunları kaçırsa, anahtarsız çalışsa ya da sunucu kapalı olsa bile kırmızı kart gösterilir. Backend aynı acil belirtiyi bulduysa (ör. Dyspnoea) ikinci kart çıkmaz. Sınırlama: düz ifade araması `no chest pain` yazısında da uyarır; güvenli tarafta kalmak için bilerek böyle bırakıldı.

**Belirti bulma yöntemi:** Rapor, belirtilerin **Gemini** ile mi yoksa **basit anahtar kelime eşleştirmesiyle** mi bulunduğunu yazar. Gemini anahtarı backend tarafında ortam değişkeniyle verilir (`GEMINI_API_KEY`); anahtar yoksa uygulama çalışmaya devam eder, yalnızca kelime tablosundaki belirtileri bulur. Anahtar asla dosyaya yazılmaz ve commit'lenmez.

## Backend'e bağlanma

Backend adresi `lib/config/api_config.dart` içinde. Varsayılan `http://10.0.2.2:8000`: Android **emülatörün** bilgisayardaki `localhost`'a açılan adresi.

| Nerede çalışıyor | Komut |
|---|---|
| Emülatör | `flutter run` (varsayılan adres yeterli) |
| Gerçek telefon (aynı Wi-Fi) | `flutter run --dart-define=API_BASE_URL=http://<bilgisayarın IP adresi>:8000` |
| APK | `flutter build apk --dart-define=API_BASE_URL=http://<IP>:8000` |

Backend'i bilgisayarda şöyle başlat (gerçek telefon için `--host 0.0.0.0` şart). Veritabanı kurulumu ve Gemini anahtarı için [mobile/README.md](../README.md) içindeki "Backend ile çalıştırma" bölümüne bak.

```
cd backend
python -m uvicorn app.main:app --host 0.0.0.0
```

Telefondan önce tarayıcıda `http://<IP>:8000/docs` açılıyor mu diye bak; açılıyorsa uygulama da bağlanır. Port 8000 doluysa eski backend hâlâ çalışıyordur (`Get-NetTCPConnection -LocalPort 8000`, sonra `Stop-Process -Id <numara>`).

Android 9+ düz `http` bağlantısını engeller. `android/app/src/main/AndroidManifest.xml` içinde `INTERNET` izni ve `android:usesCleartextTraffic="true"` bulunur (backend şu an `https` değil, yerel ağda çalışıyor).

## Klasör yapısı

```
lib/
├── main.dart                  # runApp
├── app.dart                   # MaterialApp ve tema (teal, Material 3)
├── screens/                   # Sadece arayüz
│   ├── home_shell.dart        # alt menü + ekran geçişi
│   ├── medicine_list_screen.dart
│   ├── daily_diary_screen.dart
│   └── side_effect_report_screen.dart   # Live + Sample görünümü
├── config/
│   └── api_config.dart        # backend adresi
├── logic/                     # Saf Dart kurallar (arayüzsüz, test edilebilir)
│   ├── medicine_store.dart    # boş/tekrar kontrolü, ekleme-silme
│   ├── alert_rules.dart       # hangi durumda hangi uyarı
│   ├── frequency_mapper.dart  # backend sıklığı -> Common/Rare/Unknown
│   └── report_summary.dart    # backend sonucundan uyarı seçer
├── models/                    # Veri modelleri
│   ├── diary_entry.dart       # günlük notu (JSON'a çevrilebilir)
│   ├── side_effect.dart       # yan etki, sıklık (Common/Rare/Unknown), kırmızı bayrak
│   └── api_models.dart        # backend cevabının Dart karşılığı
├── data/                      # Veri katmanı
│   ├── api_client.dart        # backend ile konuşan tek sınıf (HTTP)
│   ├── medicine_storage.dart  # ilaçları cihazda saklar
│   ├── diary_storage.dart     # günlük notlarını cihazda saklar
│   └── sample_report_data.dart# Sample görünümü için örnek veri
├── widgets/                   # Tekrar kullanılan küçük widget'lar
│   ├── frequency_badge.dart   # Common/Rare/Unknown etiketi
│   ├── alert_card.dart        # uyarı kartı
│   └── live_report_view.dart  # canlı rapor (backend cevabı)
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
| Rapor sonucu (Live) | — | Sadece ekranın belleğinde; her basışta backend'den yeniden istenir | Backend cevabı |
| Örnek rapor (Sample) | — | `lib/data/sample_report_data.dart` içinde sabit | Kodda örnek veri |

**Neden `shared_preferences`?** Veri küçük ve basit (ilaç adları, kısa notlar). Veritabanı kurmak (SQLite) bu boyutta gereksiz karmaşıklık olurdu. Tek bir yerde değiştirilebildiği için ileride backend'e veya veritabanına geçmek kolaydır. Uygulama silinirse veriler de silinir.

## Kullanılan teknolojiler

| Teknoloji | Ne için |
|---|---|
| Flutter / Dart (Material 3) | Arayüz |
| `shared_preferences` | Cihazda saklama |
| `http` | Backend istekleri |
| `flutter_test` | Birim ve widget testleri |
| `flutter_lints` | Kod kalitesi uyarıları |

Uygulama sürümü `0.6.0+6` (`pubspec.yaml`). Durum yönetimi için ek paket kullanılmaz; ekranlar `StatefulWidget` ile çalışır. (Hafta 1 codelab uygulaması `namer_app` ayrıca `provider` kullanır.)

## Testler

```
flutter test
```

| Test dosyası | Neyi doğrular |
|---|---|
| `api_client_test.dart` | Backend istekleri ve cevapları (sahte HTTP istemcisiyle) |
| `frequency_test.dart` | Backend sıklığı → Common/Rare/Unknown |
| `live_report_test.dart` | Canlı rapor ekranı ve uyarı seçimi (sahte backend) |
| `medicine_store_test.dart` | Boş isim, tekrar (büyük/küçük harf), silme |
| `medicine_persistence_test.dart` | İlaçlar saklanıp geri yüklenir |
| `diary_test.dart` | Not ekleme, silme, yeniden açınca geri gelme |
| `report_test.dart` | Common/Rare uyarıları, kırmızı bayrak kuralları |
| `live_report_test.dart` (içinde) | Acil ifade taraması (`redFlagsInNote`), tekrar kart olmaması, listede olmayan belirtide tek bilgi kartı |
| `widget_test.dart` | Üç sekme açılır, temel akışlar çalışır |

Beklenen sonuç: `All tests passed!` (şu an 55 test)

## Haftalık notlar

Her haftanın dosya listesi, widget seçimleri, kararlar ve demo adımları:
[week1](../docs/week1_notes.md) · [week2](../docs/week2_notes.md) · [week3](../docs/week3_notes.md) · [week4](../docs/week4_notes.md) · [week5](../docs/week5_notes.md) · [week6](../docs/week6_notes.md). Ekran taslakları: [screen_sketches.md](../docs/screen_sketches.md).

## Sonraki adımlar

- Hafta 7: "educational prototype, not medical advice" uyarı ekranı ve yaklaşık 10 kişilik kullanıcı testi.

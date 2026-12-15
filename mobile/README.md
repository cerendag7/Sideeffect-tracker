# SideEffect Tracker — Mobile (Student 3)

Bu klasör sadece Flutter mobil çalışmasını içerir. Backend dosyalarına dokunulmaz.

```
mobile/
├── namer_app/                 # Hafta 1: Flutter "Your first Flutter app" codelab
├── side_effect_tracker/       # Asıl uygulama (Hafta 2-6)
│   ├── lib/
│   │   ├── main.dart          # runApp
│   │   ├── app.dart           # MaterialApp, tema
│   │   ├── config/
│   │   │   └── api_config.dart              # Hafta 5: backend adresi (--dart-define)
│   │   ├── screens/           # Ekranlar (sadece arayüz)
│   │   │   ├── home_shell.dart              # alt menü + ekran geçişi
│   │   │   ├── medicine_list_screen.dart    # Hafta 2
│   │   │   ├── daily_diary_screen.dart      # Hafta 3
│   │   │   └── side_effect_report_screen.dart # Hafta 4 (+ Hafta 6: Live/Sample)
│   │   ├── logic/             # Kurallar (saf Dart, test edilebilir)
│   │   │   ├── medicine_store.dart          # boş/tekrar kontrolü
│   │   │   ├── alert_rules.dart             # uyarı kuralları + acil ifade taraması
│   │   │   ├── frequency_mapper.dart        # Hafta 5: backend frekansı -> Common/Rare/Unknown
│   │   │   └── report_summary.dart          # Hafta 6: birden çok ilaç -> tek uyarı
│   │   ├── models/            # Veri modelleri
│   │   ├── data/              # Cihazda saklama + örnek veri
│   │   │   └── api_client.dart              # Hafta 5-6: backend istekleri (http)
│   │   ├── widgets/           # Tekrar kullanılan küçük widget'lar
│   │   │   └── live_report_view.dart        # Hafta 6: gerçek rapor (POST /report)
│   │   └── utils/             # Tarih biçimi
│   └── test/                  # Birim ve widget testleri
└── docs/
    ├── screen_sketches.md     # 3 ekran taslağı + geçişler
    ├── alert_rules.md         # Uyarı kuralları tablosu
    └── week1..6_notes.md      # Haftalık kararlar ve demo adımları
```

## Çalıştırma
Uygulama **backend olmadan da açılır** (Medicines ve Diary çevrimdışı çalışır, ilaç yazımı denetlenmeden eklenir).
**Gerçek yan etki raporu için backend gerekir** (Hafta 5-6): ilaç adı denetimi ve Report > Live.
- İlaç listesi ve günlük notları telefonda saklanır (uygulama kapanıp açılsa da kalır).
- **Report > Sample** hâlâ örnek veriyle çalışır (backend istemez). **Report > Live** günlüğün son notunu backend'e gönderir.

İki yoldan biri seçilir. A yolu en hızlısıdır ve kurulum gerektirmez.

### A) APK ile kurulum (Flutter gerekmez)
1. APK'yı indir: [SideEffectTracker.apk](https://drive.google.com/file/d/1p-UY7FeBCLvHk0C93R588ycdquqUW1g8/view?usp=sharing) (yaklaşık 49 MB, Android).
2. Drive "virüs taraması yapılamıyor" derse **Yine de indir**'e bas (APK dosyalarında normaldir).
3. Dosyaya dokun. İstenirse "bilinmeyen kaynaktan yükleme" iznini ver.
4. Play Protect uyarırsa **Yine de yükle**'yi seç. Uygulama Play Store'da olmadığı için uyarı normaldir.
5. Uygulama listesinden **SideEffect Tracker**'ı aç.

> **Not:** APK telefona kurulur ama **canlı rapor için backend'e ulaşmalıdır** (PC IP'siyle derlenmiş APK ve aynı Wi-Fi). Backend yoksa Medicines ve Diary çalışır, ilaç denetimi ve Report > Live çalışmaz.

> APK repoda tutulmaz (`build/` klasörü `.gitignore`'dadır); sadece yukarıdaki link üzerinden dağıtılır.

### B) Kaynak koddan çalıştırma

**1. Gerekenler**

| Araç | Ne için | Kontrol |
|---|---|---|
| Git | Kodu indirmek | `git --version` |
| Flutter SDK (stable) | Uygulamayı derleyip çalıştırmak | `flutter --version` |
| Android Studio + Android SDK | Android araçları ve emülatör | `flutter doctor` |
| Emülatör **veya** Android telefon | Uygulamanın çalışacağı yer | `flutter devices` |

Kurulum: Flutter için https://docs.flutter.dev/install, Android Studio için https://developer.android.com/studio

Windows ipuçları:
- Android SDK'yı **boşluksuz** bir klasöre kur (örn. `C:\Android\Sdk`). Kullanıcı adındaki boşluk (`C:\Users\Ad Soyad\...`) derlemeyi bozabilir.
- Android Studio → **SDK Manager → SDK Tools** içinde şunlar kurulu olsun: Command-line Tools, Platform-Tools, Emulator, **NDK (Side by side)**.
- Emülatör sanallaştırma ister. Açılmazsa Windows özelliklerinde **Windows Hypervisor Platform** ve **Virtual Machine Platform**'u aç, BIOS'ta sanallaştırmayı etkinleştir, bilgisayarı yeniden başlat.

Her şeyi şununla kontrol et:
```
flutter doctor
```
**Flutter** ve **Android toolchain** yeşil tik almalı. *Visual Studio* için kırmızı işaret önemsizdir (sadece Windows masaüstü uygulaması içindir).

**2. Kodu indir** (repo private; GitHub hesabının erişimi olmalı)
```
git clone https://github.com/cerendag7/Sideeffect-tracker.git
cd Sideeffect-tracker
git checkout mobile/student3
```
`git checkout` satırı sadece PR `main`'e birleşene kadar gerekir.

**3. Paketleri yükle**
```
cd mobile/side_effect_tracker
flutter pub get
```
Beklenen: son satır `Got dependencies!`

**4. (İsteğe bağlı) Testleri çalıştır**
```
flutter test
```
Beklenen: `All tests passed!`

**5. Emülatör başlat veya telefon bağla**
```
flutter emulators
flutter emulators --launch <emülatör id>
```
Android ana ekranı gelene kadar bekle (1-3 dk). Telefon için: **Geliştirici seçenekleri → USB hata ayıklama**'yı aç, kabloyu tak, telefondaki izni onayla. Flutter cihazı görüyor mu kontrol et:
```
flutter devices
```
`emulator-5554` gibi bir satır (veya telefonun adı) görmelisin.

**6. Uygulamayı çalıştır**
```
flutter run -d emulator-5554
```
Cihaz adı olarak bir önceki adımda gördüğünü yaz. **İlk derleme 5-15 dakika sürer** (Gradle dosyaları indirir), sonrakiler birkaç saniyedir. Çalışırken terminalde: `r` = hot reload, `R` = hot restart, `q` = çıkış.

**Alternatif: Chrome'da çalıştırma** (Android gerekmez). `web/` klasörü repoda yoktur, bir kez oluştur:
```
flutter create --platforms=web .
flutter run -d chrome --web-port=5000
```
`--web-port=5000` sabit kalmalı: tarayıcı notları adrese göre saklar, port değişirse veriler kaybolmuş gibi görünür.

### Backend ile çalıştırma (Hafta 5-6)

Backend ayrı bir PowerShell penceresinde çalışır ve uygulama test edilirken **açık kalmalıdır**. İlk kurulum (bir kez):
```
pip install -r backend/requirements.txt
python backend/scripts/download_sider.py
python backend/scripts/download_onsides.py
python backend/scripts/build_db.py
```
(komutlar repo kök klasöründen çalıştırılır)
Başlatma (her seferinde):
```
cd backend
python -m uvicorn app.main:app --host 0.0.0.0
```
- **Gemini (isteğe bağlı):** notlar Gemini ile işlenir. Anahtarı **sadece o terminalde** tanımla, hiçbir dosyaya ve commit'e koyma: `$env:GEMINI_API_KEY="..."` (sunucuyu başlatmadan önce). Anahtar yoksa backend basit kelime eşlemesine düşer; uygulama hangisinin kullanıldığını ekranda yazar.
- **Backend adresi** (`--dart-define=API_BASE_URL=...`):

| Nerede çalışıyor | Komut |
|---|---|
| Android emülatörü (varsayılan) | `flutter run -d emulator-5554` (adres `http://10.0.2.2:8000`) |
| Gerçek telefon (aynı Wi-Fi) | `flutter run --dart-define=API_BASE_URL=http://<PC_IP>:8000` (PC IP: `ipconfig`) |
| APK derleme (gerçek telefon için) | `flutter build apk --dart-define=API_BASE_URL=http://<PC_IP>:8000` |

- Telefon ve PC aynı ağda olmalı; Windows güvenlik duvarı sorarsa erişime izin ver.
- Chrome (web) için `10.0.2.2` çalışmaz; backend denemeleri Android emülatöründe yapılır.
- Android'de `INTERNET` izni ve `usesCleartextTraffic` (http için) `AndroidManifest.xml` içinde açıktır.

### Uygulamada ne denenir?

| Ekran | Yapılacak | Beklenen sonuç |
|---|---|---|
| Medicines | Boş alanla **Add**'e bas | "Please enter a medicine name." |
| Medicines | `Aspirin` ekle, sonra `aspirin` ekle | İkincisi reddedilir: "This medicine is already in the list." |
| Medicines | Çöp kutusu simgesine bas | İlaç silinir |
| Medicines | Uygulamayı tamamen kapatıp aç | İlaçlar yerinde durur |
| Diary | Not yaz, **Save note**'a bas | Not tarih ve saatle en üste eklenir |
| Diary | Uygulamayı kapatıp aç | Notlar tarihleriyle geri gelir |
| Diary | Notun çöp kutusuna bas | Not silinir, yeniden açınca da silik kalır |
| Medicines (backend açık) | `Aspirn` ekle | `aspirin` olarak düzelir; "aspirin: N known side effects." |
| Medicines (backend açık) | `xyzabc` ekle | "Not found in the drug database." ve "Did you mean:" önerileri |
| Medicines (backend kapalı) | Bir ilaç ekle | "Server not reachable: added without checking." |
| Report > Live | Diary'ye `I have chest pain and difficulty breathing` yaz, **Check my latest note** | Kırmızı "Seek medical help now" kartları (Chest pain, Dyspnoea) |
| Report > Live (Gemini açık) | `I felt really lightheaded, my ears were buzzing and I could not sleep` | "Symptoms found with Gemini." ve Dizziness, Tinnitus, Insomnia kartları |
| Report > Sample | Ekranın üstüne bak | Örnek veri kullanıldığını söyleyen kutu vardır |
| Report > Sample | **Chest pain**, **Difficulty breathing** veya **Severe allergic reaction** seç | Kırmızı "Seek medical help now" uyarısı çıkar; **None** gizler |
| Report | **Alert rules**'u aç | Sıklık ve "uyarı ne zaman gösterilir" ayrı sütunlarda tablo olarak görünür |

### Sık sorunlar

| Sorun | Çözüm |
|---|---|
| `flutter` tanınmıyor | Flutter `bin` klasörünü PATH'e ekle, **yeni** terminal aç |
| `flutter doctor`: Android SDK bulunamadı | `flutter config --android-sdk <SDK yolu>` |
| `flutter doctor`: SDK yolunda boşluk var | SDK'yı boşluksuz klasöre taşı, yukarıdaki `flutter config` komutunu çalıştır |
| `flutter devices` emülatörü göstermiyor | Emülatör açıldıktan 1-2 dk sonra tekrar dene |
| Emülatör "hardware acceleration" hatası veriyor | Windows Hypervisor Platform ve Virtual Machine Platform'u aç, yeniden başlat |
| Derleme "NDK ... not installed" ile düşüyor | Android Studio → SDK Manager → SDK Tools → **NDK (Side by side)** kur |
| Derleme indirme sırasında duruyor | Aynı komutu tekrar çalıştır; indirilenler korunur |
| "Server not reachable" | Backend penceresi açık mı? Emülatörde `http://127.0.0.1:8000/drugs?search=asp` PC'de açılıyor mu? Gerçek telefonda `--dart-define` ile PC IP'si verildi mi? |
| Backend başlarken "port 8000 already in use" | Eski sunucu hâlâ çalışıyor: `Get-NetTCPConnection -LocalPort 8000 -State Listen` ile süreç numarasını bul, `Stop-Process -Id <numara>` |
| "Gemini could not be used (GEMINI_API_KEY is not set)" | Beklenen: anahtar yoksa kelime eşlemesi kullanılır. Gemini için sunucuyu `$env:GEMINI_API_KEY="..."` tanımladıktan sonra başlat |

> Eğitim amaçlı prototiptir; tıbbi tavsiye değildir.

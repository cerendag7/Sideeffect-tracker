# SideEffect Tracker — Mobile (Student 3)

Bu klasör sadece Flutter mobil çalışmasını içerir. Backend dosyalarına dokunulmaz.

```
mobile/
├── namer_app/                 # Hafta 1: Flutter "Your first Flutter app" codelab
├── side_effect_tracker/       # Asıl uygulama (Hafta 2-4)
│   ├── lib/
│   │   ├── main.dart          # runApp
│   │   ├── app.dart           # MaterialApp, tema
│   │   ├── screens/           # Ekranlar (sadece arayüz)
│   │   │   ├── home_shell.dart              # alt menü + ekran geçişi
│   │   │   ├── medicine_list_screen.dart    # Hafta 2
│   │   │   ├── daily_diary_screen.dart      # Hafta 3
│   │   │   └── side_effect_report_screen.dart # Hafta 4
│   │   ├── logic/             # Kurallar (saf Dart, test edilebilir)
│   │   │   ├── medicine_store.dart          # boş/tekrar kontrolü
│   │   │   └── alert_rules.dart             # uyarı kuralları
│   │   ├── models/            # Veri modelleri
│   │   ├── data/              # Cihazda saklama + örnek veri
│   │   ├── widgets/           # Tekrar kullanılan küçük widget'lar
│   │   └── utils/             # Tarih biçimi
│   └── test/                  # Birim ve widget testleri
└── docs/
    ├── screen_sketches.md     # 3 ekran taslağı + geçişler
    ├── alert_rules.md         # Uyarı kuralları tablosu
    └── week1..4_notes.md      # Haftalık kararlar ve demo adımları
```

## Çalıştırma
Ayrıntılı, adım adım rehber (APK ile kurulum, kaynak koddan çalıştırma, Chrome, sık sorunlar): [docs/how_to_run.md](docs/how_to_run.md)

Kısa özet:
```
cd mobile/side_effect_tracker
flutter pub get
flutter test
flutter run
```
Backend veya semptom çıkarma modülü gerekmez: ilaç listesi ve günlük cihazda saklanır, rapor örnek veriyle çalışır.

> Eğitim amaçlı prototiptir; tıbbi tavsiye değildir.

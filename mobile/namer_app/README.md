# namer_app — Flutter ilk uygulama (Hafta 1)

Resmî Flutter "Your first Flutter app" codelab'inin uygulaması (Student 3 – Mobil). Amaç: Flutter ve Android emülatör kurulumunun çalıştığını göstermek ve Flutter'ın temel kavramlarını (widget, durum, sayfa geçişi) öğrenmek.

Bu uygulama **SideEffect Tracker'ın kendisi değildir**. Asıl uygulama [`../side_effect_tracker`](../side_effect_tracker/README.md) klasöründedir. Burası bağımsız bir alıştırmadır, backend gerekmez.

## Uygulama ne yapar?

Rastgele iki kelimeyi birleştirerek bir isim önerir (örn. `quietFox`).

| Eylem | Sonuç |
|---|---|
| **Next** | Yeni rastgele kelime çifti gelir |
| **Like** | Kalp ikonu dolar, çift favorilere eklenir (tekrar basınca çıkar) |
| Soldaki menüden **Favorites** | Beğenilen çiftler liste halinde görünür |

Menü geniş ekranda etiketlerle açılır, dar ekranda sadece ikon kalır.

## Çalıştırma

```
cd mobile/namer_app
flutter pub get
flutter test
flutter run
```

Emülatör veya telefon bağlı olmalıdır (`flutter devices` ile kontrol et). Kurulum adımları için [mobile/README.md](../README.md) dosyasına bak. Chrome'da denemek istersen bir kez `flutter create --platforms=web .` çalıştırıp `flutter run -d chrome` kullanabilirsin.

## Dosyalar

```
namer_app/
├── lib/main.dart              # Tüm uygulama (codelab tek dosyalık yapıyı kullanır)
├── test/widget_test.dart      # Like → Favorites akışının testi
├── pubspec.yaml               # Paketler: english_words, provider
└── analysis_options.yaml      # Lint kuralları
```

`lib/main.dart` içindeki sınıflar:

| Sınıf | Görevi |
|---|---|
| `MyApp` | `MaterialApp` ve temayı kurar, durumu `ChangeNotifierProvider` ile sağlar |
| `MyAppState` | **Durum burada tutulur:** o anki kelime çifti ve favoriler. `getNext()` ve `toggleFavorite()` metotları vardır |
| `MyHomePage` | Menü (`NavigationRail`) ve seçili sayfa |
| `GeneratorPage` | Kelime çifti + Like ve Next düğmeleri |
| `BigCard` | Kelime çiftini büyük kart olarak gösterir |
| `FavoritesPage` | Beğenilen çiftlerin listesi |

## Kullanılan kavramlar

- **`ChangeNotifier` + `Provider`:** Durum tek bir sınıfta durur. `notifyListeners()` çağrılınca bu durumu izleyen widget'lar yeniden çizilir. Böylece iki sayfa aynı favori listesini paylaşır.
- **`NavigationRail` + `LayoutBuilder`:** Ekran genişliğine göre menü etiketleri açılır veya kapanır.
- **`StatefulWidget` (`MyHomePage`):** Sadece "hangi sayfa seçili" bilgisini tutar. Başka yerde gerekmediği için Provider'a konmamıştır.

## Veri nerede tutulur?

Bellekte (`MyAppState.favorites`). Uygulama kapanınca favoriler silinir. Codelab için yeterlidir. Kalıcı saklama asıl uygulamada (`side_effect_tracker`) `shared_preferences` ile yapılır.

## Test

```
flutter test
```

`test/widget_test.dart`: Like'a basınca çiftin Favorites sayfasında görünmesini otomatik doğrular. Beklenen sonuç: `All tests passed!`

## İlgili notlar

Haftalık not (kurulum kontrolü, kararlar, demo adımları): [docs/week1_notes.md](../docs/week1_notes.md)

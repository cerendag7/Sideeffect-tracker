# Hafta 1 — Flutter kurulumu ve ilk uygulama

## Ne yapıldı
- Flutter SDK + Android Studio + Android emülatör kuruldu.
- Resmî "Your first Flutter app" codelab'i `mobile/namer_app/` altında tamamlandı.

## Kurulum kontrolü
```
flutter --version
flutter doctor          # Flutter ve Android toolchain satırları ✓ olmalı
flutter devices         # emülatör açıkken "emulator-5554" benzeri bir cihaz görünmeli
```

## Dosyalar ve nedenleri
| Dosya | Neden |
|---|---|
| `namer_app/lib/main.dart` | Codelab tek dosyalık bir uygulama; resmî yapıyı korudum. |
| `namer_app/pubspec.yaml` | `english_words` (rastgele kelime çifti) ve `provider` (durum yönetimi) paketleri. |
| `namer_app/test/widget_test.dart` | Like → favorilere ekleme akışını otomatik test eder. |

## Widget seçimleri
- **ChangeNotifierProvider + `context.watch`**: Durum (o anki çift, favoriler) tek bir `MyAppState` sınıfında; hem üretici hem favoriler sayfası aynı veriyi görür.
- **NavigationRail + LayoutBuilder**: Ekran genişse menü etiketleri açılır, darsa sadece ikon kalır.
- **StatefulWidget (`MyHomePage`)**: Sadece "hangi sayfa seçili" bilgisini tutar; bu bilgi başka yerde gerekmediği için Provider'a koymadım.

## Veri nerede tutuluyor?
Bellekte (`MyAppState.favorites`). Uygulama kapanınca silinir — codelab için yeterli.

## Sunumda anlatılabilecek teknik karar
> "Durumu widget'ların içinde değil, `ChangeNotifier` sınıfında tuttum. `notifyListeners()` çağrılınca sadece bu durumu izleyen widget'lar yeniden çiziliyor; böylece iki sayfa aynı favori listesini paylaşabiliyor."

## Demo
```
cd mobile/namer_app
flutter pub get
flutter run            # emülatör açık olmalı
```
1. **Next** → yeni kelime çifti gelir.
2. **Like** → kalp ikonu dolar.
3. Soldaki menüden **Favorites** → beğenilen çift listede görünür.

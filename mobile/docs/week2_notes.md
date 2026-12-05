# Hafta 2 — Ekran taslakları ve ilaç listesi

## Ne yapıldı
- 3 ekranın taslağı ve geçiş şeması: `docs/screen_sketches.md`.
- Asıl uygulama `mobile/side_effect_tracker/` olarak başlatıldı.
- Alt menülü iskelet; Diary ve Report şimdilik geçici sayfa.
- Medicine List: ekle, sil, boş adı engelle, `Aspirin`/`aspirin` tekrarını engelle. Backend gerekmez.

## Dosyalar ve nedenleri
| Dosya | Neden |
|---|---|
| `lib/main.dart` | Sadece `runApp`; başka iş yok, kolay okunur. |
| `lib/app.dart` | Tema ve başlık tek yerde. |
| `lib/screens/home_shell.dart` | Alt menü ve ekranlar arası geçiş. |
| `lib/screens/medicine_list_screen.dart` | Sadece arayüz: TextField, buton, liste. |
| `lib/logic/medicine_store.dart` | Kurallar (boş ad, tekrar kontrolü) arayüzden ayrı, saf Dart. |
| `lib/data/medicine_storage.dart` | İlaç listesini cihazda saklar (`shared_preferences`); uygulama kapanıp açılınca ilaçlar geri gelir. |
| `lib/screens/placeholder_screen.dart` | Henüz yazılmamış ekranlar için geçici sayfa. |
| `test/medicine_store_test.dart` | Kuralların birim testleri. |
| `test/widget_test.dart` | Ekranda ekle → tekrar engelle → sil akışı. |
| `test/medicine_persistence_test.dart` | İlaçların cihazda saklandığını ve açılışta geri geldiğini test eder. |

## Widget seçimleri
- **NavigationBar + IndexedStack**: 3 sabit ekran için en sade geçiş. IndexedStack ekranları bellekte tuttuğu için sekme değişince liste kaybolmaz.
- **TextField + `errorText`**: Hata mesajı alanın hemen altında görünür; ayrı bir dialog gerekmez.
- **ListView.builder + ListTile**: Liste uzasa bile sadece ekranda görünen satırlar çizilir. ListTile, ikon + başlık + sil butonu için hazır düzen sunar.
- **StatefulWidget**: Liste sadece bu ekranda kullanıldığı için Provider gibi ek bir paket gerekmedi.

## Veri nerede tutuluyor?
Çalışırken `MedicineStore` içindeki bir `List<String>` (bellek). Her ekleme ve silmeden sonra liste `MedicineStorage` ile cihaza yazılır (`shared_preferences`, `medicines` anahtarı). Uygulama açılırken `initState()` içinde okunur ve `MedicineStore.add()` ile listeye konur, böylece boş ad ve tekrar kuralları yüklerken de geçerli olur. Backend gerekmez; 5. haftada gerçek ilaç verisi backend'den gelecek.

## Tekrar kontrolü nasıl çalışıyor?
`MedicineStore.normalize()` adı `trim()` → `toLowerCase()` → çoklu boşluğu teke indirme işlemlerinden geçirir. Yeni ad ile listedeki her ad bu anahtarla karşılaştırılır. Listede ise kullanıcının yazdığı ilk biçim (`Aspirin`) saklanır.

## Sunumda anlatılabilecek teknik karar
> "Ekleme kurallarını ekran dosyasına değil, Flutter'dan bağımsız `MedicineStore` sınıfına koydum. Böylece kuralları emülatör açmadan birim testlerle doğrulayabiliyorum. 5. haftada backend'e geçerken ekran kodu değişmeden sadece bu sınıfı güncelleyeceğim."

## Demo
```
cd mobile/side_effect_tracker
flutter pub get
flutter test           # tüm testler geçmeli
flutter run
```
| Yap | Beklenen sonuç |
|---|---|
| Boş alanla **Add** | "Please enter a medicine name." |
| `Aspirin` yaz → **Add** | Listede "Aspirin" görünür, alan temizlenir. |
| `aspirin` yaz → **Add** | "This medicine is already in the list." — liste değişmez. |
| Çöp kutusu ikonu | Aspirin listeden silinir. |
| Alt menüde Diary / Report, sonra Medicines | Liste yerinde. |
| Uygulamayı tamamen kapat ve tekrar aç | İlaçlar yerinde. |

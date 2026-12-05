# Hafta 3 — Günlük ekranı ve yerel kayıt

## Ne yapıldı
- Daily Diary: kısa not yaz → tarih ve saatle kaydet → geçmiş notlar (en yeni üstte).
- Notlar cihazda saklanır; uygulama kapatılıp açılınca tarihleriyle geri gelir.
- Her notun yanındaki çöp kutusu ikonuyla not silinebilir; cihazdaki kayıt da güncellenir.

## Dosyalar ve nedenleri
| Dosya | Neden |
|---|---|
| `lib/models/diary_entry.dart` | Basit kayıt modeli: `text` + `createdAt`. JSON'a çevirme/okuma burada. |
| `lib/data/diary_storage.dart` | Cihazda okuma/yazma tek yerde. Ekran saklama yönteminin ayrıntısını bilmez. |
| `lib/utils/date_format.dart` | `05.12.2026 17:04` biçimi; tek biçim için `intl` paketi eklemedim. |
| `lib/screens/daily_diary_screen.dart` | Sadece arayüz: not alanı, kaydet butonu, not listesi. |
| `test/diary_test.dart` | Model, tarih biçimi, depolama ve "yeniden açınca notlar geri gelir" testi. |
| `pubspec.yaml` | `shared_preferences` paketi eklendi. |

## Neden `shared_preferences`?
- Veri küçük ve basit: birkaç kısa not. Tablo/sorgu gerekmiyor → SQLite (`sqflite`) bu aşama için fazla.
- Resmî Flutter ekibinin paketi; Android'de arka planda platformun kendi anahtar–değer deposunu kullanır.
- Her not JSON metnine çevrilip `diary_entries` anahtarı altında `List<String>` olarak tutulur.
- 6. haftada notlar backend'e de gidecek; saklama `DiaryStorage` içinde olduğu için ekran kodu değişmeden yöntem değiştirilebilir.

## Uygulama açılışında kayıtlar nasıl okunuyor?
1. `HomeShell` açılır, `DailyDiaryScreen` oluşturulur.
2. `initState()` → `_loadEntries()` çağrılır.
3. `DiaryStorage.loadEntries()` → `SharedPreferences.getInstance()` → `getStringList('diary_entries')`.
4. Her metin `jsonDecode` → `DiaryEntry.fromJson` ile nesneye çevrilir, tarihe göre sıralanır.
5. `setState` ile liste ekrana basılır; okuma sürerken dönen bir yükleniyor göstergesi görünür.

## Widget seçimleri
- **TextField (`maxLength: 300`, 2–4 satır)**: Kısa not için yeterli; sayaç kullanıcıya sınırı gösterir.
- **Tek ListView**: Not alanı + buton + geçmiş notlar tek kaydırılabilir alanda; klavye açılınca taşma olmaz.
- **Card + ListTile**: Not metni başlık, tarih alt başlık — okunaklı ve hazır düzen.
- **SnackBar**: Boş not uyarısı ekranı bloklamadan altta kısa süre görünür.

## Sunumda anlatılabilecek teknik karar
> "Tarihi `DateTime.toIso8601String()` ile metin olarak saklıyorum. Böylece JSON'a sorunsuz yazılıyor ve `DateTime.parse` ile aynen geri okunuyor. Saklama kodu `DiaryStorage` sınıfında; ekran sadece `loadEntries` ve `saveEntries` çağırıyor."

## Demo
```
cd mobile/side_effect_tracker
flutter pub get
flutter test
flutter run
```
| Yap | Beklenen sonuç |
|---|---|
| Diary sekmesi → boş alanla **Save note** | "Please write a note first." uyarısı. |
| "Headache after lunch" yaz → **Save note** | Not listede en üstte, altında tarih ve saat. |
| 2. bir not ekle | Yeni not en üstte. |
| Bir notun yanındaki çöp kutusu ikonu | Not listeden silinir. Uygulamayı kapatıp açınca da geri gelmez. |
| Uygulamayı tamamen kapat (son uygulamalar ekranından kaydırarak) → tekrar aç → Diary | Notlar aynı tarih/saatlerle yerinde. |

Not: Terminaldeki `flutter run` oturumunu `q` ile kapatıp yeniden `flutter run` demek de aynı testi yapar. Uygulamayı **silip yeniden yüklemek** ise veriyi siler — bu beklenen davranıştır.

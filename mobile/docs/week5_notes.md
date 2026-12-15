# Hafta 5 — İlaç listesi backend'e bağlandı

## Ne yapıldı
- İlaç eklerken ad backend'e sorulur (`GET /drugs/{name}/side-effects`). İlaç veritabanında (SIDER + OnSIDES) varsa eklenir.
- **Yazım hatası düzelir:** `Aspirn` yazılırsa listeye backend'in adı olan `aspirin` eklenir. Doğru yazılan ad kullanıcının yazdığı biçimde kalır (`Aspirin`).
- **Bulunamazsa** eklenmez; "Not found in the drug database." yazar ve backend'in önerileri (ör. `insulin aspart`) dokunulabilir çip olarak çıkar.
- **Sunucu kapalıysa** uygulama çalışmaya devam eder: ilaç doğrulanmadan eklenir ve "Server not reachable" notu çıkar.
- Boş ad ve büyük/küçük harf farkıyla tekrar kontrolü eskisi gibi **anında** (internetsiz) çalışır.
- Eklenen ilaç yine cihazda saklanır (`shared_preferences`).

## Dosyalar ve nedenleri
| Dosya | Neden |
|---|---|
| `lib/config/api_config.dart` | Backend adresi tek yerde. Varsayılan emülatör adresi `http://10.0.2.2:8000`; gerçek telefon için `--dart-define=API_BASE_URL=...` |
| `lib/data/api_client.dart` | Backend ile konuşan tek sınıf; ağ hatalarını `ApiException`, "bulunamadı"yı `DrugNotFoundException` yapar |
| `lib/models/api_models.dart` | Backend cevabının Dart karşılığı (`DrugLookup`, `ReportResponse`, ...) |
| `lib/logic/medicine_store.dart` | `contains()` eklendi: tekrar kontrolü API çağrısından önce, anında |
| `lib/screens/medicine_list_screen.dart` | Doğrulama akışı, öneri çipleri, bekleme göstergesi |
| `test/api_client_test.dart`, `test/support/fake_api.dart` | Backend'siz test: sahte HTTP istemcisi ve sahte `ApiClient` |

## Neden böyle?
- **Önce yerel kurallar, sonra backend.** Boş ad ve tekrar internet gerektirmez; kullanıcı beklemeden hata görür. Backend yalnızca "bu ilaç gerçek mi?" sorusu için çağrılır.
- **Çevrimdışı çalışma.** Sunucu kapalıysa uygulama kullanılamaz hale gelmesin diye ilaç doğrulanmadan eklenir. Sunumda backend çökse bile demo devam eder.
- **Tek istemci sınıfı.** Ekranlar HTTP bilmez; testte `ApiClient` yerine sahtesi verilir.

## Veri nerede tutuluyor?
İlaç adları yine telefonda (`shared_preferences`, `medicines`). Backend'den yalnızca doğrulama cevabı gelir (kanonik ad, yan etki sayısı); kaydedilmez.

## Sunumda anlatılabilecek teknik karar
> "İlaç adını önce yerel kurallarla (boş, tekrar), sonra backend'le kontrol ediyorum. Sunucuya ulaşılamazsa ilacı doğrulamadan ekliyorum, böylece uygulama internetsiz de çalışıyor. Ağ koduna sadece `ApiClient` dokunuyor; testlerde sahte bir `ApiClient` veriyorum."

## Demo
Backend çalışırken (`cd backend` → `uvicorn app.main:app --host 0.0.0.0`):
| Yap | Beklenen sonuç |
|---|---|
| `Aspirn` ekle | Listeye `aspirin` eklenir, "aspirin: N known side effects." |
| `insulin` ekle | Eklenmez, "Did you mean: insulin aspart..." çipleri çıkar |
| `xyzabc` ekle | "Not found in the drug database." |
| Backend'i kapat, `Aspirin` ekle | Eklenir, "Server not reachable: added without checking." |

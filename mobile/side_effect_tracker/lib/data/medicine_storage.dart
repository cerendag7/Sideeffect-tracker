import 'package:shared_preferences/shared_preferences.dart';

/// İlaç listesini cihazda saklar (shared_preferences).
/// Günlük kaydıyla aynı yöntem: basit, ek kurulum gerektirmez.
/// 5. haftada gerçek ilaç verisi backend'den gelecek; değişecek yer burasıdır.
class MedicineStorage {
  static const String storageKey = 'medicines';

  /// Uygulama açılışında kayıtlı ilaç adlarını okur.
  Future<List<String>> loadMedicines() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(storageKey) ?? <String>[];
  }

  /// Tüm listeyi yeniden yazar (liste kısa olduğu için yeterince hızlı).
  Future<void> saveMedicines(List<String> medicines) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(storageKey, medicines);
  }
}

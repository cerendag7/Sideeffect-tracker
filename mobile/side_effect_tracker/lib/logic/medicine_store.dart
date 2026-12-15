/// İlaç ekleme denemesinin sonucu. Ekran bu sonuca göre mesaj gösterir.
enum AddMedicineResult { added, empty, duplicate }

/// İlaç listesini tutan saf Dart sınıfı (Flutter'a bağımlı değil).
/// Ekrandan ayrı olduğu için kolayca test edilir; 5. haftada
/// backend verisine geçerken sadece bu sınıfın değişmesi yeterli olur.
class MedicineStore {
  final List<String> _medicines = [];

  /// Dışarıya salt okunur kopya veriyoruz; liste sadece add/remove ile değişir.
  List<String> get medicines => List.unmodifiable(_medicines);

  AddMedicineResult add(String rawName) {
    final name = rawName.trim();
    if (name.isEmpty) {
      return AddMedicineResult.empty;
    }

    // "Aspirin", "aspirin" ve " ASPIRIN " aynı ilaç sayılır.
    final key = normalize(name);
    final alreadyExists = _medicines.any((m) => normalize(m) == key);
    if (alreadyExists) {
      return AddMedicineResult.duplicate;
    }

    _medicines.add(name);
    return AddMedicineResult.added;
  }

  /// Bu ilaç zaten listede mi? (büyük/küçük harf ve fazla boşluk önemsiz)
  bool contains(String rawName) {
    final key = normalize(rawName);
    return _medicines.any((m) => normalize(m) == key);
  }

  void remove(String name) {
    _medicines.remove(name);
  }

  /// Karşılaştırma anahtarı: baş/son boşluk silinir, küçük harfe çevrilir,
  /// aradaki çoklu boşluklar teke indirilir.
  static String normalize(String name) {
    return name.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
  }
}

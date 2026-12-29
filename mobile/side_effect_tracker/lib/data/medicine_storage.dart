import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:side_effect_tracker/logic/medicine_store.dart';
import 'package:side_effect_tracker/models/medicine.dart';

/// Keeps the medicine list on the phone (shared_preferences).
///
/// Two keys: [storageKey] is the list of names (as it always was: Safety, Stock,
/// the PDF and "Download my data" read it), [detailsKey] holds how each medicine
/// is taken (type and dates). A name without details counts as a regular medicine,
/// so lists saved by an older version of the app keep working.
class MedicineStorage {
  static const String storageKey = 'medicines';
  static const String detailsKey = 'medicine_details';

  /// The saved medicine names.
  Future<List<String>> loadMedicines() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(storageKey) ?? <String>[];
  }

  /// The saved medicines with type and dates.
  Future<List<Medicine>> loadAll() async {
    final prefs = await SharedPreferences.getInstance();
    final details = _readDetails(prefs);
    return [
      for (final name in prefs.getStringList(storageKey) ?? const <String>[])
        _withName(details[MedicineStore.normalize(name)], name),
    ];
  }

  /// Saves names only (used where the type is not asked, for example "Add to my list").
  /// A medicine that is already saved keeps its type and dates.
  Future<void> saveMedicines(List<String> names) async {
    final prefs = await SharedPreferences.getInstance();
    final details = _readDetails(prefs);
    await _write(prefs, [
      for (final name in names)
        // The given spelling wins; only the type and dates are kept.
        _withName(details[MedicineStore.normalize(name)], name),
    ]);
  }

  Medicine _withName(Medicine? saved, String name) => saved == null
      ? Medicine(name: name)
      : Medicine(
          name: name,
          type: saved.type,
          startDate: saved.startDate,
          endDate: saved.endDate,
        );

  /// Saves the whole list with type and dates.
  Future<void> saveAll(List<Medicine> medicines) async {
    final prefs = await SharedPreferences.getInstance();
    await _write(prefs, medicines);
  }

  Future<void> _write(SharedPreferences prefs, List<Medicine> medicines) async {
    await prefs.setStringList(storageKey, [for (final m in medicines) m.name]);
    await prefs.setString(detailsKey, jsonEncode({
      for (final m in medicines)
        if (!m.isRegular || m.startDate != null)
          MedicineStore.normalize(m.name): m.toJson(),
    }));
  }

  /// Normalised name -> medicine. A broken value is ignored (the medicine is then regular).
  Map<String, Medicine> _readDetails(SharedPreferences prefs) {
    final raw = prefs.getString(detailsKey);
    if (raw == null) return {};
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return {
        for (final e in map.entries)
          e.key: Medicine.fromJson(e.value as Map<String, dynamic>),
      };
    } catch (_) {
      return {};
    }
  }
}

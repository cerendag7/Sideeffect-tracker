import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:side_effect_tracker/models/diary_entry.dart';

/// Günlük notlarını cihazda saklar (shared_preferences).
/// Her not JSON metnine çevrilip tek bir anahtar altında liste olarak tutulur.
class DiaryStorage {
  static const String storageKey = 'diary_entries';

  /// Uygulama açılışında çağrılır: kayıtlı notları okur, en yeni üstte olacak şekilde sıralar.
  Future<List<DiaryEntry>> loadEntries() async {
    final prefs = await SharedPreferences.getInstance();
    final rawList = prefs.getStringList(storageKey) ?? <String>[];

    final entries = rawList
        .map((raw) => DiaryEntry.fromJson(jsonDecode(raw) as Map<String, dynamic>))
        .toList();
    entries.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return entries;
  }

  /// Tüm listeyi yeniden yazar (not sayısı az olduğu için yeterince hızlı).
  Future<void> saveEntries(List<DiaryEntry> entries) async {
    final prefs = await SharedPreferences.getInstance();
    final rawList = entries.map((entry) => jsonEncode(entry.toJson())).toList();
    await prefs.setStringList(storageKey, rawList);
  }
}

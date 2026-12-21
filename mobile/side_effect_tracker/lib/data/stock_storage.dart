import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// What the user typed for one medicine: pills left, pills per day, expiry date.
class StockEntry {
  const StockEntry({this.pillsLeft, this.dailyDose, this.expiry});

  factory StockEntry.fromJson(Map<String, dynamic> json) => StockEntry(
        pillsLeft: (json['pillsLeft'] as num?)?.toDouble(),
        dailyDose: (json['dailyDose'] as num?)?.toDouble(),
        expiry: json['expiry'] == null
            ? null
            : DateTime.tryParse(json['expiry'] as String),
      );

  final double? pillsLeft;
  final double? dailyDose;
  final DateTime? expiry;

  Map<String, dynamic> toJson() => {
        'pillsLeft': pillsLeft,
        'dailyDose': dailyDose,
        'expiry': expiry?.toIso8601String(),
      };
}

/// Keeps the stock numbers on the phone (the server only calculates).
/// One JSON text: {"medicine name in lower case": {pillsLeft, dailyDose, expiry}}.
class StockStorage {
  static const String storageKey = 'stock';

  static String _key(String medicine) => medicine.trim().toLowerCase();

  Future<Map<String, StockEntry>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(storageKey);
    if (raw == null) return {};
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return {
        for (final e in map.entries)
          e.key: StockEntry.fromJson(e.value as Map<String, dynamic>),
      };
    } catch (_) {
      return {}; // A broken value must not block the screen.
    }
  }

  Future<StockEntry?> entryFor(String medicine) async =>
      (await load())[_key(medicine)];

  Future<void> save(String medicine, StockEntry entry) async {
    final all = await load();
    all[_key(medicine)] = entry;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(storageKey,
        jsonEncode({for (final e in all.entries) e.key: e.value.toJson()}));
  }

  static String keyOf(String medicine) => _key(medicine);
}

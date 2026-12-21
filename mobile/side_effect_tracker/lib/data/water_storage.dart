import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:side_effect_tracker/utils/day_key.dart';

/// Glasses of water per day, saved on the phone as {"2026-12-21": 3}.
class WaterStorage {
  WaterStorage({DateTime Function()? now}) : _now = now ?? DateTime.now;

  static const String storageKey = 'water_log';

  /// A normal daily goal for the progress bar (not medical advice).
  static const int goal = 8;
  static const int maxGlasses = 20;

  static final ValueNotifier<int> changes = ValueNotifier(0);

  final DateTime Function() _now;

  Future<Map<String, int>> _readAll() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(storageKey);
    if (raw == null) return {};
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return {for (final e in map.entries) e.key: (e.value as num).toInt()};
    } catch (_) {
      return {};
    }
  }

  Future<int> today() async => (await _readAll())[dayKey(_now())] ?? 0;

  /// Saves today's number (kept between 0 and [maxGlasses]) and returns it.
  Future<int> setToday(int glasses) async {
    final value = glasses.clamp(0, maxGlasses);
    final all = await _readAll();
    all[dayKey(_now())] = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(storageKey, jsonEncode(all));
    changes.value++;
    return value;
  }
}

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:side_effect_tracker/utils/day_key.dart';

/// One mood per day (position in `moods`), saved on the phone as {"2026-12-21": 3}.
class MoodStorage {
  MoodStorage({DateTime Function()? now}) : _now = now ?? DateTime.now;

  static const String storageKey = 'mood_log';

  /// Goes up when a mood is saved, so the Home and Diary pickers stay the same.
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
      return {}; // A broken value must not block the screen.
    }
  }

  /// Today's mood, or null if none was chosen.
  Future<int?> today() async => (await _readAll())[dayKey(_now())];

  Future<void> setToday(int mood) async {
    final all = await _readAll();
    all[dayKey(_now())] = mood;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(storageKey, jsonEncode(all));
    changes.value++;
  }
}

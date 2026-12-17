import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:side_effect_tracker/models/check_record.dart';

/// Keeps check results on the device; only the latest result of each note is kept.
class CheckHistoryStorage {
  static const String storageKey = 'check_history';

  Future<List<CheckRecord>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final records = <CheckRecord>[];
    for (final raw in prefs.getStringList(storageKey) ?? const <String>[]) {
      try {
        records
            .add(CheckRecord.fromJson(jsonDecode(raw) as Map<String, dynamic>));
      } catch (_) {
        // One broken row must not block the screen; the note can be checked again.
      }
    }
    return records;
  }

  /// Replaces the older result of the same note.
  Future<void> save(CheckRecord record) async {
    final others =
        (await load()).where((r) => r.noteCreatedAt != record.noteCreatedAt);
    await _write([...others, record]);
  }

  /// Also deletes the results of notes that were deleted from the diary; returns the rest.
  Future<List<CheckRecord>> loadForNotes(Iterable<DateTime> notes) async {
    final existing = notes.toSet();
    final all = await load();
    final kept = all.where((r) => existing.contains(r.noteCreatedAt)).toList();
    if (kept.length != all.length) await _write(kept);
    return kept;
  }

  Future<void> _write(List<CheckRecord> records) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
        storageKey, [for (final r in records) jsonEncode(r.toJson())]);
  }
}

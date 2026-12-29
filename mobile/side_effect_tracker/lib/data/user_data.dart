import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:side_effect_tracker/data/ai_consent_storage.dart';
import 'package:side_effect_tracker/data/check_history_storage.dart';
import 'package:side_effect_tracker/data/diary_storage.dart';
import 'package:side_effect_tracker/data/medicine_storage.dart';
import 'package:side_effect_tracker/data/mood_storage.dart';
import 'package:side_effect_tracker/data/stock_storage.dart';
import 'package:side_effect_tracker/data/water_storage.dart';
import 'package:side_effect_tracker/logic/app_lock.dart';
import 'package:side_effect_tracker/logic/app_settings.dart';
import 'package:side_effect_tracker/logic/reminders.dart';
import 'package:side_effect_tracker/logic/user_profile.dart';

/// "Download my data" and "Delete all my data": everything the app keeps is on the phone.
class UserData {
  /// All saved data as readable JSON text (the user can copy it).
  static Future<String> exportJson() async {
    final prefs = await SharedPreferences.getInstance();

    // Notes and results are saved as JSON text; turn them back into objects.
    List<dynamic> readList(String key) => [
          for (final raw in prefs.getStringList(key) ?? const <String>[])
            _decodeOrKeep(raw),
        ];

    final data = <String, dynamic>{
      'app': 'SideTrace',
      'exportedAt': DateTime.now().toIso8601String(),
      'profile': {
        'name': appProfile.name,
        'ageGroup': appProfile.ageGroup,
        'allergies': appProfile.allergies,
        'conditions': appProfile.conditions,
        'bloodType': appProfile.bloodType,
        'pregnant': appProfile.pregnant,
        'breastfeeding': appProfile.breastfeeding,
        'emergencyContact': {
          'name': appProfile.contactName,
          'phone': appProfile.contactPhone,
        },
      },
      'medicines': prefs.getStringList(MedicineStorage.storageKey) ?? <String>[],
      // How each medicine is taken (long term, until better, a few days) with its dates.
      'medicineDetails':
          _decodeOrKeep(prefs.getString(MedicineStorage.detailsKey) ?? '{}'),
      'diaryNotes': readList(DiaryStorage.storageKey),
      'checkResults': readList(CheckHistoryStorage.storageKey),
      'stock': _decodeOrKeep(prefs.getString(StockStorage.storageKey) ?? '{}'),
      'moodLog': _decodeOrKeep(prefs.getString(MoodStorage.storageKey) ?? '{}'),
      'waterLog': _decodeOrKeep(prefs.getString(WaterStorage.storageKey) ?? '{}'),
      'aiAllowed': prefs.getBool(AiConsentStorage.storageKey),
      'settings': {
        'theme': appSettings.themeMode.name,
        'textScale': appSettings.textScale,
        'checkNotesAutomatically': appSettings.autoCheck,
        'appLock': appLock.enabled,
        'reminders': {
          for (final r in appReminders.all)
            r.key: r.enabled ? r.timeText : 'off',
        },
      },
    };
    return const JsonEncoder.withIndent('  ').convert(data);
  }

  static dynamic _decodeOrKeep(String raw) {
    try {
      return jsonDecode(raw);
    } catch (_) {
      return raw;
    }
  }

  /// Removes everything the app saved. The app goes back to the welcome screens.
  static Future<void> deleteAll() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    appSettings.resetInMemory();
    appProfile.resetInMemory();
    appLock.resetInMemory();
    await appReminders.resetAndCancel();
    AiConsentStorage.changes.value++; // Open screens read the permission again.
  }
}

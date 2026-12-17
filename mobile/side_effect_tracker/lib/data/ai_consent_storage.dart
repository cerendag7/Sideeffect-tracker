import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The user's AI (Gemini) permission. null = not asked yet, which counts as NOT allowed.
class AiConsentStorage {
  static const String storageKey = 'ai_consent';

  /// Tells open screens that the permission changed (for example switched off in Help).
  static final ValueNotifier<int> changes = ValueNotifier(0);

  Future<bool?> load() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(storageKey);
  }

  Future<bool> isAllowed() async => await load() ?? false;

  Future<void> save(bool allowed) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(storageKey, allowed);
    changes.value++;
  }
}

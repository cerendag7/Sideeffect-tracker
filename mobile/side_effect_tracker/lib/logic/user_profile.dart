import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Age groups shown in the profile (a group, not an exact age).
const List<String> ageGroups = ['Under 18', '18-40', '41-64', '65+'];

/// The user's profile and whether the welcome screens were finished.
/// Everything is optional and stays on the phone (shared_preferences).
class UserProfile extends ChangeNotifier {
  static const String doneKey = 'onboarding_done';
  static const String nameKey = 'profile_name';
  static const String ageKey = 'profile_age_group';
  static const String allergiesKey = 'profile_allergies';

  bool _loaded = false;
  bool _onboardingDone = false;
  String _name = '';
  String _ageGroup = '';
  String _allergies = '';

  /// false until the saved values are read (the app shows a short splash).
  bool get loaded => _loaded;
  bool get onboardingDone => _onboardingDone;
  String get name => _name;
  String get ageGroup => _ageGroup;
  String get allergies => _allergies;

  /// Under 18: the AI (Gemini) permission stays off.
  bool get isMinor => _ageGroup == ageGroups.first;

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _onboardingDone = prefs.getBool(doneKey) ?? false;
      _name = prefs.getString(nameKey) ?? '';
      _ageGroup = prefs.getString(ageKey) ?? '';
      _allergies = prefs.getString(allergiesKey) ?? '';
    } catch (_) {
      // Keep the defaults: the welcome screens will show.
    }
    _loaded = true;
    notifyListeners();
  }

  Future<void> save({
    required String name,
    required String ageGroup,
    required String allergies,
  }) async {
    _name = name.trim();
    _ageGroup = ageGroup;
    _allergies = allergies.trim();
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(nameKey, _name);
      await prefs.setString(ageKey, _ageGroup);
      await prefs.setString(allergiesKey, _allergies);
    } catch (_) {
      // The profile still works until the app closes.
    }
  }

  Future<void> completeOnboarding() async {
    _onboardingDone = true;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(doneKey, true);
    } catch (_) {}
  }

  /// After "Delete all my data": forget everything in memory (storage is cleared elsewhere).
  void resetInMemory() {
    _onboardingDone = false;
    _name = '';
    _ageGroup = '';
    _allergies = '';
    _loaded = true;
    notifyListeners();
  }
}

/// One shared profile object for the whole app (same idea as appSettings).
final UserProfile appProfile = UserProfile();

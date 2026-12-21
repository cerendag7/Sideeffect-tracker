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
  static const String conditionsKey = 'profile_conditions';
  static const String bloodTypeKey = 'profile_blood_type';
  static const String contactNameKey = 'profile_contact_name';
  static const String contactPhoneKey = 'profile_contact_phone';

  bool _loaded = false;
  bool _onboardingDone = false;
  String _name = '';
  String _ageGroup = '';
  String _allergies = '';
  String _conditions = '';
  String _contactName = '';
  String _contactPhone = '';
  String _bloodType = '';

  /// false until the saved values are read (the app shows a short splash).
  bool get loaded => _loaded;
  bool get onboardingDone => _onboardingDone;
  String get name => _name;
  String get ageGroup => _ageGroup;
  String get allergies => _allergies;

  /// Health conditions as typed ("asthma, pregnant"); sent to /safety.
  String get conditions => _conditions;

  /// For the emergency card, as typed ("A Rh+").
  String get bloodType => _bloodType;

  /// The person to tell in an emergency (optional).
  String get contactName => _contactName;
  String get contactPhone => _contactPhone;

  /// Allergies as a list ("penicillin, aspirin" -> two items).
  List<String> get allergyList => splitList(_allergies);
  List<String> get conditionList => splitList(_conditions);

  /// Splits text at commas, semicolons and new lines; empty parts are dropped.
  static List<String> splitList(String text) => [
        for (final part in text.split(RegExp(r'[,;\n]')))
          if (part.trim().isNotEmpty) part.trim(),
      ];

  /// Under 18: the AI (Gemini) permission stays off.
  bool get isMinor => _ageGroup == ageGroups.first;

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _onboardingDone = prefs.getBool(doneKey) ?? false;
      _name = prefs.getString(nameKey) ?? '';
      _ageGroup = prefs.getString(ageKey) ?? '';
      _allergies = prefs.getString(allergiesKey) ?? '';
      _conditions = prefs.getString(conditionsKey) ?? '';
      _bloodType = prefs.getString(bloodTypeKey) ?? '';
      _contactName = prefs.getString(contactNameKey) ?? '';
      _contactPhone = prefs.getString(contactPhoneKey) ?? '';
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
    // null = keep the saved value (older callers do not know these fields).
    String? conditions,
    String? contactName,
    String? contactPhone,
    String? bloodType,
  }) async {
    _name = name.trim();
    _ageGroup = ageGroup;
    _allergies = allergies.trim();
    _conditions = conditions?.trim() ?? _conditions;
    _contactName = contactName?.trim() ?? _contactName;
    _contactPhone = contactPhone?.trim() ?? _contactPhone;
    _bloodType = bloodType?.trim() ?? _bloodType;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(nameKey, _name);
      await prefs.setString(ageKey, _ageGroup);
      await prefs.setString(allergiesKey, _allergies);
      await prefs.setString(conditionsKey, _conditions);
      await prefs.setString(bloodTypeKey, _bloodType);
      await prefs.setString(contactNameKey, _contactName);
      await prefs.setString(contactPhoneKey, _contactPhone);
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
    _conditions = '';
    _contactName = '';
    _contactPhone = '';
    _bloodType = '';
    _loaded = true;
    notifyListeners();
  }
}

/// One shared profile object for the whole app (same idea as appSettings).
final UserProfile appProfile = UserProfile();

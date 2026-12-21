import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Kullanıcının ayarları: tema, yazı boyutu, otomatik kontrol. Telefonda saklanır.
class AppSettings extends ChangeNotifier {
  static const String _themeKey = 'settings_theme';
  static const String _scaleKey = 'settings_text_scale';
  static const String _autoKey = 'settings_auto_check';

  ThemeMode _themeMode = ThemeMode.system;
  double _textScale = 1.0;
  bool _autoCheck = true;

  ThemeMode get themeMode => _themeMode;
  double get textScale => _textScale;

  /// true: a diary note is checked as soon as it is saved.
  bool get autoCheck => _autoCheck;

  /// Reads the saved choices. If storage fails, the defaults stay.
  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final themeName = prefs.getString(_themeKey);
      _themeMode = ThemeMode.values.firstWhere(
        (mode) => mode.name == themeName,
        orElse: () => ThemeMode.system,
      );
      _textScale = prefs.getDouble(_scaleKey) ?? 1.0;
      _autoCheck = prefs.getBool(_autoKey) ?? true;
      notifyListeners();
    } catch (_) {
      // Keep the defaults.
    }
  }

  /// After "Delete all my data": back to the defaults (storage is cleared elsewhere).
  void resetInMemory() {
    _themeMode = ThemeMode.system;
    _textScale = 1.0;
    _autoCheck = true;
    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    _themeMode = mode;
    notifyListeners();
    await _save((prefs) => prefs.setString(_themeKey, mode.name));
  }

  Future<void> setTextScale(double scale) async {
    _textScale = scale;
    notifyListeners();
    await _save((prefs) => prefs.setDouble(_scaleKey, scale));
  }

  Future<void> setAutoCheck(bool value) async {
    _autoCheck = value;
    notifyListeners();
    await _save((prefs) => prefs.setBool(_autoKey, value));
  }

  Future<void> _save(Future<bool> Function(SharedPreferences prefs) write) async {
    try {
      await write(await SharedPreferences.getInstance());
    } catch (_) {
      // The choice still works until the app closes.
    }
  }
}

/// One shared settings object for the whole app (simple, no extra package).
final AppSettings appSettings = AppSettings();

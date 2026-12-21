import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:side_effect_tracker/logic/biometric_auth.dart';

/// The fingerprint (or screen lock) for opening the app. Off by default.
/// The app locks at start, and again when it was in the background for a while.
class AppLock extends ChangeNotifier {
  static const String enabledKey = 'lock_enabled';

  /// How long the app may be in the background before it asks again.
  static const Duration lockAfter = Duration(seconds: 30);

  bool _loaded = false;
  bool _enabled = false;
  bool _locked = false;
  DateTime? _pausedAt;
  DateTime? _lastUnlock;

  bool get loaded => _loaded;
  bool get enabled => _enabled;

  /// The lock screen must be shown.
  bool get isLocked => _enabled && _locked;

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _enabled = prefs.getBool(enabledKey) ?? false;
    } catch (_) {
      _enabled = false;
    }
    _locked = _enabled; // A new start always asks first.
    _loaded = true;
    notifyListeners();
  }

  /// Turns the lock on. The user must pass the check once, so nobody locks themselves out.
  /// Returns null when it worked, otherwise a short message for the user.
  Future<String?> enable() async {
    if (!await biometricAuth.isAvailable()) {
      return 'Set up a fingerprint or a screen lock on this phone first.';
    }
    final ok = await biometricAuth.authenticate('Turn on the app lock');
    if (!ok) return 'The check was not passed, so the lock stays off.';
    _enabled = true;
    _locked = false;
    _lastUnlock = DateTime.now();
    await _save();
    notifyListeners();
    return null;
  }

  Future<void> disable() async {
    _enabled = false;
    _locked = false;
    await _save();
    notifyListeners();
  }

  /// Asks the phone. true = the app opens.
  Future<bool> unlock() async {
    final ok = await biometricAuth.authenticate('Open SideTrace');
    if (ok) {
      _locked = false;
      _pausedAt = null;
      _lastUnlock = DateTime.now();
      notifyListeners();
    }
    return ok;
  }

  void onPaused(DateTime now) => _pausedAt = now;

  /// Back from the background: lock if it was away longer than [lockAfter].
  void onResumed(DateTime now) {
    final paused = _pausedAt;
    _pausedAt = null;
    if (!_enabled || _locked || paused == null) return;
    // The phone's own dialog also pauses the app for a moment: ignore that.
    final unlocked = _lastUnlock;
    if (unlocked != null && now.difference(unlocked) < const Duration(seconds: 3)) {
      return;
    }
    if (now.difference(paused) >= lockAfter) {
      _locked = true;
      notifyListeners();
    }
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(enabledKey, _enabled);
    } catch (_) {}
  }

  /// After "Delete all my data" (storage is cleared elsewhere).
  void resetInMemory() {
    _enabled = false;
    _locked = false;
    _pausedAt = null;
    _lastUnlock = null;
    _loaded = true;
    notifyListeners();
  }
}

final AppLock appLock = AppLock();

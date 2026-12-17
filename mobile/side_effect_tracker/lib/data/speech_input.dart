import 'package:flutter/services.dart';

/// Opens the phone's own speech recognition window (Android, MainActivity.kt).
/// No extra package or microphone permission: the app that shows the window does the listening.
class SpeechInput {
  static const MethodChannel channel =
      MethodChannel('side_effect_tracker/speech');

  /// The spoken text; null if the user cancelled.
  /// Throws [SpeechUnavailable] if the phone has no speech recognition.
  Future<String?> listen() async {
    try {
      return await channel.invokeMethod<String>('listen');
    } on PlatformException {
      throw const SpeechUnavailable();
    } on MissingPluginException {
      throw const SpeechUnavailable(); // Not Android (for example web).
    }
  }
}

class SpeechUnavailable implements Exception {
  const SpeechUnavailable();
}

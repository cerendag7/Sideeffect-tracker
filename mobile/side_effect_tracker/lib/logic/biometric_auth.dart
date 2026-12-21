import 'package:local_auth/local_auth.dart';

/// Asks the phone to check the user (fingerprint, face or screen lock).
/// An interface, so tests can use a fake and never open the real phone dialog.
abstract class BiometricAuth {
  /// The phone has a fingerprint, face or screen lock that can be used.
  Future<bool> isAvailable();

  /// Shows the phone's own dialog. true only if the user passed it.
  Future<bool> authenticate(String reason);
}

/// The real one, built on the local_auth package. Any error counts as "not passed".
class LocalBiometricAuth implements BiometricAuth {
  final LocalAuthentication _auth = LocalAuthentication();

  @override
  Future<bool> isAvailable() async {
    try {
      return await _auth.isDeviceSupported();
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> authenticate(String reason) async {
    try {
      return await _auth.authenticate(
        localizedReason: reason,
        // The screen lock (PIN) is accepted too, for people without a fingerprint.
        options: const AuthenticationOptions(stickyAuth: true),
      );
    } catch (_) {
      return false;
    }
  }
}

/// The one used by the app. Tests replace it with a fake.
BiometricAuth biometricAuth = LocalBiometricAuth();

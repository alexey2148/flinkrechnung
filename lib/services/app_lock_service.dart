import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';

/// Platform channel helper for window-level security flags (e.g. Android `FLAG_SECURE`).
class AppSecurityPlatformChannel {
  const AppSecurityPlatformChannel._();

  static const MethodChannel _channel =
      MethodChannel('de.flinkrechnung.app/security');

  static Future<void> setSecureScreen(bool enabled) async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod<void>('setSecureScreen', {
        'enabled': enabled,
      });
    } on MissingPluginException {
      // Unsupported on platforms without the handler (e.g. iOS / widget tests).
    } on PlatformException {
      // Ignore platform channel failures so app startup/lock is never blocked.
    }
  }
}

/// Abstraction for optional app lock (Face ID / Touch ID / device passcode).
abstract class AppLockService {
  Future<bool> isDeviceAuthAvailable();
  Future<bool> authenticate({required String reason});
}

/// Default implementation backed by `local_auth` (Face ID / Touch ID / passcode).
class LocalAppLockService implements AppLockService {
  LocalAppLockService({LocalAuthentication? auth})
      : _auth = auth ?? LocalAuthentication();

  final LocalAuthentication _auth;

  @override
  Future<bool> isDeviceAuthAvailable() async {
    if (kIsWeb) return false;
    try {
      final supported = await _auth.isDeviceSupported();
      final canCheck = await _auth.canCheckBiometrics;
      return supported || canCheck;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> authenticate({required String reason}) async {
    if (kIsWeb) return false;
    try {
      return await _auth.authenticate(
        localizedReason: reason,
        biometricOnly: false,
        persistAcrossBackgrounding: true,
      );
    } catch (_) {
      return false;
    }
  }
}

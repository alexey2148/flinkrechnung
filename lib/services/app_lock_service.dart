import 'package:local_auth/local_auth.dart';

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

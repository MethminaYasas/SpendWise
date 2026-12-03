import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';

class AppLockService {
  AppLockService._();

  static final AppLockService instance = AppLockService._();

  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  final LocalAuthentication _localAuth = LocalAuthentication();

  static const String _enabledKey = 'app_lock_enabled';
  static const String _pinKey = 'app_lock_pin';
  static const String _biometricKey = 'app_lock_biometric_enabled';

  // Check whether App Lock is enabled.
  Future<bool> isLockEnabled() async {
    final value = await _storage.read(key: _enabledKey);
    return value == 'true';
  }

  // Check whether a PIN has been created.
  Future<bool> hasPin() async {
    final pin = await _storage.read(key: _pinKey);
    return pin != null && pin.isNotEmpty;
  }

  // Save a new six-digit PIN securely.
  Future<void> savePin(String pin) async {
    if (!RegExp(r'^\d{6}$').hasMatch(pin)) {
      throw Exception('PIN must contain exactly 6 digits.');
    }

    await _storage.write(key: _pinKey, value: pin);
  }

  // Check whether the entered PIN is correct.
  Future<bool> verifyPin(String enteredPin) async {
    final savedPin = await _storage.read(key: _pinKey);
    return savedPin != null && savedPin == enteredPin;
  }

  // Enable or disable App Lock.
  Future<void> setLockEnabled(bool enabled) async {
    await _storage.write(key: _enabledKey, value: enabled.toString());
  }

  // Check whether biometric authentication is available.
  Future<bool> isBiometricAvailable() async {
    try {
      final canCheck = await _localAuth.canCheckBiometrics;
      final biometrics = await _localAuth.getAvailableBiometrics();

      return canCheck && biometrics.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  // Check whether biometric unlock is enabled.
  Future<bool> isBiometricEnabled() async {
    final value = await _storage.read(key: _biometricKey);
    return value == 'true';
  }

  // Enable or disable biometric unlock.
  Future<void> setBiometricEnabled(bool enabled) async {
    await _storage.write(key: _biometricKey, value: enabled.toString());
  }

  // Request fingerprint or Face ID authentication.
  Future<bool> authenticateBiometric() async {
    try {
      final available = await isBiometricAvailable();

      if (!available) {
        return false;
      }

      return await _localAuth.authenticate(
        localizedReason: 'Unlock SpendWise to view your finances',
        biometricOnly: true,
        persistAcrossBackgrounding: true,
      );
    } catch (_) {
      return false;
    }
  }

  // Remove PIN and lock settings.
  Future<void> disableLock() async {
    await _storage.delete(key: _enabledKey);
    await _storage.delete(key: _pinKey);
    await _storage.delete(key: _biometricKey);
  }
}

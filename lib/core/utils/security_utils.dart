import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:local_auth/local_auth.dart';

class SecurityUtils {
  SecurityUtils._();

  static final LocalAuthentication _localAuth = LocalAuthentication();

  static String hashPin(String pin) {
    return sha256.convert(utf8.encode(pin.trim())).toString();
  }

  static bool isValidPinFormat(String pin) {
    final trimmed = pin.trim();
    return trimmed.length == 4 && RegExp(r'^\d{4}$').hasMatch(trimmed);
  }

  static Future<bool> isBiometricAvailable() async {
    try {
      final isSupported = await _localAuth.isDeviceSupported();
      final canCheck = await _localAuth.canCheckBiometrics;
      return isSupported && canCheck;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> authenticateWithBiometrics({
    String reason = 'Authenticate to unlock Smart Shop Manager',
  }) async {
    try {
      final available = await isBiometricAvailable();
      if (!available) return false;
      return await _localAuth.authenticate(
        localizedReason: reason,
        options: const AuthenticationOptions(
          biometricOnly: true,
          stickyAuth: true,
        ),
      );
    } catch (_) {
      return false;
    }
  }
}

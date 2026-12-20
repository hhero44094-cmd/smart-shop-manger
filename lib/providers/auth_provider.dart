import 'package:flutter/foundation.dart';
import '../core/utils/security_utils.dart';
import '../data/models/user_model.dart';
import '../data/repositories/auth_repository.dart';

class AuthProvider extends ChangeNotifier {
  AuthProvider({AuthRepository? authRepository})
    : _authRepository = authRepository ?? AuthRepository();

  final AuthRepository _authRepository;

  UserModel? _currentUser;
  bool _isAuthenticated = false;
  bool _isLoading = false;
  bool _biometricAvailable = false;
  String? _errorMessage;

  UserModel? get currentUser => _currentUser;
  bool get isAuthenticated => _isAuthenticated;
  bool get isLoading => _isLoading;
  bool get biometricAvailable => _biometricAvailable;
  bool get isBiometricEnabled => _currentUser?.biometricEnabled ?? false;
  String? get errorMessage => _errorMessage;

  Future<void> initialize() async {
    _isLoading = true;
    notifyListeners();
    try {
      _currentUser = await _authRepository.getActiveUser();
      _biometricAvailable = await SecurityUtils.isBiometricAvailable();
      _errorMessage = null;
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void unlockBypass() {
    _isAuthenticated = true;
    _errorMessage = null;
    notifyListeners();
  }

  void lockApp() {
    _isAuthenticated = false;
    notifyListeners();
  }

  Future<bool> verifyPin(String pin) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final ok = await _authRepository.verifyPin(pin);
      if (ok) {
        _isAuthenticated = true;
        _currentUser = await _authRepository.getActiveUser();
      } else {
        _errorMessage = 'Incorrect PIN. Please try again.';
      }
      return ok;
    } catch (e) {
      _errorMessage = e.toString();
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> loginWithBiometrics() async {
    _errorMessage = null;
    final ok = await SecurityUtils.authenticateWithBiometrics();
    if (ok) {
      await _authRepository.recordBiometricLogin();
      _isAuthenticated = true;
      _currentUser = await _authRepository.getActiveUser();
      notifyListeners();
    }
    return ok;
  }

  Future<bool> changePin({
    required String currentPin,
    required String newPin,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final changed = await _authRepository.changePin(
        currentPin: currentPin,
        newPin: newPin,
      );
      if (!changed) {
        _errorMessage = 'Current PIN is incorrect.';
      } else {
        _currentUser = await _authRepository.getActiveUser();
      }
      return changed;
    } catch (e) {
      _errorMessage = e.toString();
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> setBiometricEnabled(bool enabled) async {
    await _authRepository.setBiometricEnabled(enabled);
    _currentUser = await _authRepository.getActiveUser();
    notifyListeners();
  }

  Future<void> updateUserName(String fullName) async {
    await _authRepository.updateUserName(fullName);
    _currentUser = await _authRepository.getActiveUser();
    notifyListeners();
  }
}

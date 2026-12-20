import 'package:flutter/material.dart';
import '../data/models/shop_settings_model.dart';
import '../data/repositories/settings_repository.dart';

class SettingsProvider extends ChangeNotifier {
  SettingsProvider({SettingsRepository? settingsRepository})
    : _settingsRepository = settingsRepository ?? SettingsRepository();

  final SettingsRepository _settingsRepository;

  ShopSettingsModel _settings = ShopSettingsModel(
    shopName: 'My General Store',
    updatedAt: '',
  );
  bool _isLoading = false;
  String? _errorMessage;

  ShopSettingsModel get settings => _settings;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  ThemeMode get themeMode =>
      _settings.themeMode == 'dark' ? ThemeMode.dark : ThemeMode.light;

  Locale get locale => Locale(_settings.languageCode);

  String get currencySymbol => _settings.currencySymbol;
  String get dateFormat => _settings.dateFormat;

  Future<void> loadSettings() async {
    _isLoading = true;
    notifyListeners();
    try {
      _settings = await _settingsRepository.getSettings();
      _errorMessage = null;
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> saveSettings(ShopSettingsModel updated) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      _settings = await _settingsRepository.updateSettings(updated);
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> toggleDarkMode(bool isDark) async {
    await saveSettings(
      _settings.copyWith(themeMode: isDark ? 'dark' : 'light'),
    );
  }

  Future<void> setLanguage(String languageCode) async {
    await saveSettings(_settings.copyWith(languageCode: languageCode));
  }

  Future<void> toggleNotifications(bool enabled) async {
    await saveSettings(_settings.copyWith(notificationsEnabled: enabled));
  }

  Future<void> toggleAppLock(bool enabled) async {
    await saveSettings(_settings.copyWith(appLockEnabled: enabled));
  }

  Future<void> toggleAutoBackup(bool enabled) async {
    await saveSettings(_settings.copyWith(autoBackupEnabled: enabled));
  }

  void reset() {
    _settings = ShopSettingsModel(shopName: 'My General Store', updatedAt: '');
    _isLoading = false;
    _errorMessage = null;
    notifyListeners();
  }
}

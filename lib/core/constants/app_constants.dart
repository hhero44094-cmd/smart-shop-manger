import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class AppConstants {
  AppConstants._();

  static const String appName = 'Smart Shop Manager';
  static const String appVersion = '1.7.0';
  static const String appTagline = 'Sales, Stock & Ledger';
  static const String defaultCurrencyCode = 'PKR';
  static const String defaultCurrencySymbol = 'Rs';

  static const List<String> productUnits = [
    'pcs',
    'kg',
    'g',
    'L',
    'ml',
    'box',
    'pack',
    'dozen',
    'bag',
    'bottle',
  ];

  static const List<String> dateFormats = [
    'dd MMM yyyy',
    'dd/MM/yyyy',
    'MM/dd/yyyy',
    'yyyy-MM-dd',
  ];

  static const List<String> paymentTypes = ['CASH', 'PARTIAL', 'CREDIT'];

  static const List<Color> avatarColors = [
    AppColors.primaryNavy,
    AppColors.emerald,
    AppColors.primaryNavyLight,
    AppColors.emeraldDark,
    AppColors.primaryNavyDark,
    AppColors.purpleAccent, // navy shade
    AppColors.tealAccent, // emerald
    AppColors.alertRed,
  ];

  static Color colorFromHex(String hex, {Color fallback = AppColors.emerald}) {
    final cleaned = hex.replaceAll('#', '').trim();
    if (cleaned.length == 6) {
      final value = int.tryParse('FF$cleaned', radix: 16);
      if (value != null) return Color(value);
    } else if (cleaned.length == 8) {
      final value = int.tryParse(cleaned, radix: 16);
      if (value != null) return Color(value);
    }
    return fallback;
  }

  static Color avatarColorForName(String name) {
    if (name.trim().isEmpty) return AppColors.primaryNavy;
    final hash = name.codeUnits.fold<int>(0, (prev, c) => prev + c);
    return avatarColors[hash % avatarColors.length];
  }
}

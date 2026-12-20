import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// The ONE Smart Shop Manager logo — the exact same emerald-storefront-on-
/// navy icon used as the Android launcher icon. Every place in the app that
/// shows a logo (splash, login, create PIN, lock, dashboard, drawer,
/// settings, about) uses this widget so the branding never differs.
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 72, this.glow = false});

  final double size;

  /// Soft emerald glow behind the logo (dark auth/splash screens).
  final bool glow;

  static const String assetPath = 'assets/icon/app_icon.png';

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(size * 0.24);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: glow
            ? [
                BoxShadow(
                  color: AppColors.emerald.withValues(alpha: 0.5),
                  blurRadius: 36,
                  spreadRadius: 2,
                ),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Image.asset(
          assetPath,
          width: size,
          height: size,
          fit: BoxFit.cover,
          filterQuality: FilterQuality.high,
        ),
      ),
    );
  }
}

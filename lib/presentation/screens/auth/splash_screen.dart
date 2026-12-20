import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/repositories/backup_repository.dart';
import '../../../data/services/auth_service.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/settings_provider.dart';
import '../../navigation/main_shell.dart';
import 'create_pin_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fadeAnim;
  late final Animation<double> _progressAnim;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
    _fadeAnim = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.65, curve: Curves.easeOut),
    );
    _progressAnim = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.15, 1.0, curve: Curves.easeInOut),
    );
    _controller.forward();
    _bootstrapApp();
  }

  Future<void> _bootstrapApp() async {
    final settingsProvider = context.read<SettingsProvider>();
    final authProvider = context.read<AuthProvider>();

    await Future.wait([
      settingsProvider.loadSettings(),
      authProvider.initialize(),
      Future<void>.delayed(const Duration(milliseconds: 1500)),
    ]);

    // Check daily auto-backup silently in background
    try {
      await BackupRepository().checkAndRunAutoBackup();
    } catch (_) {}

    if (!mounted) return;

    // Cloud account gate: when Firebase is available and nobody is logged
    // in, show login first. If Firebase failed to initialise, skip login
    // so the shopkeeper is never locked out of their local data.
    final authService = AuthService.instance;
    if (authService.firebaseReady && !authService.isLoggedIn) {
      Navigator.of(context).pushReplacementNamed(AppRoutes.login);
      return;
    }

    // Logged in (or Firebase unavailable): create-PIN prompt if needed,
    // then lock screen or straight into the shop. When Firebase is
    // unavailable there is no account to confirm, so skip PIN setup and
    // never lock the shopkeeper out of local data with a default PIN.
    if (authService.firebaseReady) {
      await goToAppAfterLogin(context);
    } else if (settingsProvider.settings.appLockEnabled &&
        authProvider.pinSet) {
      Navigator.of(context).pushReplacementNamed(AppRoutes.lock);
    } else {
      authProvider.unlockBypass();
      Navigator.of(context).pushReplacementNamed(AppRoutes.mainShell);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              AppColors.primaryNavy,
              Color(0xFF0E1B2D),
              AppColors.primaryNavyDark,
            ],
          ),
        ),
        child: SafeArea(
          child: FadeTransition(
            opacity: _fadeAnim,
            child: Column(
              children: [
                const Spacer(flex: 3),
                // Brand Logo with Subtle Glow
                Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    color: AppColors.emerald,
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.emerald.withValues(alpha: 0.35),
                        blurRadius: 32,
                        spreadRadius: 4,
                      ),
                    ],
                  ),
                  child: const Stack(
                    alignment: Alignment.center,
                    children: [
                      Icon(
                        Icons.storefront_rounded,
                        size: 52,
                        color: Colors.white,
                      ),
                      Positioned(
                        right: 14,
                        bottom: 14,
                        child: CircleAvatar(
                          radius: 10,
                          backgroundColor: AppColors.primaryNavy,
                          child: Icon(
                            Icons.check_rounded,
                            size: 13,
                            color: AppColors.emerald,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 28),
                const Text(
                  'SMART',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 30,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.5,
                  ),
                ),
                const Text(
                  'SHOP',
                  style: TextStyle(
                    color: AppColors.emerald,
                    fontSize: 30,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.5,
                    height: 1.05,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'MANAGER',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 6,
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  width: 140,
                  height: 1,
                  color: Colors.white.withValues(alpha: 0.14),
                ),
                const SizedBox(height: 12),
                Text(
                  context.tr('tagline'),
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w400,
                  ),
                ),
                const Spacer(flex: 3),
                // Loading Progress Bar
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 56),
                  child: AnimatedBuilder(
                    animation: _progressAnim,
                    builder: (context, _) {
                      return ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: LinearProgressIndicator(
                          value: _progressAnim.value,
                          minHeight: 5,
                          backgroundColor: Colors.white.withValues(alpha: 0.12),
                          valueColor: const AlwaysStoppedAnimation<Color>(
                            AppColors.emerald,
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Loading your shop...',
                  style: TextStyle(color: Colors.white60, fontSize: 12),
                ),
                const Spacer(flex: 1),
                // Offline-First Footer Badge
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.12),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.verified_user_outlined,
                        color: AppColors.emerald,
                        size: 14,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        context.tr('offline_badge'),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'v ${AppConstants.appVersion}  •  Made for Retail',
                  style: TextStyle(color: Colors.white38, fontSize: 11),
                ),
                const SizedBox(height: 22),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

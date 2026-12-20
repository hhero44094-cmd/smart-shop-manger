import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/database/database_helper.dart';
import '../../../data/repositories/backup_repository.dart';
import '../../../data/services/auth_service.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/settings_provider.dart';
import '../../navigation/main_shell.dart';
import '../../widgets/app_logo.dart';
import '../../widgets/auth_background.dart';
import 'account_session.dart';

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
    // No database is touched until we know WHICH account is active:
    // each account has its own DB file (v1.4), and opening the wrong
    // one is exactly how another shop's data used to appear.
    await Future<void>.delayed(const Duration(milliseconds: 1500));
    if (!mounted) return;

    final authService = AuthService.instance;

    // Cloud account gate: when Firebase is available and nobody is
    // logged in, show login first (no DB opened at all).
    if (authService.firebaseReady && !authService.isLoggedIn) {
      Navigator.of(context).pushReplacementNamed(AppRoutes.login);
      return;
    }

    if (authService.firebaseReady) {
      // Already logged in: open this account's DB, pull cloud data
      // behind the loading screen, then PIN flow / into the shop.
      await goToAppAfterLogin(context);
      return;
    }

    // Firebase unavailable: never lock the shopkeeper out of local
    // data. Open the offline fallback DB and continue as before.
    final settingsProvider = context.read<SettingsProvider>();
    final authProvider = context.read<AuthProvider>();
    await DatabaseHelper.instance.openLocalFallback();
    await Future.wait([
      settingsProvider.loadSettings(),
      authProvider.initialize(),
    ]);
    try {
      await BackupRepository().checkAndRunAutoBackup();
    } catch (_) {}
    if (!mounted) return;
    if (settingsProvider.settings.appLockEnabled && authProvider.pinSet) {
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
    // Same dark navy + emerald backdrop, same AppLogo and same title
    // styling as the login screen — one design from splash to login.
    return Scaffold(
      body: AuthBackground(
        child: FadeTransition(
          opacity: _fadeAnim,
          child: Column(
            children: [
              const Spacer(flex: 3),
              const AppLogo(size: 110, glow: true),
              const SizedBox(height: 26),
              const Text(
                'Smart Shop Manager',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 29,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.2,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                context.tr('tagline'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Color(0xFFC7D2E8),
                  fontSize: 14.5,
                  height: 1.45,
                ),
              ),
              const Spacer(flex: 3),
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
    );
  }
}

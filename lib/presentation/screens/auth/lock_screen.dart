import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/settings_provider.dart';
import '../../navigation/main_shell.dart';

class LockScreen extends StatefulWidget {
  const LockScreen({super.key});

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen>
    with SingleTickerProviderStateMixin {
  String _pin = '';
  String? _errorText;
  bool _verifying = false;

  late final AnimationController _shakeController;

  @override
  void initState() {
    super.initState();
    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _tryAutoBiometric();
    });
  }

  Future<void> _tryAutoBiometric() async {
    final auth = context.read<AuthProvider>();
    if (auth.biometricAvailable && auth.isBiometricEnabled) {
      final ok = await auth.loginWithBiometrics();
      if (ok && mounted) {
        Navigator.of(context).pushReplacementNamed(AppRoutes.mainShell);
      }
    }
  }

  @override
  void dispose() {
    _shakeController.dispose();
    super.dispose();
  }

  void _onDigitTap(String digit) {
    if (_verifying || _pin.length >= 4) return;
    setState(() {
      _pin += digit;
      _errorText = null;
    });
    if (_pin.length == 4) {
      _submitPin();
    }
  }

  void _onBackspace() {
    if (_verifying || _pin.isEmpty) return;
    setState(() {
      _pin = _pin.substring(0, _pin.length - 1);
      _errorText = null;
    });
  }

  Future<void> _submitPin() async {
    setState(() => _verifying = true);
    final auth = context.read<AuthProvider>();
    final ok = await auth.verifyPin(_pin);

    if (!mounted) return;

    if (ok) {
      Navigator.of(context).pushReplacementNamed(AppRoutes.mainShell);
    } else {
      _shakeController.forward(from: 0);
      setState(() {
        _pin = '';
        _verifying = false;
        _errorText = context.tr('wrong_pin');
      });
    }
  }

  Future<void> _handleBiometricTap() async {
    final auth = context.read<AuthProvider>();
    if (!auth.biometricAvailable) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Biometric authentication is not available on this device.',
          ),
        ),
      );
      return;
    }
    final ok = await auth.loginWithBiometrics();
    if (ok && mounted) {
      Navigator.of(context).pushReplacementNamed(AppRoutes.mainShell);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>().settings;
    final auth = context.watch<AuthProvider>();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Column(
            children: [
              const Spacer(flex: 1),
              // App Icon
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: AppColors.primaryNavy,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Icon(
                  Icons.storefront_rounded,
                  color: AppColors.emerald,
                  size: 30,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                context.tr('welcome_back'),
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 4),
              Text(
                context.tr('enter_pin'),
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 14),
              // Shop Name Pill
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkCard : AppColors.cardBackground,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
                  border: Border.all(color: Theme.of(context).dividerColor),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.store_outlined,
                      size: 16,
                      color: AppColors.emerald,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      settings.shopName,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Shake Animated PIN Dots
              AnimatedBuilder(
                animation: _shakeController,
                builder: (context, child) {
                  final double offset =
                      math.sin(_shakeController.value * math.pi * 6) * 10;
                  return Transform.translate(
                    offset: Offset(offset, 0),
                    child: child,
                  );
                },
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(4, (index) {
                    final filled = index < _pin.length;
                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 140),
                      margin: const EdgeInsets.symmetric(horizontal: 9),
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _errorText != null
                            ? AppColors.alertRed
                            : (filled
                                  ? AppColors.primaryNavy
                                  : Colors.transparent),
                        border: Border.all(
                          color: _errorText != null
                              ? AppColors.alertRed
                              : (filled
                                    ? AppColors.primaryNavy
                                    : AppColors.textMuted),
                          width: 1.8,
                        ),
                      ),
                    );
                  }),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 20,
                child: _errorText != null
                    ? Text(
                        _errorText!,
                        style: const TextStyle(
                          color: AppColors.alertRed,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      )
                    : null,
              ),
              const SizedBox(height: 10),

              // Numeric Keypad
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 300),
                child: Column(
                  children: [
                    _buildKeyRow(['1', '2', '3']),
                    const SizedBox(height: 12),
                    _buildKeyRow(['4', '5', '6']),
                    const SizedBox(height: 12),
                    _buildKeyRow(['7', '8', '9']),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _KeypadActionButton(
                          icon: Icons.fingerprint_rounded,
                          color: AppColors.emerald,
                          backgroundColor: AppColors.emeraldSoft,
                          onTap: auth.biometricAvailable
                              ? _handleBiometricTap
                              : null,
                        ),
                        _KeypadDigitButton(
                          digit: '0',
                          onTap: () => _onDigitTap('0'),
                        ),
                        _KeypadActionButton(
                          icon: Icons.backspace_outlined,
                          color: AppColors.textPrimary,
                          backgroundColor: Colors.transparent,
                          onTap: _onBackspace,
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const Spacer(flex: 1),

              // Bottom Action Cards
              Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: _handleBiometricTap,
                      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          vertical: 12,
                          horizontal: 10,
                        ),
                        decoration: BoxDecoration(
                          color: isDark
                              ? AppColors.darkCard
                              : AppColors.cardBackground,
                          borderRadius: BorderRadius.circular(
                            AppSpacing.radiusMd,
                          ),
                          border: Border.all(
                            color: Theme.of(context).dividerColor,
                          ),
                        ),
                        child: Column(
                          children: [
                            const Icon(
                              Icons.fingerprint_rounded,
                              color: AppColors.emerald,
                              size: 22,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              context.tr('use_fingerprint'),
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.labelMedium,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        vertical: 12,
                        horizontal: 10,
                      ),
                      decoration: BoxDecoration(
                        color: isDark
                            ? AppColors.darkCard
                            : AppColors.cardBackground,
                        borderRadius: BorderRadius.circular(
                          AppSpacing.radiusMd,
                        ),
                        border: Border.all(
                          color: Theme.of(context).dividerColor,
                        ),
                      ),
                      child: Column(
                        children: [
                          const Icon(
                            Icons.cloud_off_rounded,
                            color: AppColors.primaryNavy,
                            size: 22,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            context.tr('secure_offline'),
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.labelMedium,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'Your data stays on this device',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildKeyRow(List<String> digits) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: digits
          .map((d) => _KeypadDigitButton(digit: d, onTap: () => _onDigitTap(d)))
          .toList(),
    );
  }
}

class _KeypadDigitButton extends StatelessWidget {
  const _KeypadDigitButton({required this.digit, required this.onTap});

  final String digit;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(36),
      child: SizedBox(
        width: 66,
        height: 56,
        child: Center(
          child: Text(
            digit,
            style: Theme.of(
              context,
            ).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
        ),
      ),
    );
  }
}

class _KeypadActionButton extends StatelessWidget {
  const _KeypadActionButton({
    required this.icon,
    required this.color,
    required this.backgroundColor,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final Color backgroundColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(36),
      child: Container(
        width: 56,
        height: 56,
        decoration: BoxDecoration(
          color: backgroundColor,
          shape: BoxShape.circle,
        ),
        child: Icon(
          icon,
          color: onTap == null ? AppColors.textMuted : color,
          size: 24,
        ),
      ),
    );
  }
}

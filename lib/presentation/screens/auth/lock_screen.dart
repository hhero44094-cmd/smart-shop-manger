import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../data/services/auth_service.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/settings_provider.dart';
import '../../navigation/main_shell.dart';
import '../../widgets/app_logo.dart';
import '../../widgets/auth_background.dart';
import 'create_pin_screen.dart';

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
  bool _resetting = false;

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
    if (_verifying || _resetting || _pin.length >= 4) return;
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

  /// Forgot PIN: re-confirm the shop account (password or Google), then
  /// let the shopkeeper set a new PIN. Needs internet; shop data stays
  /// safe in the cloud either way.
  Future<void> _forgotPin() async {
    if (_resetting) return;
    final service = AuthService.instance;
    if (!service.firebaseReady || !service.isLoggedIn) {
      _showMessage(
        'PIN reset needs your shop account. Connect to the internet and '
        'log in first — your data stays safe in the cloud.',
      );
      return;
    }

    bool confirmed = false;
    if (service.hasPasswordProvider) {
      confirmed = await _confirmWithPassword(service);
    } else if (service.hasGoogleProvider) {
      setState(() => _resetting = true);
      try {
        confirmed = await service.reauthenticateWithGoogle();
        if (!confirmed && mounted) {
          _showMessage(
            'Google confirmation was cancelled or a different account '
            'was chosen. Use the same Google account as this shop.',
          );
        }
      } catch (e) {
        if (mounted) _showMessage(AuthService.friendlyError(e));
      } finally {
        if (mounted) setState(() => _resetting = false);
      }
    } else {
      _showMessage(
        'PIN reset needs internet to confirm your account. '
        'Your data stays safe in the cloud.',
      );
      return;
    }

    if (!confirmed || !mounted) return;
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => const CreatePinScreen(
          title: 'Set a new PIN',
          subtitle: 'Account confirmed. Choose a new 4-digit PIN.',
        ),
      ),
    );
    if (created == true && mounted) {
      context.read<AuthProvider>().unlockBypass();
      Navigator.of(context).pushReplacementNamed(AppRoutes.mainShell);
    }
  }

  Future<bool> _confirmWithPassword(AuthService service) async {
    final passwordCtrl = TextEditingController();
    final email = service.currentEmail ?? '';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Forgot PIN?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Enter your account password for $email to confirm it is '
              'you. Internet is needed for this check.',
            ),
            const SizedBox(height: 14),
            TextField(
              controller: passwordCtrl,
              obscureText: true,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Account password',
                prefixIcon: Icon(Icons.lock_outline_rounded),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(minimumSize: const Size(90, 40)),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
    if (ok != true) return false;
    setState(() => _resetting = true);
    try {
      await service.reauthenticateWithPassword(passwordCtrl.text);
      return true;
    } catch (e) {
      if (mounted) _showMessage(AuthService.friendlyError(e));
      return false;
    } finally {
      if (mounted) setState(() => _resetting = false);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 5)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>().settings;
    final auth = context.watch<AuthProvider>();

    return Scaffold(
      body: AuthBackground(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Column(
            children: [
              const Spacer(flex: 1),
              const AppLogo(size: 72, glow: true),
              const SizedBox(height: 20),
              Text(
                context.tr('welcome_back'),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 25,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                context.tr('enter_pin'),
                style: const TextStyle(color: Colors.white70, fontSize: 13.5),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.18),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.store_outlined,
                      size: 16,
                      color: AuthBackground.emeraldBright,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      settings.shopName,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 28),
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
                      margin: const EdgeInsets.symmetric(horizontal: 10),
                      width: 15,
                      height: 15,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _errorText != null
                            ? const Color(0xFFE05252)
                            : (filled
                                  ? AuthBackground.emeraldBright
                                  : Colors.transparent),
                        border: Border.all(
                          color: _errorText != null
                              ? const Color(0xFFE05252)
                              : (filled
                                    ? AuthBackground.emeraldBright
                                    : Colors.white54),
                          width: 1.8,
                        ),
                      ),
                    );
                  }),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 22,
                child: _errorText != null
                    ? Text(
                        _errorText!,
                        style: const TextStyle(
                          color: Color(0xFFFF8A80),
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      )
                    : (_resetting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.2,
                                color: AuthBackground.emeraldBright,
                              ),
                            )
                          : null),
              ),
              const SizedBox(height: 10),
              PinKeypad(
                onDigit: _onDigitTap,
                onBackspace: _onBackspace,
                leading: InkWell(
                  onTap: auth.biometricAvailable ? _handleBiometricTap : null,
                  borderRadius: BorderRadius.circular(36),
                  child: Icon(
                    Icons.fingerprint_rounded,
                    color: auth.biometricAvailable
                        ? AuthBackground.emeraldBright
                        : Colors.white24,
                    size: 30,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              TextButton(
                onPressed: _resetting ? null : _forgotPin,
                child: const Text(
                  'Forgot PIN?',
                  style: TextStyle(
                    color: AuthBackground.emeraldBright,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const Spacer(flex: 1),
              const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.cloud_outlined,
                    color: AuthBackground.emeraldBright,
                    size: 16,
                  ),
                  SizedBox(width: 7),
                  Flexible(
                    child: Text(
                      'Works offline – data syncs when internet is on',
                      style: TextStyle(color: Colors.white60, fontSize: 12),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
            ],
          ),
        ),
      ),
    );
  }
}

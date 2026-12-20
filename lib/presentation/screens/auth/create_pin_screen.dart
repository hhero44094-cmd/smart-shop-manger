import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../providers/auth_provider.dart';
import '../../../providers/settings_provider.dart';
import '../../navigation/main_shell.dart';
import '../../widgets/app_logo.dart';
import '../../widgets/auth_background.dart';

/// Where to go once the account is logged in: create-PIN prompt first
/// (only until the shopkeeper sets a PIN or skips), then the PIN lock if
/// app lock is on, otherwise straight into the shop.
Future<void> goToAppAfterLogin(BuildContext context) async {
  final auth = context.read<AuthProvider>();
  final settingsProvider = context.read<SettingsProvider>();
  await auth.initialize();
  if (!context.mounted) return;

  if (!auth.pinSet && !auth.pinSetupSkipped) {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const CreatePinScreen(allowSkip: true)),
    );
    if (!context.mounted) return;
    if (created == true) {
      // A PIN the user just created should actually protect the app.
      await settingsProvider.toggleAppLock(true);
      if (!context.mounted) return;
      auth.unlockBypass();
      Navigator.of(context).pushReplacementNamed(AppRoutes.mainShell);
      return;
    }
    // Skipped: no PIN, so app lock must stay off (the old default PIN
    // must never be the thing guarding the shop).
    if (settingsProvider.settings.appLockEnabled) {
      await settingsProvider.toggleAppLock(false);
      if (!context.mounted) return;
    }
    auth.unlockBypass();
    Navigator.of(context).pushReplacementNamed(AppRoutes.mainShell);
    return;
  }

  if (settingsProvider.settings.appLockEnabled && auth.pinSet) {
    Navigator.of(context).pushReplacementNamed(AppRoutes.lock);
  } else {
    auth.unlockBypass();
    Navigator.of(context).pushReplacementNamed(AppRoutes.mainShell);
  }
}

/// Create (or reset) the shopkeeper's own 4-digit PIN.
///
/// Used for first-time setup after login ([allowSkip] true), from
/// Settings when turning app lock on, and after Forgot PIN account
/// re-confirmation. Pops with `true` when a PIN was saved, `false` when
/// skipped/cancelled.
class CreatePinScreen extends StatefulWidget {
  const CreatePinScreen({
    super.key,
    this.allowSkip = false,
    this.title = 'Create your PIN',
    this.subtitle =
        'This PIN locks the app on this phone. '
        'Choose 4 digits only you know.',
  });

  final bool allowSkip;
  final String title;
  final String subtitle;

  @override
  State<CreatePinScreen> createState() => _CreatePinScreenState();
}

class _CreatePinScreenState extends State<CreatePinScreen>
    with SingleTickerProviderStateMixin {
  String _pin = '';
  String? _firstPin;
  String? _error;
  bool _saving = false;
  bool _useFingerprint = true;

  late final AnimationController _shakeController;

  bool get _confirming => _firstPin != null;

  @override
  void initState() {
    super.initState();
    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
  }

  @override
  void dispose() {
    _shakeController.dispose();
    super.dispose();
  }

  void _onDigit(String digit) {
    if (_saving || _pin.length >= 4) return;
    setState(() {
      _pin += digit;
      _error = null;
    });
    if (_pin.length == 4) _onPinComplete();
  }

  void _onBackspace() {
    if (_saving || _pin.isEmpty) return;
    setState(() {
      _pin = _pin.substring(0, _pin.length - 1);
      _error = null;
    });
  }

  Future<void> _onPinComplete() async {
    if (!_confirming) {
      if (_pin == '1234') {
        _shakeController.forward(from: 0);
        setState(() {
          _pin = '';
          _error = '1234 is too easy to guess. Choose a different PIN.';
        });
        return;
      }
      setState(() {
        _firstPin = _pin;
        _pin = '';
      });
      return;
    }
    if (_pin != _firstPin) {
      _shakeController.forward(from: 0);
      setState(() {
        _pin = '';
        _firstPin = null;
        _error = 'PINs did not match. Please create your PIN again.';
      });
      return;
    }
    setState(() => _saving = true);
    final auth = context.read<AuthProvider>();
    try {
      await auth.createPin(_pin);
      if (_useFingerprint && auth.biometricAvailable) {
        await auth.setBiometricEnabled(true);
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _pin = '';
          _firstPin = null;
          _error = 'Could not save the PIN. Please try again.';
        });
      }
    }
  }

  Future<void> _skip() async {
    await context.read<AuthProvider>().skipPinSetup();
    if (mounted) Navigator.of(context).pop(false);
  }

  @override
  Widget build(BuildContext context) {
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
                _confirming ? 'Confirm your PIN' : widget.title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 25,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _confirming
                    ? 'Enter the same 4 digits again.'
                    : widget.subtitle,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70, fontSize: 13.5),
              ),
              const SizedBox(height: 30),
              AnimatedBuilder(
                animation: _shakeController,
                builder: (context, child) {
                  final offset =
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
                        color: _error != null
                            ? const Color(0xFFE05252)
                            : (filled
                                  ? AuthBackground.emeraldBright
                                  : Colors.transparent),
                        border: Border.all(
                          color: _error != null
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
                height: 34,
                child: _error != null
                    ? Text(
                        _error!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Color(0xFFFF8A80),
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      )
                    : (_saving
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.4,
                                color: AuthBackground.emeraldBright,
                              ),
                            )
                          : null),
              ),
              const SizedBox(height: 8),
              PinKeypad(onDigit: _onDigit, onBackspace: _onBackspace),
              if (auth.biometricAvailable && !_confirming) ...[
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.fingerprint_rounded,
                      color: AuthBackground.emeraldBright,
                      size: 19,
                    ),
                    const SizedBox(width: 8),
                    const Text(
                      'Also unlock with fingerprint',
                      style: TextStyle(color: Colors.white70, fontSize: 13),
                    ),
                    Switch(
                      value: _useFingerprint,
                      activeThumbColor: AuthBackground.emeraldBright,
                      onChanged: (v) => setState(() => _useFingerprint = v),
                    ),
                  ],
                ),
              ],
              const Spacer(flex: 1),
              if (widget.allowSkip)
                TextButton(
                  onPressed: _saving ? null : _skip,
                  child: const Text(
                    'Skip for now',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Numeric keypad shared by create-PIN and lock screens (dark style).
class PinKeypad extends StatelessWidget {
  const PinKeypad({
    super.key,
    required this.onDigit,
    required this.onBackspace,
    this.leading,
  });

  final ValueChanged<String> onDigit;
  final VoidCallback onBackspace;

  /// Optional bottom-left key (e.g. fingerprint on the lock screen).
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    Widget row(List<String> digits) => Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: digits
          .map((d) => _DigitButton(digit: d, onTap: () => onDigit(d)))
          .toList(),
    );
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 300),
      child: Column(
        children: [
          row(['1', '2', '3']),
          const SizedBox(height: 10),
          row(['4', '5', '6']),
          const SizedBox(height: 10),
          row(['7', '8', '9']),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              SizedBox(width: 66, height: 56, child: leading),
              _DigitButton(digit: '0', onTap: () => onDigit('0')),
              SizedBox(
                width: 66,
                height: 56,
                child: InkWell(
                  onTap: onBackspace,
                  borderRadius: BorderRadius.circular(36),
                  child: const Icon(
                    Icons.backspace_outlined,
                    color: Colors.white70,
                    size: 24,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DigitButton extends StatelessWidget {
  const _DigitButton({required this.digit, required this.onTap});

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
            style: const TextStyle(
              color: Colors.white,
              fontSize: 27,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';

import '../../../data/services/auth_service.dart';
import 'create_pin_screen.dart';

/// Forgot PIN recovery, shared by the lock screen and Settings.
///
/// The old PIN is never needed: the shopkeeper re-confirms the shop
/// account (account password, or the same Google account), then sets a
/// brand-new PIN. Fingerprint alone never resets the PIN. Needs
/// internet for the account check; shop data is untouched either way.
///
/// Returns true when a new PIN was saved.
Future<bool> runForgotPinFlow(BuildContext context) async {
  final service = AuthService.instance;
  if (!service.firebaseReady || !service.isLoggedIn) {
    _showMessage(
      context,
      'PIN reset needs your shop account. Connect to the internet and '
      'log in first — your data stays safe in the cloud.',
    );
    return false;
  }

  bool confirmed = false;
  if (service.hasPasswordProvider) {
    confirmed = await _confirmWithPassword(context, service);
  } else if (service.hasGoogleProvider) {
    try {
      confirmed = await service.reauthenticateWithGoogle();
      if (!confirmed && context.mounted) {
        _showMessage(
          context,
          'Google confirmation was cancelled or a different account '
          'was chosen. Use the same Google account as this shop.',
        );
      }
    } catch (e) {
      if (context.mounted) {
        _showMessage(context, AuthService.friendlyError(e));
      }
    }
  } else {
    _showMessage(
      context,
      'PIN reset needs internet to confirm your account. '
      'Your data stays safe in the cloud.',
    );
    return false;
  }

  if (!confirmed || !context.mounted) return false;
  final created = await Navigator.of(context).push<bool>(
    MaterialPageRoute(
      builder: (_) => const CreatePinScreen(
        title: 'Set a new PIN',
        subtitle: 'Account confirmed. Choose a new 4-digit PIN.',
      ),
    ),
  );
  return created == true;
}

Future<bool> _confirmWithPassword(
  BuildContext context,
  AuthService service,
) async {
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
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () async {
                try {
                  await service.sendPasswordReset(email);
                  if (ctx.mounted) {
                    ScaffoldMessenger.of(ctx).showSnackBar(
                      SnackBar(
                        content: Text(
                          'Password reset link sent to $email. '
                          'Set a new password, then come back here.',
                        ),
                        duration: const Duration(seconds: 6),
                      ),
                    );
                  }
                } catch (e) {
                  if (ctx.mounted) {
                    ScaffoldMessenger.of(ctx).showSnackBar(
                      SnackBar(
                        content: Text(AuthService.friendlyError(e)),
                        duration: const Duration(seconds: 6),
                      ),
                    );
                  }
                }
              },
              child: const Text('Forgot account password too?'),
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
  try {
    await service.reauthenticateWithPassword(passwordCtrl.text);
    return true;
  } catch (e) {
    if (context.mounted) {
      _showMessage(context, AuthService.friendlyError(e));
    }
    return false;
  }
}

void _showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(message), duration: const Duration(seconds: 5)),
  );
}

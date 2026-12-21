import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../../data/services/reset_shop_service.dart';
import '../../../providers/auth_provider.dart';
import '../../navigation/main_shell.dart';
import '../auth/account_session.dart';

/// Danger-zone screen: Reset Shop Data.
///
/// Account, PIN/fingerprint and Gemini API key stay; all shop data
/// (phone + cloud) is deleted. Requires the PIN (when set) and typing
/// RESET. An auto-backup is created before anything is wiped.
class ResetShopScreen extends StatefulWidget {
  const ResetShopScreen({super.key});

  @override
  State<ResetShopScreen> createState() => _ResetShopScreenState();
}

class _ResetShopScreenState extends State<ResetShopScreen> {
  final _pinCtrl = TextEditingController();
  final _resetCtrl = TextEditingController();
  bool _working = false;

  @override
  void dispose() {
    _pinCtrl.dispose();
    _resetCtrl.dispose();
    super.dispose();
  }

  bool get _canReset =>
      !_working &&
      _resetCtrl.text.trim() == 'RESET' &&
      (!context.read<AuthProvider>().pinSet || _pinCtrl.text.length == 4);

  Future<void> _doReset() async {
    final auth = context.read<AuthProvider>();
    if (auth.pinSet) {
      final ok = await AuthRepository().verifyPin(_pinCtrl.text);
      if (!mounted) return;
      if (!ok) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('PIN ghalat hai. Dobara try karen.'),
            backgroundColor: AppColors.alertRed,
          ),
        );
        return;
      }
    }

    setState(() => _working = true);
    try {
      final result = await ResetShopService().resetShopData();
      if (!mounted) return;
      await reloadAllProviders(context);
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.of(
        context,
      ).pushNamedAndRemoveUntil(AppRoutes.mainShell, (route) => false);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Sara data khatam ho gaya. Backup file: '
            '${result.backupFileName} (Backup & Restore mein milegi). '
            'Ab Settings se dukaan ka naam dobara likh dein.',
          ),
          backgroundColor: AppColors.emerald,
          duration: const Duration(seconds: 6),
        ),
      );
    } on ResetShopException catch (e) {
      if (!mounted) return;
      setState(() => _working = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message),
          backgroundColor: AppColors.alertRed,
          duration: const Duration(seconds: 6),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _working = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Reset nahi hua, dobara try karen. ($e)'),
          backgroundColor: AppColors.alertRed,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final pinSet = context.watch<AuthProvider>().pinSet;

    return Scaffold(
      appBar: AppBar(title: const Text('Reset Shop Data')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.alertRedSoft,
              borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
              border: Border.all(color: AppColors.alertRed),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.warning_amber_rounded,
                      color: AppColors.alertRed,
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Sara data khatam ho jayega',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                          color: AppColors.alertRed,
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 10),
                Text(
                  'Ye sab delete ho jayega — is phone se bhi aur cloud '
                  'se bhi, taake doosray phone se wapas na aye:\n'
                  '• Saari sale aur purchase\n'
                  '• Saara stock / product\n'
                  '• Saaray customer aur udhaar\n'
                  '• Saaray supplier aur dena\n'
                  '• Kharcha, cash aur payment\n'
                  '• Dukaan ka naam, logo aur category\n'
                  '• Invoice number wapas shuru se\n\n'
                  'Ye mehfooz rahega:\n'
                  '• Aap ka account / login\n'
                  '• PIN aur fingerprint\n'
                  '• Gemini API key\n\n'
                  'Reset se pehle app khud ek backup bana legi, jo '
                  'Backup & Restore mein milega. Internet lazmi hai.',
                  style: TextStyle(height: 1.45),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          if (pinSet) ...[
            TextField(
              controller: _pinCtrl,
              obscureText: true,
              maxLength: 4,
              keyboardType: TextInputType.number,
              enabled: !_working,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'Apna PIN likhen',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
          ],
          TextField(
            controller: _resetCtrl,
            enabled: !_working,
            textCapitalization: TextCapitalization.characters,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              labelText: 'Tasdeeq ke liye RESET likhen',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            height: 52,
            child: ElevatedButton.icon(
              onPressed: _canReset ? _doReset : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.alertRed,
                foregroundColor: Colors.white,
                disabledBackgroundColor: AppColors.alertRed.withValues(
                  alpha: 0.35,
                ),
              ),
              icon: _working
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.4,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.delete_forever_rounded),
              label: Text(
                _working
                    ? 'Reset ho raha hai... app band na karen'
                    : 'Sara Data Khatam Karen',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
          const SizedBox(height: 10),
          TextButton(
            onPressed: _working ? null : () => Navigator.pop(context),
            child: const Text('Cancel — data mehfooz rakhen'),
          ),
        ],
      ),
    );
  }
}

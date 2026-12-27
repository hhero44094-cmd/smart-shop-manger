import '../auth/account_session.dart';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/security_utils.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/settings_provider.dart';
import '../../../providers/sync_provider.dart';
import '../../navigation/main_shell.dart';
import '../auth/create_pin_screen.dart';
import '../auth/forgot_pin_flow.dart';
import '../../widgets/app_card.dart';
import '../../widgets/app_logo.dart';
import 'ai_settings_section.dart';
import 'reset_shop_screen.dart';
import 'thermal_printer_screen.dart';

class AppSettingsScreen extends StatefulWidget {
  const AppSettingsScreen({super.key});

  @override
  State<AppSettingsScreen> createState() => _AppSettingsScreenState();
}

class _AppSettingsScreenState extends State<AppSettingsScreen> {
  Future<void> _editShopInfo() async {
    final settingsProvider = context.read<SettingsProvider>();
    final s = settingsProvider.settings;

    final shopCtrl = TextEditingController(text: s.shopName);
    final ownerCtrl = TextEditingController(text: s.ownerName);
    final phoneCtrl = TextEditingController(text: s.phone);
    final addrCtrl = TextEditingController(text: s.address);
    final gstCtrl = TextEditingController(text: s.gstNumber);
    String? logoPath = s.logoPath;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          title: const Text('Shop Information'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                GestureDetector(
                  onTap: () async {
                    final picked = await ImagePicker().pickImage(
                      source: ImageSource.gallery,
                      imageQuality: 80,
                    );
                    if (picked != null) {
                      setDlgState(() => logoPath = picked.path);
                    }
                  },
                  child: CircleAvatar(
                    radius: 32,
                    backgroundColor: context.navySurface,
                    backgroundImage:
                        logoPath != null && File(logoPath!).existsSync()
                        ? FileImage(File(logoPath!))
                        : null,
                    child: logoPath == null || !File(logoPath!).existsSync()
                        ? const Icon(
                            Icons.add_a_photo_outlined,
                            color: Colors.white,
                          )
                        : null,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: shopCtrl,
                  decoration: const InputDecoration(labelText: 'Shop Name *'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: ownerCtrl,
                  decoration: const InputDecoration(labelText: 'Owner Name'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'Phone Number'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: addrCtrl,
                  decoration: const InputDecoration(labelText: 'Shop Address'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: gstCtrl,
                  decoration: const InputDecoration(
                    labelText: 'GST / NTN (Optional)',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(minimumSize: const Size(90, 40)),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );

    if (saved == true && shopCtrl.text.trim().isNotEmpty && mounted) {
      await settingsProvider.saveSettings(
        s.copyWith(
          shopName: shopCtrl.text.trim(),
          ownerName: ownerCtrl.text.trim(),
          phone: phoneCtrl.text.trim(),
          address: addrCtrl.text.trim(),
          gstNumber: gstCtrl.text.trim(),
          logoPath: logoPath,
        ),
      );
    }
  }

  Future<void> _openSecurityDialog() async {
    final settingsProvider = context.read<SettingsProvider>();
    final authProvider = context.read<AuthProvider>();

    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final appLockEnabled = context
              .watch<SettingsProvider>()
              .settings
              .appLockEnabled;
          final auth = context.watch<AuthProvider>();

          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SwitchListTile(
                    title: const Text('Enable App Lock'),
                    subtitle: const Text(
                      'Require PIN or fingerprint on launch',
                    ),
                    value: appLockEnabled,
                    onChanged: (v) async {
                      if (v && !authProvider.pinSet) {
                        // No own PIN yet: create one first, then lock.
                        Navigator.pop(ctx);
                        final created = await Navigator.of(context).push<bool>(
                          MaterialPageRoute(
                            builder: (_) => const CreatePinScreen(),
                          ),
                        );
                        if (created == true) {
                          await settingsProvider.toggleAppLock(true);
                        }
                        return;
                      }
                      await settingsProvider.toggleAppLock(v);
                      setSheetState(() {});
                    },
                  ),
                  SwitchListTile(
                    title: const Text('Fingerprint Unlock'),
                    subtitle: Text(
                      auth.biometricAvailable
                          ? 'Use device biometrics'
                          : 'Not available on this device',
                    ),
                    value: auth.isBiometricEnabled,
                    onChanged: auth.biometricAvailable
                        ? (v) async {
                            await authProvider.setBiometricEnabled(v);
                            setSheetState(() {});
                          }
                        : null,
                  ),
                  ListTile(
                    leading: const Icon(Icons.pin_outlined),
                    title: Text(
                      auth.pinSet ? 'Change 4-Digit PIN' : 'Create PIN',
                    ),
                    subtitle: auth.pinSet
                        ? null
                        : const Text('No PIN set yet on this phone'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () async {
                      Navigator.pop(ctx);
                      if (authProvider.pinSet) {
                        _openChangePinDialog();
                      } else {
                        final created = await Navigator.of(context).push<bool>(
                          MaterialPageRoute(
                            builder: (_) => const CreatePinScreen(),
                          ),
                        );
                        if (created == true) {
                          await settingsProvider.toggleAppLock(true);
                        }
                      }
                    },
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _openChangePinDialog() async {
    final currentCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();

    final action = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Change PIN'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: currentCtrl,
              obscureText: true,
              maxLength: 4,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Current PIN'),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => Navigator.pop(ctx, 'forgot'),
                child: const Text('Forgot PIN?'),
              ),
            ),
            TextField(
              controller: newCtrl,
              obscureText: true,
              maxLength: 4,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'New 4-Digit PIN'),
            ),
            TextField(
              controller: confirmCtrl,
              obscureText: true,
              maxLength: 4,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Confirm New PIN'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'cancel'),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(minimumSize: const Size(90, 40)),
            onPressed: () => Navigator.pop(ctx, 'update'),
            child: const Text('Update'),
          ),
        ],
      ),
    );

    if (!mounted) return;
    if (action == 'forgot') {
      // Old PIN forgotten: re-confirm the shop account instead, then
      // set a brand-new PIN. Same flow as the lock screen.
      final reset = await runForgotPinFlow(context);
      if (!mounted || !reset) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('PIN reset successfully!'),
          backgroundColor: AppColors.emerald,
        ),
      );
      return;
    }
    if (action != 'update') return;
    if (!SecurityUtils.isValidPinFormat(newCtrl.text) ||
        newCtrl.text != confirmCtrl.text) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('New PIN must be 4 digits and match confirmation.'),
          backgroundColor: AppColors.alertRed,
        ),
      );
      return;
    }

    final changed = await context.read<AuthProvider>().changePin(
      currentPin: currentCtrl.text,
      newPin: newCtrl.text,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          changed ? 'PIN updated successfully!' : 'Current PIN is incorrect.',
        ),
        backgroundColor: changed ? AppColors.emerald : AppColors.alertRed,
      ),
    );
  }

  Future<void> _editInvoiceSettings() async {
    final provider = context.read<SettingsProvider>();
    final s = provider.settings;

    final invPrefixCtrl = TextEditingController(text: s.invoicePrefix);
    final purPrefixCtrl = TextEditingController(text: s.purchasePrefix);
    final recPrefixCtrl = TextEditingController(text: s.receiptPrefix);
    final footerCtrl = TextEditingController(text: s.invoiceFooter);
    bool showLogo = s.showLogoOnInvoice;
    bool showGst = s.showGstOnInvoice;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          title: const Text('Invoice Settings'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: invPrefixCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Invoice Prefix',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: purPrefixCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Purchase Prefix',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: recPrefixCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Receipt Prefix',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: footerCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Invoice Footer Text',
                  ),
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Show Logo on Invoice'),
                  value: showLogo,
                  onChanged: (v) => setDlgState(() => showLogo = v ?? showLogo),
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Show GST on Invoice'),
                  value: showGst,
                  onChanged: (v) => setDlgState(() => showGst = v ?? showGst),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(minimumSize: const Size(90, 40)),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );

    if (saved == true && mounted) {
      await provider.saveSettings(
        s.copyWith(
          invoicePrefix: invPrefixCtrl.text.trim().isEmpty
              ? 'INV-'
              : invPrefixCtrl.text.trim(),
          purchasePrefix: purPrefixCtrl.text.trim().isEmpty
              ? 'PUR-'
              : purPrefixCtrl.text.trim(),
          receiptPrefix: recPrefixCtrl.text.trim().isEmpty
              ? 'REC-'
              : recPrefixCtrl.text.trim(),
          invoiceFooter: footerCtrl.text.trim(),
          showLogoOnInvoice: showLogo,
          showGstOnInvoice: showGst,
        ),
      );
    }
  }

  Future<void> _selectLanguage() async {
    final provider = context.read<SettingsProvider>();
    final chosen = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Select Language'),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, 'en'),
            child: const Text('English (Primary)'),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, 'ur'),
            child: const Text('اردو (Urdu)'),
          ),
        ],
      ),
    );
    if (chosen != null) {
      await provider.setLanguage(chosen);
    }
  }

  Future<void> _selectDateFormat() async {
    final provider = context.read<SettingsProvider>();
    final chosen = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Select Date Format'),
        children: AppConstants.dateFormats
            .map(
              (fmt) => SimpleDialogOption(
                onPressed: () => Navigator.pop(ctx, fmt),
                child: Text(fmt),
              ),
            )
            .toList(),
      ),
    );
    if (chosen != null) {
      await provider.saveSettings(
        provider.settings.copyWith(dateFormat: chosen),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final settingsProvider = context.watch<SettingsProvider>();
    final settings = settingsProvider.settings;

    return Scaffold(
      appBar: AppBar(title: const Text('App Settings')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          // Top Shop Navy Card
          InkWell(
            onTap: _editShopInfo,
            borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: context.navySurface,
                borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
              ),
              child: Row(
                children: [
                  if (settings.logoPath != null &&
                      File(settings.logoPath!).existsSync())
                    CircleAvatar(
                      radius: 26,
                      backgroundColor: AppColors.emerald,
                      backgroundImage: FileImage(File(settings.logoPath!)),
                    )
                  else
                    const AppLogo(size: 52),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          settings.shopName,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (settings.address.isNotEmpty)
                          Text(
                            settings.address,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                            ),
                          ),
                        if (settings.phone.isNotEmpty)
                          Text(
                            settings.phone,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right, color: Colors.white70),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          const _AccountSyncCard(),
          const SizedBox(height: 14),

          const AiSettingsSection(),
          const SizedBox(height: 14),

          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                _SettingsTile(
                  icon: Icons.storefront_outlined,
                  title: 'Shop Information',
                  subtitle: 'Name, logo, address, contact, GST',
                  onTap: _editShopInfo,
                ),
                const Divider(height: 1),
                _SettingsTile(
                  icon: Icons.lock_outline_rounded,
                  title: 'App Lock & PIN',
                  subtitle: 'Fingerprint & secure PIN',
                  onTap: _openSecurityDialog,
                ),
                const Divider(height: 1),
                _SettingsTile(
                  icon: Icons.category_outlined,
                  title: 'Categories',
                  subtitle: 'Product & expense categories',
                  onTap: () =>
                      Navigator.pushNamed(context, AppRoutes.categories),
                ),
                const Divider(height: 1),
                _SettingsTile(
                  icon: Icons.payments_outlined,
                  title: 'Currency',
                  subtitle:
                      '${settings.currencyCode} (${settings.currencySymbol})',
                  trailingText:
                      '${settings.currencyCode} (${settings.currencySymbol})',
                  onTap: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Currency is configured for PKR (Rs).'),
                      ),
                    );
                  },
                ),
                const Divider(height: 1),
                _SettingsTile(
                  icon: Icons.language_rounded,
                  title: 'Language',
                  subtitle: 'English / اردو',
                  trailingText: settings.languageCode == 'ur'
                      ? 'اردو'
                      : 'English',
                  onTap: _selectLanguage,
                ),
                const Divider(height: 1),
                _SettingsTile(
                  icon: Icons.calendar_today_outlined,
                  title: 'Date Format',
                  subtitle: settings.dateFormat,
                  onTap: _selectDateFormat,
                ),
                const Divider(height: 1),
                _SettingsTile(
                  icon: Icons.receipt_long_outlined,
                  title: 'Invoice Settings',
                  subtitle: 'Prefix, footer text, logo & GST display',
                  onTap: _editInvoiceSettings,
                ),
                const Divider(height: 1),
                _SettingsTile(
                  icon: Icons.print_outlined,
                  title: 'Thermal Printer',
                  subtitle: 'Bluetooth parchi printer connect karen',
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const ThermalPrinterScreen(),
                    ),
                  ),
                ),
                const Divider(height: 1),
                _SettingsTile(
                  icon: Icons.backup_outlined,
                  title: 'Backup & Restore',
                  subtitle: 'Create & restore local backup',
                  onTap: () =>
                      Navigator.pushNamed(context, AppRoutes.backupRestore),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                SwitchListTile(
                  secondary: const Icon(
                    Icons.notifications_none_rounded,
                    color: AppColors.emerald,
                  ),
                  title: const Text('Notifications'),
                  subtitle: const Text('Low stock & sale alerts'),
                  value: settings.notificationsEnabled,
                  onChanged: (v) => settingsProvider.toggleNotifications(v),
                ),
                const Divider(height: 1),
                SwitchListTile(
                  secondary: Icon(
                    Icons.dark_mode_outlined,
                    color: context.primaryText,
                  ),
                  title: const Text('Dark Mode'),
                  subtitle: const Text('Easy on eyes at night'),
                  value: settings.themeMode == 'dark',
                  onChanged: (v) => settingsProvider.toggleDarkMode(v),
                ),
                const Divider(height: 1),
                _SettingsTile(
                  icon: Icons.info_outline_rounded,
                  title: 'About App',
                  subtitle:
                      'Version ${AppConstants.appVersion} • 100% Offline SQLite',
                  onTap: () {
                    showAboutDialog(
                      context: context,
                      applicationName: AppConstants.appName,
                      applicationVersion: AppConstants.appVersion,
                      applicationIcon: const AppLogo(size: 56),
                      children: const [
                        Text(
                          'Offline-first accounting, POS, inventory, and Udhaar ledger app for retail stores. All data stays safely on your Android device.',
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),

          // Danger zone: reset all shop data (account/PIN/key stay).
          AppCard(
            padding: EdgeInsets.zero,
            child: ListTile(
              leading: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: context.softRed,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.delete_forever_rounded,
                  color: AppColors.alertRed,
                  size: 19,
                ),
              ),
              title: const Text(
                'Reset Shop Data',
                style: TextStyle(
                  color: AppColors.alertRed,
                  fontWeight: FontWeight.w700,
                ),
              ),
              subtitle: const Text(
                'Sara data khatam karen — account, PIN aur API key '
                'mehfooz rahen ge',
              ),
              trailing: const Icon(
                Icons.chevron_right_rounded,
                color: AppColors.alertRed,
              ),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const ResetShopScreen()),
              ),
            ),
          ),
          const SizedBox(height: 22),

          Center(
            child: Column(
              children: [
                const AppLogo(size: 48),
                const SizedBox(height: 8),
                Text(
                  'SMART SHOP MANAGER',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                    color: context.primaryText,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Version ${AppConstants.appVersion} • Made for Retail',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsTile extends StatelessWidget {
  const _SettingsTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.trailingText,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final String? trailingText;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: context.softEmerald,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: AppColors.emerald, size: 19),
      ),
      title: Text(title, style: Theme.of(context).textTheme.titleSmall),
      subtitle: Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (trailingText != null)
            Text(trailingText!, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(width: 4),
          Icon(Icons.chevron_right_rounded, color: context.mutedText),
        ],
      ),
      onTap: onTap,
    );
  }
}

/// Cloud account + sync status card (email, last sync, Sync now, logout).
class _AccountSyncCard extends StatelessWidget {
  const _AccountSyncCard();

  String _lastSyncText(DateTime? lastSyncAt) {
    if (lastSyncAt == null) return 'Not synced yet';
    final now = DateTime.now();
    final diff = now.difference(lastSyncAt);
    if (diff.inSeconds < 60) return 'Synced just now';
    if (diff.inMinutes < 60) return 'Synced ${diff.inMinutes} min ago';
    if (diff.inHours < 24) return 'Synced ${diff.inHours} h ago';
    return 'Synced ${lastSyncAt.day}/${lastSyncAt.month}/${lastSyncAt.year}';
  }

  Future<void> _confirmLogout(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Log out?'),
        content: const Text(
          'You will be logged out of your cloud account and syncing will '
          'stop. Your shop data stays saved on this phone under your '
          'account — nothing is deleted, and another account logging in '
          'will only see its own shop.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.alertRed,
              foregroundColor: Colors.white,
            ),
            child: const Text('Log out'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    // Closes this account's DB file and clears all in-memory state so
    // the next account on this phone starts from its own data only.
    await logoutAccount(context);
  }

  @override
  Widget build(BuildContext context) {
    final sync = context.watch<SyncProvider>();
    final status = sync.status;

    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: context.softEmerald,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.cloud_done_outlined,
                  color: AppColors.emerald,
                  size: 19,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Cloud Account & Sync',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    Text(
                      !sync.firebaseReady
                          ? 'Cloud unavailable — app is working offline'
                          : sync.isLoggedIn
                          ? (sync.accountEmail ?? 'Logged in')
                          : 'Not logged in',
                      style: Theme.of(context).textTheme.bodySmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (sync.firebaseReady && sync.isLoggedIn) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Icon(
                  status.syncing
                      ? Icons.sync_rounded
                      : status.error != null
                      ? Icons.cloud_off_outlined
                      : Icons.check_circle_outline_rounded,
                  size: 16,
                  color: status.error != null
                      ? AppColors.alertRed
                      : AppColors.emerald,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    status.syncing
                        ? 'Syncing...'
                        : '${_lastSyncText(status.lastSyncAt)}'
                              '${status.pendingCount > 0 ? ' • ${status.pendingCount} change(s) waiting' : ''}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ],
            ),
            if (status.error != null) ...[
              const SizedBox(height: 6),
              Text(
                status.error!,
                style: const TextStyle(color: AppColors.alertRed, fontSize: 12),
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: status.syncing ? null : sync.syncNow,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.emerald,
                      foregroundColor: Colors.white,
                    ),
                    icon: status.syncing
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.sync_rounded, size: 18),
                    label: const Text('Sync now'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _confirmLogout(context),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.alertRed,
                      side: const BorderSide(color: AppColors.alertRed),
                    ),
                    icon: const Icon(Icons.logout_rounded, size: 18),
                    label: const Text('Log out'),
                  ),
                ),
              ],
            ),
          ] else if (sync.firebaseReady && !sync.isLoggedIn) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () =>
                    Navigator.of(context).pushNamed(AppRoutes.login),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.emerald,
                  foregroundColor: Colors.white,
                ),
                icon: const Icon(Icons.login_rounded, size: 18),
                label: const Text('Log in to sync'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

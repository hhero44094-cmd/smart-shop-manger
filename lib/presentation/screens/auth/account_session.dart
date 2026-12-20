import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/database/database_helper.dart';
import '../../../data/repositories/backup_repository.dart';
import '../../../data/services/auth_service.dart';
import '../../../data/services/sync_service.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/cash_provider.dart';
import '../../../providers/customer_provider.dart';
import '../../../providers/dashboard_provider.dart';
import '../../../providers/expense_provider.dart';
import '../../../providers/product_provider.dart';
import '../../../providers/purchase_provider.dart';
import '../../../providers/report_provider.dart';
import '../../../providers/sale_provider.dart';
import '../../../providers/settings_provider.dart';
import '../../../providers/supplier_provider.dart';
import '../../navigation/main_shell.dart';
import '../../widgets/app_logo.dart';
import '../../widgets/auth_background.dart';
import 'create_pin_screen.dart';

/// Reloads every provider from the currently open account database.
/// Used after login/account switch and whenever a sync pull applies
/// remote changes, so screens never show stale or previous-account data.
Future<void> reloadAllProviders(BuildContext context) async {
  await Future.wait([
    context.read<SettingsProvider>().loadSettings(),
    context.read<AuthProvider>().initialize(),
    context.read<DashboardProvider>().loadDashboard(),
    context.read<ProductProvider>().loadInventory(),
    context.read<CustomerProvider>().loadCustomers(),
    context.read<SupplierProvider>().loadSuppliers(),
    context.read<SaleProvider>().loadSales(),
    context.read<PurchaseProvider>().loadPurchases(),
    context.read<CashProvider>().loadCash(),
    context.read<ExpenseProvider>().loadExpenses(),
  ]);
  context.read<ReportProvider>().reset();
  await SyncService.instance.refreshPendingCount();
}

/// Clears every provider so nothing from the previous account can show
/// on the login screen or leak into the next account.
void resetAllProviders(BuildContext context) {
  context.read<AuthProvider>().reset();
  context.read<SettingsProvider>().reset();
  context.read<DashboardProvider>().reset();
  context.read<ProductProvider>().reset();
  context.read<CustomerProvider>().reset();
  context.read<SupplierProvider>().reset();
  context.read<SaleProvider>().reset();
  context.read<PurchaseProvider>().reset();
  context.read<CashProvider>().reset();
  context.read<ExpenseProvider>().reset();
  context.read<ReportProvider>().reset();
}

/// Full logout: end the cloud session, close this account's database
/// file (it stays on the phone for its next login) and clear all
/// in-memory state before returning to the login screen.
Future<void> logoutAccount(BuildContext context) async {
  SyncService.instance.invalidateForAccountSwitch();
  await AuthService.instance.signOut();
  await DatabaseHelper.instance.closeForLogout();
  if (!context.mounted) return;
  resetAllProviders(context);
  Navigator.of(
    context,
  ).pushNamedAndRemoveUntil(AppRoutes.login, (route) => false);
}

/// Quick reachability probe so a first login with no internet opens
/// immediately instead of waiting on Firestore network timeouts.
/// DNS failure/timeout = treat as offline; the background sync will
/// retry on its own when connectivity returns.
Future<bool> _isOnline() async {
  try {
    final result = await InternetAddress.lookup(
      'firestore.googleapis.com',
    ).timeout(const Duration(milliseconds: 1500));
    return result.isNotEmpty && result.first.rawAddress.isNotEmpty;
  } catch (_) {
    return false;
  }
}

/// Opens the logged-in account's own database and enters the app,
/// then runs the PIN flow. This is the single entry path used by
/// splash (already logged in) and by the login screen (just logged
/// in), which fixes both "previous account's data shows" and "data
/// appears only after restarting the app".
///
/// Entry speed (v1.5): if this account already has local shop data,
/// the app opens IMMEDIATELY and sync runs in the background (the
/// dataRevision listener refreshes screens when changes arrive).
/// The loading screen is only for an account's first login on this
/// phone, capped at 8s, and skipped entirely when offline.
Future<void> goToAppAfterLogin(BuildContext context) async {
  final user = AuthService.instance.currentUser;
  if (user == null) {
    Navigator.of(context).pushReplacementNamed(AppRoutes.login);
    return;
  }

  try {
    if (DatabaseHelper.instance.activeAccountUid != user.uid) {
      // Switching accounts: drop every trace of the previous one first.
      SyncService.instance.invalidateForAccountSwitch();
      resetAllProviders(context);
    }
    await DatabaseHelper.instance.openForAccount(user.uid);

    final hasLocalData = await SyncService.instance.hasLocalShopData();
    if (!hasLocalData && context.mounted && await _isOnline()) {
      // First login on this phone: download the cloud shop before
      // entering, but never wait more than 8 seconds. Only the pull
      // blocks; the push runs in background after entering. If the
      // cap hits, the pull keeps running and dataRevision refreshes
      // the screens when the data lands.
      if (!context.mounted) return;
      final navigator = Navigator.of(context);
      unawaited(
        navigator.push(
          MaterialPageRoute<void>(
            fullscreenDialog: true,
            builder: (_) => const ShopDataLoadingScreen(),
          ),
        ),
      );
      try {
        await SyncService.instance
            .syncNow(pullOnly: true)
            .timeout(const Duration(seconds: 8), onTimeout: () {});
      } finally {
        if (navigator.canPop()) navigator.pop();
      }
    }
    if (context.mounted) await reloadAllProviders(context);
    // Sync (and daily auto-backup check) silently in background.
    // Returning users reach here without any loading wait; pulled
    // changes refresh open screens via dataRevision.
    unawaited(SyncService.instance.syncNow());
    unawaited(() async {
      try {
        await BackupRepository().checkAndRunAutoBackup();
      } catch (_) {}
    }());
  } catch (_) {
    // Never lock the shopkeeper out: local data (if any) still opens,
    // sync status in Settings explains any cloud problem.
    try {
      if (context.mounted) await reloadAllProviders(context);
    } catch (_) {}
  }
  if (!context.mounted) return;

  final auth = context.read<AuthProvider>();
  final settingsProvider = context.read<SettingsProvider>();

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

/// "Loading your shop data..." screen shown during first sync after
/// login — same navy/emerald design and logo as splash/login.
class ShopDataLoadingScreen extends StatelessWidget {
  const ShopDataLoadingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Scaffold(
        body: AuthBackground(
          child: Column(
            children: [
              const Spacer(flex: 3),
              const AppLogo(size: 96, glow: true),
              const SizedBox(height: 26),
              const Text(
                'Loading your shop data...',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 40),
                child: Text(
                  'Downloading your shop from your account. '
                  'This only takes a moment.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Color(0xFFC7D2E8),
                    fontSize: 13.5,
                    height: 1.45,
                  ),
                ),
              ),
              const SizedBox(height: 34),
              const SizedBox(
                width: 34,
                height: 34,
                child: CircularProgressIndicator(
                  strokeWidth: 3.2,
                  color: AppColors.emerald,
                ),
              ),
              const Spacer(flex: 3),
            ],
          ),
        ),
      ),
    );
  }
}

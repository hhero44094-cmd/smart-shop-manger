import 'package:sqflite/sqflite.dart';

import 'sync_tables.dart';

/// Local half of "Reset Shop Data": wipe every shop table and put
/// shop_settings back to factory defaults, inside one transaction.
///
/// Shared by the reset flow on the phone that starts the reset and by
/// the sync engine on other phones when they pull the reset marker,
/// so every device ends in exactly the same fresh state.
///
/// Kept untouched: `users` (PIN + fingerprint), `backup_history`, and
/// device-local `sync_meta` keys (account uid, device id, PIN state,
/// Gemini API key). Categories are NOT re-seeded: FJ asked for them
/// gone too, and the add-product / add-expense flows both handle an
/// empty category list with their own "Add Category" entry.
class ShopWipe {
  ShopWipe._();

  /// Tables wiped, children before parents so foreign keys never block.
  static final List<String> wipeTables = SyncTables.applyOrder.reversed
      .where((t) => t != 'shop_settings')
      .toList();

  /// Factory-default shop_settings row (same values as the seed in
  /// DatabaseHelper), except app-lock keeps this phone's own choice:
  /// resetting shop data must not silently unlock the app.
  static Map<String, Object?> defaultSettings({
    required bool appLockEnabled,
    required String nowIso,
  }) {
    return {
      'id': 1,
      'shop_name': 'My General Store',
      'owner_name': '',
      'phone': '',
      'address': '',
      'gst_number': '',
      'logo_path': null,
      'currency_code': 'PKR',
      'currency_symbol': 'Rs',
      'language_code': 'en',
      'date_format': 'dd MMM yyyy',
      'theme_mode': 'light',
      'invoice_prefix': 'INV-',
      'next_invoice_number': 1001,
      'purchase_prefix': 'PUR-',
      'next_purchase_number': 1001,
      'receipt_prefix': 'REC-',
      'next_receipt_number': 101,
      'sale_return_prefix': 'SR-',
      'next_sale_return_number': 101,
      'purchase_return_prefix': 'PR-',
      'next_purchase_return_number': 101,
      'invoice_footer': 'Thank you for your purchase!',
      'show_logo_on_invoice': 1,
      'show_gst_on_invoice': 1,
      'app_lock_enabled': appLockEnabled ? 1 : 0,
      'notifications_enabled': 1,
      'auto_backup_enabled': 0,
      'updated_at': nowIso,
    };
  }

  /// Cloud form of the default settings (no local id), for the reset
  /// flow to publish so other phones also drop the old shop name/logo.
  static Map<String, Object?> defaultSettingsCloud({
    required bool appLockEnabled,
    required String nowIso,
  }) {
    return defaultSettings(appLockEnabled: appLockEnabled, nowIso: nowIso)
      ..remove('id');
  }

  /// Wipes shop data inside [txn]. Caller owns the transaction and any
  /// sync_meta timestamp bookkeeping. Change-capture triggers are
  /// silenced so the wipe does not queue thousands of delete entries;
  /// the cloud side is handled by tombstones + the reset marker.
  static Future<void> wipeShopData(DatabaseExecutor txn) async {
    await txn.insert('sync_meta', {
      'key': 'applying_remote',
      'value': '1',
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    try {
      final existing = await txn.query(
        'shop_settings',
        columns: ['app_lock_enabled'],
        where: 'id = 1',
        limit: 1,
      );
      final appLockEnabled =
          existing.isEmpty ||
          ((existing.first['app_lock_enabled'] as num?)?.toInt() ?? 1) == 1;

      for (final table in wipeTables) {
        await txn.delete(table);
      }
      // Restart AUTOINCREMENT counters so ids/invoice flow start fresh.
      final placeholders = List.filled(wipeTables.length + 1, '?').join(',');
      await txn.rawDelete(
        'DELETE FROM sqlite_sequence WHERE name IN ($placeholders)',
        [...wipeTables, 'sync_queue'],
      );
      await txn.delete('sync_queue');
      await txn.delete('sync_map');

      final defaults = defaultSettings(
        appLockEnabled: appLockEnabled,
        nowIso: DateTime.now().toIso8601String(),
      );
      if (existing.isEmpty) {
        await txn.insert('shop_settings', defaults);
      } else {
        await txn.update('shop_settings', defaults, where: 'id = 1');
      }
    } finally {
      await txn.insert('sync_meta', {
        'key': 'applying_remote',
        'value': '0',
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    }
  }
}

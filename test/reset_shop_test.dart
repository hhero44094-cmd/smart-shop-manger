import 'package:flutter_test/flutter_test.dart';
import 'package:smart_shop_manager/data/services/shop_wipe.dart';
import 'package:smart_shop_manager/data/services/sync_service.dart';
import 'package:smart_shop_manager/data/services/sync_tables.dart';

void main() {
  group('ShopWipe tables', () {
    test('wipes every syncable table except shop_settings', () {
      final expected = SyncTables.syncable.toSet()..remove('shop_settings');
      expect(ShopWipe.wipeTables.toSet(), expected);
      expect(ShopWipe.wipeTables, isNot(contains('users')));
      expect(ShopWipe.wipeTables, isNot(contains('backup_history')));
    });

    test('children are wiped before their parents (FK-safe)', () {
      int at(String t) => ShopWipe.wipeTables.indexOf(t);
      expect(at('sale_items'), lessThan(at('sales')));
      expect(at('sale_items'), lessThan(at('products')));
      expect(at('purchase_items'), lessThan(at('purchases')));
      expect(at('purchases'), lessThan(at('suppliers')));
      expect(at('expenses'), lessThan(at('expense_categories')));
      expect(at('products'), lessThan(at('categories')));
      expect(at('sale_return_items'), lessThan(at('sale_returns')));
      expect(at('purchase_return_items'), lessThan(at('purchase_returns')));
    });
  });

  group('default settings after reset', () {
    final defaults = ShopWipe.defaultSettings(
      appLockEnabled: true,
      nowIso: '2026-12-21T15:43:00.000',
    );

    test('shop identity and counters are factory-fresh', () {
      expect(defaults['shop_name'], 'My General Store');
      expect(defaults['owner_name'], '');
      expect(defaults['phone'], '');
      expect(defaults['address'], '');
      expect(defaults['logo_path'], isNull);
      expect(defaults['next_invoice_number'], 1001);
      expect(defaults['next_purchase_number'], 1001);
      expect(defaults['next_receipt_number'], 101);
      expect(defaults['next_sale_return_number'], 101);
      expect(defaults['next_purchase_return_number'], 101);
    });

    test('app lock choice is preserved, never silently unlocked', () {
      expect(defaults['app_lock_enabled'], 1);
      final unlocked = ShopWipe.defaultSettings(
        appLockEnabled: false,
        nowIso: '2026-12-21T15:43:00.000',
      );
      expect(unlocked['app_lock_enabled'], 0);
    });

    test('cloud form carries no local id', () {
      final cloud = ShopWipe.defaultSettingsCloud(
        appLockEnabled: true,
        nowIso: '2026-12-21T15:43:00.000',
      );
      expect(cloud.containsKey('id'), isFalse);
      expect(cloud['shop_name'], 'My General Store');
    });
  });

  group('reset marker', () {
    test('marker doc id matches the pseudo-table convention', () {
      expect(SyncService.resetMarkerTable, 'shop_reset');
      expect(
        SyncService.resetMarkerDocId,
        '${SyncService.resetMarkerTable}__marker',
      );
      // The marker must never be treated as a local syncable table.
      expect(SyncTables.syncable, isNot(contains('shop_reset')));
    });
  });
}

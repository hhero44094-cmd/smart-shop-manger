import 'package:sqflite/sqflite.dart';
import '../database/database_helper.dart';
import '../models/shop_settings_model.dart';

class SettingsRepository {
  SettingsRepository({DatabaseHelper? dbHelper})
    : _dbHelper = dbHelper ?? DatabaseHelper.instance;
  final DatabaseHelper _dbHelper;

  Future<ShopSettingsModel> getSettings({DatabaseExecutor? executor}) async {
    final db = executor ?? await _dbHelper.database;
    final rows = await db.query('shop_settings', where: 'id = 1', limit: 1);
    if (rows.isEmpty) {
      final fallback = ShopSettingsModel(
        shopName: 'My General Store',
        updatedAt: DateTime.now().toIso8601String(),
      );
      await db.insert('shop_settings', fallback.toMap());
      return fallback;
    }
    return ShopSettingsModel.fromMap(rows.first);
  }

  Future<ShopSettingsModel> updateSettings(ShopSettingsModel settings) async {
    final db = await _dbHelper.database;
    final updated = settings.copyWith(
      id: 1,
      updatedAt: DateTime.now().toIso8601String(),
    );
    await db.update('shop_settings', updated.toMap(), where: 'id = 1');
    return updated;
  }

  Future<String> generateNextInvoiceNumber({Transaction? txn}) => _gen(
    txn,
    'invoice_prefix',
    'next_invoice_number',
    'sales',
    'invoice_number',
  );
  Future<String> generateNextPurchaseNumber({Transaction? txn}) => _gen(
    txn,
    'purchase_prefix',
    'next_purchase_number',
    'purchases',
    'purchase_number',
  );
  Future<String> generateNextSaleReturnNumber({Transaction? txn}) => _gen(
    txn,
    'sale_return_prefix',
    'next_sale_return_number',
    'sale_returns',
    'return_number',
  );
  Future<String> generateNextPurchaseReturnNumber({Transaction? txn}) => _gen(
    txn,
    'purchase_return_prefix',
    'next_purchase_return_number',
    'purchase_returns',
    'return_number',
  );

  Future<String> generateNextReceiptNumber({Transaction? txn}) async {
    Future<String> run(Transaction t) async {
      final rows = await t.query(
        'shop_settings',
        columns: ['receipt_prefix', 'next_receipt_number'],
        where: 'id = 1',
        limit: 1,
      );
      final prefix = (rows.first['receipt_prefix'] as String?) ?? 'REC-';
      var next = (rows.first['next_receipt_number'] as int?) ?? 101;
      while (true) {
        final candidate = '$prefix$next';
        final c1 =
            Sqflite.firstIntValue(
              await t.rawQuery(
                'SELECT COUNT(*) FROM customer_payments WHERE receipt_number = ?',
                [candidate],
              ),
            ) ??
            0;
        final c2 =
            Sqflite.firstIntValue(
              await t.rawQuery(
                'SELECT COUNT(*) FROM supplier_payments WHERE receipt_number = ?',
                [candidate],
              ),
            ) ??
            0;
        if (c1 == 0 && c2 == 0) {
          await t.update('shop_settings', {
            'next_receipt_number': next + 1,
            'updated_at': DateTime.now().toIso8601String(),
          }, where: 'id = 1');
          return candidate;
        }
        next++;
      }
    }

    if (txn != null) return run(txn);
    final db = await _dbHelper.database;
    return db.transaction(run);
  }

  Future<String> _gen(
    Transaction? txn,
    String prefixCol,
    String numCol,
    String table,
    String uniqueCol,
  ) async {
    Future<String> run(Transaction t) async {
      final rows = await t.query(
        'shop_settings',
        columns: [prefixCol, numCol],
        where: 'id = 1',
        limit: 1,
      );
      final prefix = (rows.first[prefixCol] as String?) ?? 'DOC-';
      var next = (rows.first[numCol] as int?) ?? 1001;
      while (true) {
        final candidate = '$prefix$next';
        final count =
            Sqflite.firstIntValue(
              await t.rawQuery(
                'SELECT COUNT(*) FROM $table WHERE $uniqueCol = ?',
                [candidate],
              ),
            ) ??
            0;
        if (count == 0) {
          await t.update('shop_settings', {
            numCol: next + 1,
            'updated_at': DateTime.now().toIso8601String(),
          }, where: 'id = 1');
          return candidate;
        }
        next++;
      }
    }

    if (txn != null) return run(txn);
    final db = await _dbHelper.database;
    return db.transaction(run);
  }
}

/// Shared constants for the generic row-sync engine.
///
/// Local SQLite stays the source of truth. Every syncable table's rows are
/// mirrored to Firestore as documents under `users/{uid}/rows`, with local
/// integer ids translated to stable cloud ids (see sync_service.dart).
class SyncTables {
  SyncTables._();

  /// Tables mirrored to the cloud. `users` (local PIN) and `backup_history`
  /// are device-local and intentionally excluded.
  static const List<String> syncable = [
    'categories',
    'products',
    'customers',
    'suppliers',
    'sales',
    'sale_items',
    'purchases',
    'purchase_items',
    'customer_payments',
    'supplier_payments',
    'expense_categories',
    'expenses',
    'cash_transactions',
    'stock_movements',
    'sale_returns',
    'sale_return_items',
    'purchase_returns',
    'purchase_return_items',
    'cash_closings',
    'shop_settings',
  ];

  /// Foreign-key columns per table: column name -> referenced table.
  /// Values in these columns are translated local id <-> cloud id in transit.
  ///
  /// Note: `cash_transactions.reference_id` and
  /// `stock_movements.reference_id` are polymorphic (they point at different
  /// tables depending on source_type / reference_type), so they are synced
  /// as-is. On another device the number may not point at the same row; the
  /// human-readable reference_number / title still travel with the row.
  static const Map<String, Map<String, String>> foreignKeys = {
    'products': {'category_id': 'categories'},
    'sales': {'customer_id': 'customers'},
    'sale_items': {'sale_id': 'sales', 'product_id': 'products'},
    'purchases': {'supplier_id': 'suppliers'},
    'purchase_items': {'purchase_id': 'purchases', 'product_id': 'products'},
    'customer_payments': {'customer_id': 'customers', 'sale_id': 'sales'},
    'supplier_payments': {
      'supplier_id': 'suppliers',
      'purchase_id': 'purchases',
    },
    'expenses': {'expense_category_id': 'expense_categories'},
    'stock_movements': {'product_id': 'products'},
    'sale_returns': {'sale_id': 'sales', 'customer_id': 'customers'},
    'sale_return_items': {
      'sale_return_id': 'sale_returns',
      'sale_item_id': 'sale_items',
      'product_id': 'products',
    },
    'purchase_returns': {
      'purchase_id': 'purchases',
      'supplier_id': 'suppliers',
    },
    'purchase_return_items': {
      'purchase_return_id': 'purchase_returns',
      'purchase_item_id': 'purchase_items',
      'product_id': 'products',
    },
  };

  /// FK-safe order for applying pulled rows (parents before children).
  static const List<String> applyOrder = [
    'categories',
    'expense_categories',
    'customers',
    'suppliers',
    'products',
    'sales',
    'purchases',
    'sale_items',
    'purchase_items',
    'customer_payments',
    'supplier_payments',
    'expenses',
    'cash_transactions',
    'stock_movements',
    'sale_returns',
    'purchase_returns',
    'sale_return_items',
    'purchase_return_items',
    'cash_closings',
    'shop_settings',
  ];

  /// Columns with a UNIQUE constraint, used to adopt an existing local row
  /// instead of failing when a pulled row collides with it (for example the
  /// seeded categories present on every fresh install).
  static const Map<String, String> uniqueColumns = {
    'categories': 'name',
    'expense_categories': 'name',
    'products': 'sku',
    'sales': 'invoice_number',
    'purchases': 'purchase_number',
    'customer_payments': 'receipt_number',
    'supplier_payments': 'receipt_number',
    'sale_returns': 'return_number',
    'purchase_returns': 'return_number',
    'cash_closings': 'closing_date',
  };

  /// Seeded category names (must match DatabaseHelper._seedInitialData).
  /// These get deterministic cloud ids so every device maps its local seed
  /// row to the same cloud document instead of creating duplicates.
  static const Set<String> seedCategoryNames = {
    'Grocery',
    'Beverages',
    'Household',
    'Snacks',
    'General',
  };

  static const Set<String> seedExpenseCategoryNames = {
    'Rent',
    'Electricity',
    'Gas',
    'Internet',
    'Salary',
    'Transport',
    'Maintenance',
    'Food',
    'Other',
  };

  /// Deterministic cloud id for seeded / singleton rows, or null when the
  /// row should get a random uuid.
  static String? deterministicCloudId(String table, Map<String, Object?> row) {
    if (table == 'shop_settings') return 'shop_settings';
    final name = row['name'];
    if (name is String) {
      if (table == 'categories' && seedCategoryNames.contains(name)) {
        return 'seed-cat-$name';
      }
      if (table == 'expense_categories' &&
          seedExpenseCategoryNames.contains(name)) {
        return 'seed-exp-$name';
      }
    }
    return null;
  }
}

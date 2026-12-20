import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../services/sync_tables.dart';

/// Per-account SQLite databases (v1.4).
///
/// Every Firebase account gets its OWN database file
/// (`smart_shop_<uid>.db`), so logging out and into another account on
/// the same phone shows that account's shop — never the previous one.
/// PIN state, sync queue and sync metadata live inside each account's
/// file, so they are per-account automatically.
///
/// The pre-v1.4 single file (`smart_shop_manager.db`) is migrated on
/// first use: it is renamed to the file of the account recorded in its
/// `sync_meta.account_uid` (or to the first account that logs in when
/// no account was ever bound), so no shop data is lost.
class DatabaseHelper {
  DatabaseHelper._internal();
  static final DatabaseHelper instance = DatabaseHelper._internal();

  static const String _legacyDatabaseName = 'smart_shop_manager.db';
  static const String _localDatabaseName = 'smart_shop_local.db';
  static const int _databaseVersion = 3;

  static Database? _database;

  /// Firebase uid whose database is currently open, the sentinel
  /// [_localKey] for the no-Firebase offline fallback, or null when no
  /// account database is open (logged out / login screen).
  String? _activeKey;
  String? get activeAccountUid =>
      (_activeKey == null || _activeKey == _localKey) ? null : _activeKey;
  bool get hasOpenDatabase => _database != null && _database!.isOpen;
  static const String _localKey = '__local__';

  static String _fileNameFor(String uid) =>
      'smart_shop_${uid.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_')}.db';

  /// The currently open account database. Throws when no account is
  /// active — callers must go through login/session setup first, which
  /// is what guarantees one account never sees another's data.
  Future<Database> get database async {
    if (_database != null && _database!.isOpen) {
      return _database!;
    }
    if (_activeKey == null) {
      throw StateError('No account database is open. Log in first.');
    }
    _database = await _initDatabase();
    return _database!;
  }

  Future<String> getDatabasePath() async {
    final dbDir = await getDatabasesPath();
    final key = _activeKey;
    if (key == null) return join(dbDir, _legacyDatabaseName);
    if (key == _localKey) {
      // Offline fallback may be running on the legacy file itself.
      final legacy = File(join(dbDir, _legacyDatabaseName));
      if (await legacy.exists()) return legacy.path;
      return join(dbDir, _localDatabaseName);
    }
    return join(dbDir, _fileNameFor(key));
  }

  /// Opens (creating/migrating if needed) the database for [uid] and
  /// makes it the active one. Safe to call when already open for [uid].
  Future<Database> openForAccount(String uid) async {
    if (_activeKey == uid && hasOpenDatabase) return _database!;
    await closeDatabase();
    _activeKey = null;
    await _migrateLegacyDatabase(uid);
    _activeKey = uid;
    final db = await database;
    // Record ownership inside the file (also what legacy migration
    // reads). Each account file only ever syncs to its own account.
    await db.insert('sync_meta', {
      'key': 'account_uid',
      'value': uid,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    return db;
  }

  /// Offline fallback used only when Firebase itself failed to
  /// initialise: keeps the shopkeeper in their existing local data
  /// (legacy file if present, else a dedicated local file) instead of
  /// locking them out.
  Future<Database> openLocalFallback() async {
    if (_activeKey == _localKey && hasOpenDatabase) return _database!;
    await closeDatabase();
    _activeKey = _localKey;
    return database;
  }

  /// Closes the active database and forgets the account (logout).
  /// The file stays on the phone for the next login of that account.
  Future<void> closeForLogout() async {
    await closeDatabase();
    _activeKey = null;
  }

  /// Renames the pre-v1.4 single database to its owner's per-account
  /// file. [loggingInUid] is the account being opened now.
  Future<void> _migrateLegacyDatabase(String loggingInUid) async {
    final dbDir = await getDatabasesPath();
    for (final legacyName in [_legacyDatabaseName, _localDatabaseName]) {
      final legacy = File(join(dbDir, legacyName));
      if (!await legacy.exists()) continue;
      final boundUid = legacyName == _localDatabaseName
          ? null
          : await _readBoundUid(legacy.path);
      // Owner: the bound account, else the first account to log in.
      final ownerUid = boundUid ?? loggingInUid;
      final target = File(join(dbDir, _fileNameFor(ownerUid)));
      if (await target.exists()) {
        // Owner already has a per-account file; leave the legacy file
        // untouched rather than overwriting either shop's data.
        continue;
      }
      await _renameWithSidecars(legacy.path, target.path);
    }
  }

  Future<String?> _readBoundUid(String path) async {
    Database? db;
    try {
      db = await openReadOnlyDatabase(path);
      final rows = await db.query(
        'sync_meta',
        columns: ['value'],
        where: 'key = ?',
        whereArgs: ['account_uid'],
        limit: 1,
      );
      if (rows.isEmpty) return null;
      final value = rows.first['value'] as String?;
      return (value == null || value.isEmpty) ? null : value;
    } catch (_) {
      // Very old (v1, no sync tables) or unreadable: treat as unbound.
      return null;
    } finally {
      await db?.close();
    }
  }

  Future<void> _renameWithSidecars(String from, String to) async {
    for (final suffix in ['', '-wal', '-shm', '-journal']) {
      final source = File('$from$suffix');
      if (await source.exists()) {
        await source.rename('$to$suffix');
      }
    }
  }

  Future<Database> _initDatabase() async {
    final path = await getDatabasePath();
    return await openDatabase(
      path,
      version: _databaseVersion,
      onConfigure: _onConfigure,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onConfigure(Database db) async {
    await db.execute('PRAGMA foreign_keys = ON');
  }

  Future<void> closeDatabase() async {
    if (_database != null && _database!.isOpen) {
      await _database!.close();
      _database = null;
    }
  }

  Future<void> reinitializeDatabase() async {
    await closeDatabase();
    await database;
  }

  Future<void> _onCreate(Database db, int version) async {
    final batch = db.batch();

    batch.execute('''
      CREATE TABLE users (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        full_name TEXT NOT NULL,
        role TEXT NOT NULL DEFAULT 'OWNER',
        pin_hash TEXT NOT NULL,
        biometric_enabled INTEGER NOT NULL DEFAULT 0,
        is_active INTEGER NOT NULL DEFAULT 1,
        last_login_at TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    batch.execute('''
      CREATE TABLE shop_settings (
        id INTEGER PRIMARY KEY CHECK (id = 1),
        shop_name TEXT NOT NULL,
        owner_name TEXT NOT NULL DEFAULT '',
        phone TEXT NOT NULL DEFAULT '',
        address TEXT NOT NULL DEFAULT '',
        gst_number TEXT NOT NULL DEFAULT '',
        logo_path TEXT,
        currency_code TEXT NOT NULL DEFAULT 'PKR',
        currency_symbol TEXT NOT NULL DEFAULT 'Rs',
        language_code TEXT NOT NULL DEFAULT 'en',
        date_format TEXT NOT NULL DEFAULT 'dd MMM yyyy',
        theme_mode TEXT NOT NULL DEFAULT 'light',
        invoice_prefix TEXT NOT NULL DEFAULT 'INV-',
        next_invoice_number INTEGER NOT NULL DEFAULT 1001,
        purchase_prefix TEXT NOT NULL DEFAULT 'PUR-',
        next_purchase_number INTEGER NOT NULL DEFAULT 1001,
        receipt_prefix TEXT NOT NULL DEFAULT 'REC-',
        next_receipt_number INTEGER NOT NULL DEFAULT 101,
        sale_return_prefix TEXT NOT NULL DEFAULT 'SR-',
        next_sale_return_number INTEGER NOT NULL DEFAULT 101,
        purchase_return_prefix TEXT NOT NULL DEFAULT 'PR-',
        next_purchase_return_number INTEGER NOT NULL DEFAULT 101,
        invoice_footer TEXT NOT NULL DEFAULT 'Thank you for your purchase!',
        show_logo_on_invoice INTEGER NOT NULL DEFAULT 1,
        show_gst_on_invoice INTEGER NOT NULL DEFAULT 1,
        app_lock_enabled INTEGER NOT NULL DEFAULT 1,
        notifications_enabled INTEGER NOT NULL DEFAULT 1,
        auto_backup_enabled INTEGER NOT NULL DEFAULT 0,
        updated_at TEXT NOT NULL
      )
    ''');

    batch.execute('''
      CREATE TABLE categories (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL UNIQUE,
        name_ur TEXT NOT NULL DEFAULT '',
        color_hex TEXT NOT NULL DEFAULT '#16A36A',
        is_active INTEGER NOT NULL DEFAULT 1,
        created_at TEXT NOT NULL
      )
    ''');

    batch.execute('''
      CREATE TABLE products (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        category_id INTEGER,
        name TEXT NOT NULL,
        name_ur TEXT NOT NULL DEFAULT '',
        sku TEXT NOT NULL UNIQUE,
        barcode TEXT,
        unit TEXT NOT NULL DEFAULT 'pcs',
        image_path TEXT,
        purchase_price REAL NOT NULL DEFAULT 0,
        avg_cost_price REAL NOT NULL DEFAULT 0,
        sale_price REAL NOT NULL DEFAULT 0,
        current_stock REAL NOT NULL DEFAULT 0,
        min_stock_alert REAL NOT NULL DEFAULT 5,
        damaged_stock REAL NOT NULL DEFAULT 0,
        is_active INTEGER NOT NULL DEFAULT 1,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        FOREIGN KEY (category_id) REFERENCES categories (id) ON DELETE SET NULL
      )
    ''');

    batch.execute('''
      CREATE TABLE customers (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        phone TEXT NOT NULL DEFAULT '',
        address TEXT NOT NULL DEFAULT '',
        opening_balance REAL NOT NULL DEFAULT 0,
        current_balance REAL NOT NULL DEFAULT 0,
        credit_limit REAL NOT NULL DEFAULT 0,
        notes TEXT NOT NULL DEFAULT '',
        is_active INTEGER NOT NULL DEFAULT 1,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    batch.execute('''
      CREATE TABLE suppliers (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        company_name TEXT NOT NULL,
        contact_person TEXT NOT NULL DEFAULT '',
        phone TEXT NOT NULL DEFAULT '',
        address TEXT NOT NULL DEFAULT '',
        opening_balance REAL NOT NULL DEFAULT 0,
        current_balance REAL NOT NULL DEFAULT 0,
        notes TEXT NOT NULL DEFAULT '',
        is_active INTEGER NOT NULL DEFAULT 1,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    batch.execute('''
      CREATE TABLE sales (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        invoice_number TEXT NOT NULL UNIQUE,
        customer_id INTEGER,
        customer_name TEXT NOT NULL DEFAULT 'Walk-in Customer',
        subtotal REAL NOT NULL DEFAULT 0,
        item_discount_total REAL NOT NULL DEFAULT 0,
        invoice_discount REAL NOT NULL DEFAULT 0,
        total_amount REAL NOT NULL DEFAULT 0,
        total_cost REAL NOT NULL DEFAULT 0,
        paid_amount REAL NOT NULL DEFAULT 0,
        due_amount REAL NOT NULL DEFAULT 0,
        payment_type TEXT NOT NULL DEFAULT 'CASH',
        payment_status TEXT NOT NULL DEFAULT 'PAID',
        notes TEXT NOT NULL DEFAULT '',
        is_void INTEGER NOT NULL DEFAULT 0,
        sale_date TEXT NOT NULL,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        FOREIGN KEY (customer_id) REFERENCES customers (id) ON DELETE SET NULL
      )
    ''');

    batch.execute('''
      CREATE TABLE sale_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        sale_id INTEGER NOT NULL,
        product_id INTEGER NOT NULL,
        product_name TEXT NOT NULL,
        unit TEXT NOT NULL DEFAULT 'pcs',
        quantity REAL NOT NULL,
        returned_quantity REAL NOT NULL DEFAULT 0,
        unit_price REAL NOT NULL,
        cost_price REAL NOT NULL DEFAULT 0,
        discount_amount REAL NOT NULL DEFAULT 0,
        total_price REAL NOT NULL,
        FOREIGN KEY (sale_id) REFERENCES sales (id) ON DELETE CASCADE,
        FOREIGN KEY (product_id) REFERENCES products (id) ON DELETE RESTRICT
      )
    ''');

    batch.execute('''
      CREATE TABLE purchases (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        purchase_number TEXT NOT NULL UNIQUE,
        supplier_id INTEGER NOT NULL,
        supplier_name TEXT NOT NULL,
        subtotal REAL NOT NULL DEFAULT 0,
        discount_amount REAL NOT NULL DEFAULT 0,
        total_amount REAL NOT NULL DEFAULT 0,
        paid_amount REAL NOT NULL DEFAULT 0,
        due_amount REAL NOT NULL DEFAULT 0,
        payment_type TEXT NOT NULL DEFAULT 'CASH',
        payment_status TEXT NOT NULL DEFAULT 'PAID',
        notes TEXT NOT NULL DEFAULT '',
        is_void INTEGER NOT NULL DEFAULT 0,
        purchase_date TEXT NOT NULL,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        FOREIGN KEY (supplier_id) REFERENCES suppliers (id) ON DELETE RESTRICT
      )
    ''');

    batch.execute('''
      CREATE TABLE purchase_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        purchase_id INTEGER NOT NULL,
        product_id INTEGER NOT NULL,
        product_name TEXT NOT NULL,
        unit TEXT NOT NULL DEFAULT 'pcs',
        quantity REAL NOT NULL,
        returned_quantity REAL NOT NULL DEFAULT 0,
        purchase_price REAL NOT NULL,
        total_price REAL NOT NULL,
        FOREIGN KEY (purchase_id) REFERENCES purchases (id) ON DELETE CASCADE,
        FOREIGN KEY (product_id) REFERENCES products (id) ON DELETE RESTRICT
      )
    ''');

    batch.execute('''
      CREATE TABLE customer_payments (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        receipt_number TEXT NOT NULL UNIQUE,
        customer_id INTEGER NOT NULL,
        sale_id INTEGER,
        amount REAL NOT NULL,
        previous_balance REAL NOT NULL DEFAULT 0,
        remaining_balance REAL NOT NULL DEFAULT 0,
        payment_method TEXT NOT NULL DEFAULT 'CASH',
        notes TEXT NOT NULL DEFAULT '',
        is_void INTEGER NOT NULL DEFAULT 0,
        payment_date TEXT NOT NULL,
        created_at TEXT NOT NULL,
        FOREIGN KEY (customer_id) REFERENCES customers (id) ON DELETE RESTRICT,
        FOREIGN KEY (sale_id) REFERENCES sales (id) ON DELETE SET NULL
      )
    ''');

    batch.execute('''
      CREATE TABLE supplier_payments (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        receipt_number TEXT NOT NULL UNIQUE,
        supplier_id INTEGER NOT NULL,
        purchase_id INTEGER,
        amount REAL NOT NULL,
        previous_balance REAL NOT NULL DEFAULT 0,
        remaining_balance REAL NOT NULL DEFAULT 0,
        payment_method TEXT NOT NULL DEFAULT 'CASH',
        notes TEXT NOT NULL DEFAULT '',
        is_void INTEGER NOT NULL DEFAULT 0,
        payment_date TEXT NOT NULL,
        created_at TEXT NOT NULL,
        FOREIGN KEY (supplier_id) REFERENCES suppliers (id) ON DELETE RESTRICT,
        FOREIGN KEY (purchase_id) REFERENCES purchases (id) ON DELETE SET NULL
      )
    ''');

    batch.execute('''
      CREATE TABLE expense_categories (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL UNIQUE,
        name_ur TEXT NOT NULL DEFAULT '',
        icon_name TEXT NOT NULL DEFAULT 'receipt',
        color_hex TEXT NOT NULL DEFAULT '#16A36A',
        is_default INTEGER NOT NULL DEFAULT 0,
        is_active INTEGER NOT NULL DEFAULT 1,
        created_at TEXT NOT NULL
      )
    ''');

    batch.execute('''
      CREATE TABLE expenses (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        expense_category_id INTEGER NOT NULL,
        category_name TEXT NOT NULL,
        title TEXT NOT NULL,
        paid_to TEXT NOT NULL DEFAULT '',
        amount REAL NOT NULL,
        payment_method TEXT NOT NULL DEFAULT 'CASH',
        notes TEXT NOT NULL DEFAULT '',
        receipt_image_path TEXT,
        is_void INTEGER NOT NULL DEFAULT 0,
        expense_date TEXT NOT NULL,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        FOREIGN KEY (expense_category_id) REFERENCES expense_categories (id) ON DELETE RESTRICT
      )
    ''');

    batch.execute('''
      CREATE TABLE cash_transactions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        transaction_type TEXT NOT NULL,
        source_type TEXT NOT NULL,
        reference_id INTEGER,
        reference_number TEXT NOT NULL DEFAULT '',
        title TEXT NOT NULL,
        party_name TEXT NOT NULL DEFAULT '',
        amount REAL NOT NULL,
        running_balance REAL NOT NULL DEFAULT 0,
        notes TEXT NOT NULL DEFAULT '',
        is_void INTEGER NOT NULL DEFAULT 0,
        transaction_date TEXT NOT NULL,
        created_at TEXT NOT NULL
      )
    ''');

    batch.execute('''
      CREATE TABLE stock_movements (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        product_id INTEGER NOT NULL,
        movement_type TEXT NOT NULL,
        quantity REAL NOT NULL,
        previous_stock REAL NOT NULL,
        new_stock REAL NOT NULL,
        unit_cost REAL NOT NULL DEFAULT 0,
        reference_type TEXT NOT NULL DEFAULT '',
        reference_id INTEGER,
        notes TEXT NOT NULL DEFAULT '',
        movement_date TEXT NOT NULL,
        created_at TEXT NOT NULL,
        FOREIGN KEY (product_id) REFERENCES products (id) ON DELETE RESTRICT
      )
    ''');

    batch.execute('''
      CREATE TABLE sale_returns (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        return_number TEXT NOT NULL UNIQUE,
        sale_id INTEGER NOT NULL,
        invoice_number TEXT NOT NULL,
        customer_id INTEGER,
        customer_name TEXT NOT NULL DEFAULT 'Walk-in Customer',
        total_amount REAL NOT NULL DEFAULT 0,
        refund_amount REAL NOT NULL DEFAULT 0,
        refund_method TEXT NOT NULL DEFAULT 'CASH',
        reason TEXT NOT NULL DEFAULT '',
        return_date TEXT NOT NULL,
        created_at TEXT NOT NULL,
        FOREIGN KEY (sale_id) REFERENCES sales (id) ON DELETE RESTRICT,
        FOREIGN KEY (customer_id) REFERENCES customers (id) ON DELETE SET NULL
      )
    ''');

    batch.execute('''
      CREATE TABLE sale_return_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        sale_return_id INTEGER NOT NULL,
        sale_item_id INTEGER NOT NULL,
        product_id INTEGER NOT NULL,
        product_name TEXT NOT NULL,
        quantity REAL NOT NULL,
        unit_price REAL NOT NULL,
        cost_price REAL NOT NULL DEFAULT 0,
        total_price REAL NOT NULL,
        FOREIGN KEY (sale_return_id) REFERENCES sale_returns (id) ON DELETE CASCADE,
        FOREIGN KEY (sale_item_id) REFERENCES sale_items (id) ON DELETE RESTRICT,
        FOREIGN KEY (product_id) REFERENCES products (id) ON DELETE RESTRICT
      )
    ''');

    batch.execute('''
      CREATE TABLE purchase_returns (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        return_number TEXT NOT NULL UNIQUE,
        purchase_id INTEGER NOT NULL,
        purchase_number TEXT NOT NULL,
        supplier_id INTEGER NOT NULL,
        supplier_name TEXT NOT NULL,
        total_amount REAL NOT NULL DEFAULT 0,
        refund_amount REAL NOT NULL DEFAULT 0,
        refund_method TEXT NOT NULL DEFAULT 'CASH',
        reason TEXT NOT NULL DEFAULT '',
        return_date TEXT NOT NULL,
        created_at TEXT NOT NULL,
        FOREIGN KEY (purchase_id) REFERENCES purchases (id) ON DELETE RESTRICT,
        FOREIGN KEY (supplier_id) REFERENCES suppliers (id) ON DELETE RESTRICT
      )
    ''');

    batch.execute('''
      CREATE TABLE purchase_return_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        purchase_return_id INTEGER NOT NULL,
        purchase_item_id INTEGER NOT NULL,
        product_id INTEGER NOT NULL,
        product_name TEXT NOT NULL,
        quantity REAL NOT NULL,
        purchase_price REAL NOT NULL,
        total_price REAL NOT NULL,
        FOREIGN KEY (purchase_return_id) REFERENCES purchase_returns (id) ON DELETE CASCADE,
        FOREIGN KEY (purchase_item_id) REFERENCES purchase_items (id) ON DELETE RESTRICT,
        FOREIGN KEY (product_id) REFERENCES products (id) ON DELETE RESTRICT
      )
    ''');

    batch.execute('''
      CREATE TABLE cash_closings (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        closing_date TEXT NOT NULL UNIQUE,
        opening_cash REAL NOT NULL DEFAULT 0,
        total_cash_sales REAL NOT NULL DEFAULT 0,
        cash_from_customers REAL NOT NULL DEFAULT 0,
        total_expenses REAL NOT NULL DEFAULT 0,
        cash_to_suppliers REAL NOT NULL DEFAULT 0,
        other_cash_in REAL NOT NULL DEFAULT 0,
        other_cash_out REAL NOT NULL DEFAULT 0,
        expected_closing_cash REAL NOT NULL DEFAULT 0,
        actual_cash_counted REAL NOT NULL DEFAULT 0,
        difference REAL NOT NULL DEFAULT 0,
        notes TEXT NOT NULL DEFAULT '',
        is_locked INTEGER NOT NULL DEFAULT 1,
        created_at TEXT NOT NULL
      )
    ''');

    batch.execute('''
      CREATE TABLE backup_history (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        file_name TEXT NOT NULL,
        file_path TEXT NOT NULL,
        file_size_bytes INTEGER NOT NULL DEFAULT 0,
        backup_type TEXT NOT NULL DEFAULT 'MANUAL',
        status TEXT NOT NULL DEFAULT 'SUCCESS',
        created_at TEXT NOT NULL
      )
    ''');

    batch.execute('CREATE INDEX idx_products_barcode ON products(barcode)');
    batch.execute(
      'CREATE INDEX idx_products_category ON products(category_id)',
    );
    batch.execute('CREATE INDEX idx_sales_date ON sales(sale_date)');
    batch.execute('CREATE INDEX idx_sales_customer ON sales(customer_id)');
    batch.execute(
      'CREATE INDEX idx_purchases_date ON purchases(purchase_date)',
    );
    batch.execute(
      'CREATE INDEX idx_purchases_supplier ON purchases(supplier_id)',
    );
    batch.execute(
      'CREATE INDEX idx_cash_tx_date ON cash_transactions(transaction_date)',
    );
    batch.execute('CREATE INDEX idx_expenses_date ON expenses(expense_date)');
    batch.execute(
      'CREATE INDEX idx_stock_mov_product ON stock_movements(product_id)',
    );

    await batch.commit(noResult: true);

    await _seedInitialData(db);

    // Sync infrastructure last, so seeding above does not fill the queue.
    await _createSyncInfrastructure(db);
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 1) {
      await _onCreate(db, newVersion);
      return;
    }
    if (oldVersion < 2) {
      // v2: Firebase cloud-sync infrastructure. Existing rows are queued so
      // the first sync after login uploads the shop's existing data.
      await _createSyncInfrastructure(db);
      final int nowMs = DateTime.now().millisecondsSinceEpoch;
      final batch = db.batch();
      for (final table in SyncTables.syncable) {
        batch.execute(
          'INSERT INTO sync_queue (table_name, local_id, op, changed_at) '
          "SELECT '$table', id, 'upsert', $nowMs FROM $table",
        );
      }
      await batch.commit(noResult: true);
    }
    if (oldVersion < 3) {
      // v3: Sale/SaleReturn toMap() omitted customer_name, so every sale
      // with a real customer was stored as 'Walk-in Customer' (DB default).
      // Backfill the snapshot from the customers table; the sync triggers
      // queue the corrected rows so the cloud copy is fixed too.
      await db.execute('''
        UPDATE sales SET customer_name = (
          SELECT name FROM customers WHERE customers.id = sales.customer_id
        )
        WHERE customer_id IS NOT NULL
          AND customer_name = 'Walk-in Customer'
          AND EXISTS (SELECT 1 FROM customers WHERE customers.id = sales.customer_id)
      ''');
      await db.execute('''
        UPDATE sale_returns SET customer_name = (
          SELECT name FROM customers WHERE customers.id = sale_returns.customer_id
        )
        WHERE customer_id IS NOT NULL
          AND customer_name = 'Walk-in Customer'
          AND EXISTS (SELECT 1 FROM customers WHERE customers.id = sale_returns.customer_id)
      ''');
    }
  }

  /// Creates sync_map / sync_queue / sync_meta plus change-capture triggers
  /// on every syncable table. Triggers stay silent while the sync engine is
  /// applying pulled remote rows (sync_meta flag 'applying_remote' = '1'),
  /// so pulled changes are not echoed straight back to the cloud.
  Future<void> _createSyncInfrastructure(Database db) async {
    final batch = db.batch();

    batch.execute('''
      CREATE TABLE IF NOT EXISTS sync_map (
        table_name TEXT NOT NULL,
        local_id INTEGER NOT NULL,
        cloud_id TEXT NOT NULL,
        remote_updated_at INTEGER NOT NULL DEFAULT 0,
        PRIMARY KEY (table_name, local_id),
        UNIQUE (table_name, cloud_id)
      )
    ''');

    batch.execute('''
      CREATE TABLE IF NOT EXISTS sync_queue (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        table_name TEXT NOT NULL,
        local_id INTEGER NOT NULL,
        op TEXT NOT NULL,
        changed_at INTEGER NOT NULL
      )
    ''');

    batch.execute('''
      CREATE TABLE IF NOT EXISTS sync_meta (
        key TEXT PRIMARY KEY,
        value TEXT
      )
    ''');

    batch.execute(
      'CREATE INDEX IF NOT EXISTS idx_sync_queue_id ON sync_queue(id)',
    );

    const String notApplyingRemote =
        "COALESCE((SELECT value FROM sync_meta WHERE key = 'applying_remote'), '0') <> '1'";
    const String nowMs = "CAST(strftime('%s', 'now') AS INTEGER) * 1000";

    for (final table in SyncTables.syncable) {
      batch.execute('''
        CREATE TRIGGER IF NOT EXISTS trg_sync_${table}_insert
        AFTER INSERT ON $table
        WHEN $notApplyingRemote
        BEGIN
          INSERT INTO sync_queue (table_name, local_id, op, changed_at)
          VALUES ('$table', NEW.id, 'upsert', $nowMs);
        END
      ''');
      batch.execute('''
        CREATE TRIGGER IF NOT EXISTS trg_sync_${table}_update
        AFTER UPDATE ON $table
        WHEN $notApplyingRemote
        BEGIN
          INSERT INTO sync_queue (table_name, local_id, op, changed_at)
          VALUES ('$table', NEW.id, 'upsert', $nowMs);
        END
      ''');
      batch.execute('''
        CREATE TRIGGER IF NOT EXISTS trg_sync_${table}_delete
        AFTER DELETE ON $table
        WHEN $notApplyingRemote
        BEGIN
          INSERT INTO sync_queue (table_name, local_id, op, changed_at)
          VALUES ('$table', OLD.id, 'delete', $nowMs);
        END
      ''');
    }

    await batch.commit(noResult: true);
  }

  Future<void> _seedInitialData(Database db) async {
    final String now = DateTime.now().toIso8601String();
    final String defaultPinHash = sha256
        .convert(utf8.encode('1234'))
        .toString();

    final batch = db.batch();

    batch.insert('users', {
      'full_name': 'Shop Owner',
      'role': 'OWNER',
      'pin_hash': defaultPinHash,
      'biometric_enabled': 0,
      'is_active': 1,
      'created_at': now,
      'updated_at': now,
    });

    batch.insert('shop_settings', {
      'id': 1,
      'shop_name': 'My General Store',
      'owner_name': 'Shop Owner',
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
      'app_lock_enabled': 1,
      'notifications_enabled': 1,
      'auto_backup_enabled': 0,
      'updated_at': now,
    });

    final List<Map<String, String>> productCategories = [
      {'name': 'Grocery', 'name_ur': 'کریانہ', 'color': '#16A36A'},
      {'name': 'Beverages', 'name_ur': 'مشروبات', 'color': '#1E334E'},
      {'name': 'Household', 'name_ur': 'گھریلو اشیاء', 'color': '#2A4A73'},
      {'name': 'Snacks', 'name_ur': 'اسنیکس', 'color': '#128556'},
      {'name': 'General', 'name_ur': 'جنرل', 'color': '#14243A'},
    ];

    for (final cat in productCategories) {
      batch.insert('categories', {
        'name': cat['name'],
        'name_ur': cat['name_ur'],
        'color_hex': cat['color'],
        'is_active': 1,
        'created_at': now,
      });
    }

    final List<Map<String, String>> expenseCategories = [
      {'name': 'Rent', 'name_ur': 'کرایہ', 'icon': 'home', 'color': '#E05252'},
      {
        'name': 'Electricity',
        'name_ur': 'بجلی کا بل',
        'icon': 'bolt',
        'color': '#128556',
      },
      {
        'name': 'Gas',
        'name_ur': 'گیس کا بل',
        'icon': 'local_fire_department',
        'color': '#E05252',
      },
      {
        'name': 'Internet',
        'name_ur': 'انٹرنیٹ',
        'icon': 'wifi',
        'color': '#1E334E',
      },
      {
        'name': 'Salary',
        'name_ur': 'تنخواہ',
        'icon': 'badge',
        'color': '#2A4A73',
      },
      {
        'name': 'Transport',
        'name_ur': 'کرایہ / ٹرانسپورٹ',
        'icon': 'local_shipping',
        'color': '#16A36A',
      },
      {
        'name': 'Maintenance',
        'name_ur': 'مرمت',
        'icon': 'build',
        'color': '#64748B',
      },
      {
        'name': 'Food',
        'name_ur': 'کھانا پینا',
        'icon': 'restaurant',
        'color': '#0D1827',
      },
      {
        'name': 'Other',
        'name_ur': 'دیگر اخراجات',
        'icon': 'receipt_long',
        'color': '#14243A',
      },
    ];

    for (final expCat in expenseCategories) {
      batch.insert('expense_categories', {
        'name': expCat['name'],
        'name_ur': expCat['name_ur'],
        'icon_name': expCat['icon'],
        'color_hex': expCat['color'],
        'is_default': 1,
        'is_active': 1,
        'created_at': now,
      });
    }

    await batch.commit(noResult: true);
  }
}

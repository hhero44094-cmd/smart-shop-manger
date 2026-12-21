import 'package:sqflite/sqflite.dart';
import '../database/database_helper.dart';
import '../models/category_model.dart';
import '../models/product_model.dart';
import '../models/stock_movement_model.dart';

class InventoryValuationSummary {
  final int totalProducts;
  final double totalStockUnits;
  final double totalCostValue;
  final double totalRetailValue;
  final int lowStockCount;
  final int outOfStockCount;
  final List<CategoryStockSummary> categoryBreakdown;
  const InventoryValuationSummary({
    required this.totalProducts,
    required this.totalStockUnits,
    required this.totalCostValue,
    required this.totalRetailValue,
    required this.lowStockCount,
    required this.outOfStockCount,
    required this.categoryBreakdown,
  });
}

class CategoryStockSummary {
  final int? categoryId;
  final String categoryName;
  final String colorHex;
  final int productCount;
  final double totalValue;
  const CategoryStockSummary({
    this.categoryId,
    required this.categoryName,
    required this.colorHex,
    required this.productCount,
    required this.totalValue,
  });
}

class ProductRepository {
  ProductRepository({DatabaseHelper? dbHelper})
    : _dbHelper = dbHelper ?? DatabaseHelper.instance;
  final DatabaseHelper _dbHelper;

  static const _select =
      'SELECT p.*, c.name AS category_name FROM products p LEFT JOIN categories c ON p.category_id = c.id';

  Future<List<CategoryModel>> getCategories({bool activeOnly = true}) async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      'categories',
      where: activeOnly ? 'is_active = 1' : null,
      orderBy: 'name ASC',
    );
    return rows.map(CategoryModel.fromMap).toList();
  }

  Future<CategoryModel> createCategory(CategoryModel category) async {
    final db = await _dbHelper.database;
    final name = category.name.trim();
    if (name.isEmpty) throw ArgumentError('Category name is required.');
    final existing = await db.query(
      'categories',
      where: 'LOWER(name) = LOWER(?)',
      whereArgs: [name],
      limit: 1,
    );
    if (existing.isNotEmpty) {
      final row = existing.first;
      if (((row['is_active'] as int?) ?? 1) == 1) {
        throw StateError('Category "$name" already exists.');
      }
      // Same name was deleted earlier: bring it back instead of failing.
      final revived = CategoryModel.fromMap(row).copyWith(
        nameUr: category.nameUr,
        colorHex: category.colorHex,
        isActive: true,
      );
      await db.update(
        'categories',
        revived.toMap(),
        where: 'id = ?',
        whereArgs: [revived.id],
      );
      return revived;
    }
    final toInsert = category.copyWith(
      name: name,
      createdAt: category.createdAt.isEmpty
          ? DateTime.now().toIso8601String()
          : category.createdAt,
    );
    final id = await db.insert('categories', toInsert.toMap());
    return toInsert.copyWith(id: id);
  }

  Future<void> updateCategory(CategoryModel category) async {
    if (category.id == null) throw ArgumentError('Category ID is required.');
    final name = category.name.trim();
    if (name.isEmpty) throw ArgumentError('Category name is required.');
    final db = await _dbHelper.database;
    final dup = await db.query(
      'categories',
      where: 'LOWER(name) = LOWER(?) AND id <> ? AND is_active = 1',
      whereArgs: [name, category.id],
      limit: 1,
    );
    if (dup.isNotEmpty) {
      throw StateError('Category "$name" already exists.');
    }
    await db.update(
      'categories',
      category.copyWith(name: name).toMap(),
      where: 'id = ?',
      whereArgs: [category.id],
    );
  }

  /// How many (active) products use this category.
  Future<int> countProductsInCategory(int categoryId) async {
    final db = await _dbHelper.database;
    final rows = await db.rawQuery(
      'SELECT COUNT(*) AS c FROM products WHERE category_id = ? AND is_active = 1',
      [categoryId],
    );
    return (rows.first['c'] as int?) ?? 0;
  }

  Future<void> deleteCategory(int categoryId) async {
    final db = await _dbHelper.database;
    await db.update(
      'categories',
      {'is_active': 0},
      where: 'id = ?',
      whereArgs: [categoryId],
    );
  }

  Future<List<ProductModel>> getProducts({
    String? searchQuery,
    int? categoryId,
    bool activeOnly = true,
    bool lowStockOnly = false,
    bool outOfStockOnly = false,
  }) async {
    final db = await _dbHelper.database;
    final conds = <String>[];
    final args = <dynamic>[];
    if (activeOnly) conds.add('p.is_active = 1');
    if (categoryId != null) {
      conds.add('p.category_id = ?');
      args.add(categoryId);
    }
    if (lowStockOnly) {
      conds.add('p.current_stock > 0 AND p.current_stock <= p.min_stock_alert');
    }
    if (outOfStockOnly) conds.add('p.current_stock <= 0');
    if (searchQuery != null && searchQuery.trim().isNotEmpty) {
      final q = '%${searchQuery.trim()}%';
      conds.add('(p.name LIKE ? OR p.sku LIKE ? OR p.barcode LIKE ?)');
      args.addAll([q, q, q]);
    }
    final where = conds.isEmpty ? '' : 'WHERE ${conds.join(' AND ')}';
    final rows = await db.rawQuery('$_select $where ORDER BY p.name ASC', args);
    return rows.map(ProductModel.fromMap).toList();
  }

  Future<ProductModel?> getProductById(int id) async {
    final db = await _dbHelper.database;
    final rows = await db.rawQuery('$_select WHERE p.id = ? LIMIT 1', [id]);
    return rows.isEmpty ? null : ProductModel.fromMap(rows.first);
  }

  /// Finds a product by scanned/typed code. Matches barcode OR SKU
  /// (case-insensitive), and tolerates EAN-13/UPC-A leading-zero
  /// differences (scanner may return 012345678905 while the product
  /// was saved as 12345678905, or the other way round).
  Future<ProductModel?> getProductByBarcode(String barcode) async {
    final clean = barcode.trim();
    if (clean.isEmpty) return null;
    final variants = <String>{clean};
    final noLeadingZeros = clean.replaceFirst(RegExp(r'^0+'), '');
    if (noLeadingZeros.isNotEmpty) variants.add(noLeadingZeros);
    if (RegExp(r'^\d+$').hasMatch(clean)) variants.add('0$clean');
    final db = await _dbHelper.database;
    for (final code in variants) {
      final rows = await db.rawQuery(
        '$_select WHERE (p.barcode = ? OR p.sku = ? COLLATE NOCASE) '
        'AND p.is_active = 1 LIMIT 1',
        [code, code],
      );
      if (rows.isNotEmpty) return ProductModel.fromMap(rows.first);
    }
    return null;
  }

  Future<String> generateUniqueSku() async {
    final db = await _dbHelper.database;
    final count =
        Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM products'),
        ) ??
        0;
    var seq = 1001 + count;
    while (true) {
      final candidate = 'SKU-$seq';
      final exists =
          Sqflite.firstIntValue(
            await db.rawQuery('SELECT COUNT(*) FROM products WHERE sku = ?', [
              candidate,
            ]),
          ) ??
          0;
      if (exists == 0) return candidate;
      seq++;
    }
  }

  Future<ProductModel> createProduct(ProductModel product) async {
    final db = await _dbHelper.database;
    final now = DateTime.now().toIso8601String();
    final sku = product.sku.trim().isEmpty
        ? await generateUniqueSku()
        : product.sku.trim();
    final barcode =
        (product.barcode != null && product.barcode!.trim().isNotEmpty)
        ? product.barcode!.trim()
        : null;
    return db.transaction((txn) async {
      final skuCount =
          Sqflite.firstIntValue(
            await txn.rawQuery(
              'SELECT COUNT(*) FROM products WHERE LOWER(sku) = LOWER(?)',
              [sku],
            ),
          ) ??
          0;
      if (skuCount > 0) {
        throw StateError('A product with SKU "$sku" already exists.');
      }
      if (barcode != null) {
        final bc =
            Sqflite.firstIntValue(
              await txn.rawQuery(
                'SELECT COUNT(*) FROM products WHERE barcode = ?',
                [barcode],
              ),
            ) ??
            0;
        if (bc > 0) {
          throw StateError('A product with barcode "$barcode" already exists.');
        }
      }
      final cost = product.avgCostPrice > 0
          ? product.avgCostPrice
          : product.purchasePrice;
      final toInsert = product.copyWith(
        sku: sku,
        barcode: barcode,
        avgCostPrice: cost,
        createdAt: product.createdAt.isEmpty ? now : product.createdAt,
        updatedAt: now,
      );
      final id = await txn.insert('products', toInsert.toMap());
      if (toInsert.currentStock > 0) {
        await txn.insert(
          'stock_movements',
          StockMovement(
            productId: id,
            movementType: 'OPENING',
            quantity: toInsert.currentStock,
            previousStock: 0,
            newStock: toInsert.currentStock,
            unitCost: cost,
            referenceType: 'OPENING',
            referenceId: id,
            notes: 'Opening stock',
            movementDate: now,
            createdAt: now,
          ).toMap(),
        );
      }
      final rows = await txn.rawQuery('$_select WHERE p.id = ? LIMIT 1', [id]);
      return ProductModel.fromMap(rows.first);
    });
  }

  Future<ProductModel> updateProduct(ProductModel product) async {
    if (product.id == null) {
      throw ArgumentError('Product ID is required for update.');
    }
    final db = await _dbHelper.database;
    final now = DateTime.now().toIso8601String();
    final barcode =
        (product.barcode != null && product.barcode!.trim().isNotEmpty)
        ? product.barcode!.trim()
        : null;
    return db.transaction((txn) async {
      final skuCount =
          Sqflite.firstIntValue(
            await txn.rawQuery(
              'SELECT COUNT(*) FROM products WHERE LOWER(sku) = LOWER(?) AND id != ?',
              [product.sku.trim(), product.id],
            ),
          ) ??
          0;
      if (skuCount > 0) {
        throw StateError('Another product already uses SKU "${product.sku}".');
      }
      if (barcode != null) {
        final bc =
            Sqflite.firstIntValue(
              await txn.rawQuery(
                'SELECT COUNT(*) FROM products WHERE barcode = ? AND id != ?',
                [barcode, product.id],
              ),
            ) ??
            0;
        if (bc > 0) {
          throw StateError('Another product already uses barcode "$barcode".');
        }
      }
      final existingRows = await txn.query(
        'products',
        where: 'id = ?',
        whereArgs: [product.id],
        limit: 1,
      );
      if (existingRows.isEmpty) throw StateError('Product not found.');
      final existing = ProductModel.fromMap(existingRows.first);
      final updated = product.copyWith(
        barcode: barcode,
        currentStock: existing.currentStock,
        damagedStock: existing.damagedStock,
        avgCostPrice: existing.avgCostPrice > 0
            ? existing.avgCostPrice
            : product.purchasePrice,
        updatedAt: now,
      );
      // copyWith cannot clear barcode; patch map directly
      final map = updated.toMap();
      map['barcode'] = barcode;
      await txn.update(
        'products',
        map,
        where: 'id = ?',
        whereArgs: [product.id],
      );
      final rows = await txn.rawQuery('$_select WHERE p.id = ? LIMIT 1', [
        product.id,
      ]);
      return ProductModel.fromMap(rows.first);
    });
  }

  Future<void> deactivateProduct(int productId) async {
    final db = await _dbHelper.database;
    await db.update(
      'products',
      {'is_active': 0, 'updated_at': DateTime.now().toIso8601String()},
      where: 'id = ?',
      whereArgs: [productId],
    );
  }

  Future<List<ProductModel>> getLowStockProducts() =>
      getProducts(lowStockOnly: true);
  Future<List<ProductModel>> getOutOfStockProducts() =>
      getProducts(outOfStockOnly: true);

  Future<List<ProductModel>> getNeedReorderProducts() async {
    final db = await _dbHelper.database;
    final rows = await db.rawQuery(
      '$_select WHERE p.is_active = 1 AND p.current_stock <= p.min_stock_alert ORDER BY p.current_stock ASC, p.name ASC',
    );
    return rows.map(ProductModel.fromMap).toList();
  }

  Future<ProductModel> adjustStock({
    required int productId,
    required double quantityDelta,
    required String movementType,
    String notes = '',
    double? unitCost,
  }) async {
    if (quantityDelta == 0) {
      throw ArgumentError('Adjustment quantity cannot be zero.');
    }
    final db = await _dbHelper.database;
    final now = DateTime.now().toIso8601String();
    return db.transaction((txn) async {
      final rows = await txn.query(
        'products',
        where: 'id = ?',
        whereArgs: [productId],
        limit: 1,
      );
      if (rows.isEmpty) throw StateError('Product not found.');
      final product = ProductModel.fromMap(rows.first);
      final delta = movementType == 'DAMAGED'
          ? -quantityDelta.abs()
          : quantityDelta;
      final prev = product.currentStock;
      final next = prev + delta;
      if (next < 0) {
        throw StateError(
          'Insufficient stock for ${product.name}. Available: ${product.currentStock}',
        );
      }
      final damaged = movementType == 'DAMAGED'
          ? product.damagedStock + quantityDelta.abs()
          : product.damagedStock;
      final cost =
          unitCost ??
          (product.avgCostPrice > 0
              ? product.avgCostPrice
              : product.purchasePrice);
      await txn.update(
        'products',
        {'current_stock': next, 'damaged_stock': damaged, 'updated_at': now},
        where: 'id = ?',
        whereArgs: [productId],
      );
      await txn.insert(
        'stock_movements',
        StockMovement(
          productId: productId,
          movementType: movementType,
          quantity: quantityDelta.abs(),
          previousStock: prev,
          newStock: next,
          unitCost: cost,
          referenceType: movementType,
          referenceId: productId,
          notes: notes.trim().isEmpty ? movementType : notes.trim(),
          movementDate: now,
          createdAt: now,
        ).toMap(),
      );
      final updated = await txn.rawQuery('$_select WHERE p.id = ? LIMIT 1', [
        productId,
      ]);
      return ProductModel.fromMap(updated.first);
    });
  }

  Future<List<StockMovement>> getStockMovements(
    int productId, {
    int limit = 100,
  }) async {
    final db = await _dbHelper.database;
    final rows = await db.rawQuery(
      '''
      SELECT sm.*, p.name AS product_name FROM stock_movements sm
      INNER JOIN products p ON sm.product_id = p.id
      WHERE sm.product_id = ? ORDER BY sm.movement_date DESC, sm.id DESC LIMIT ?
    ''',
      [productId, limit],
    );
    return rows.map(StockMovement.fromMap).toList();
  }

  Future<List<StockMovement>> getAllStockMovements({int limit = 100}) async {
    final db = await _dbHelper.database;
    final rows = await db.rawQuery(
      '''
      SELECT sm.*, p.name AS product_name FROM stock_movements sm
      INNER JOIN products p ON sm.product_id = p.id
      ORDER BY sm.movement_date DESC, sm.id DESC LIMIT ?
    ''',
      [limit],
    );
    return rows.map(StockMovement.fromMap).toList();
  }

  Future<InventoryValuationSummary> getInventoryValuation() async {
    final db = await _dbHelper.database;
    final totals = await db.rawQuery('''
      SELECT COUNT(*) AS total_products,
        COALESCE(SUM(current_stock),0) AS total_units,
        COALESCE(SUM(current_stock * CASE WHEN avg_cost_price > 0 THEN avg_cost_price ELSE purchase_price END),0) AS total_cost_value,
        COALESCE(SUM(current_stock * sale_price),0) AS total_retail_value,
        COALESCE(SUM(CASE WHEN current_stock > 0 AND current_stock <= min_stock_alert THEN 1 ELSE 0 END),0) AS low_stock_count,
        COALESCE(SUM(CASE WHEN current_stock <= 0 THEN 1 ELSE 0 END),0) AS out_of_stock_count
      FROM products WHERE is_active = 1
    ''');
    final cats = await db.rawQuery('''
      SELECT c.id AS category_id, COALESCE(c.name,'Uncategorized') AS category_name,
        COALESCE(c.color_hex,'#64748B') AS color_hex, COUNT(p.id) AS product_count,
        COALESCE(SUM(p.current_stock * CASE WHEN p.avg_cost_price > 0 THEN p.avg_cost_price ELSE p.purchase_price END),0) AS total_value
      FROM products p LEFT JOIN categories c ON p.category_id = c.id
      WHERE p.is_active = 1 GROUP BY p.category_id ORDER BY total_value DESC
    ''');
    final t = totals.first;
    return InventoryValuationSummary(
      totalProducts: (t['total_products'] as int?) ?? 0,
      totalStockUnits: ((t['total_units'] as num?) ?? 0).toDouble(),
      totalCostValue: ((t['total_cost_value'] as num?) ?? 0).toDouble(),
      totalRetailValue: ((t['total_retail_value'] as num?) ?? 0).toDouble(),
      lowStockCount: (t['low_stock_count'] as int?) ?? 0,
      outOfStockCount: (t['out_of_stock_count'] as int?) ?? 0,
      categoryBreakdown: cats
          .map(
            (r) => CategoryStockSummary(
              categoryId: r['category_id'] as int?,
              categoryName: (r['category_name'] as String?) ?? 'Uncategorized',
              colorHex: (r['color_hex'] as String?) ?? '#64748B',
              productCount: (r['product_count'] as int?) ?? 0,
              totalValue: ((r['total_value'] as num?) ?? 0).toDouble(),
            ),
          )
          .toList(),
    );
  }
}

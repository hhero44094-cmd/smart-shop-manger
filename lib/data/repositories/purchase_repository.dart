import 'package:sqflite/sqflite.dart';
import '../database/database_helper.dart';
import '../models/cash_model.dart';
import '../models/product_model.dart';
import '../models/purchase_model.dart';
import '../models/return_model.dart';
import '../models/stock_movement_model.dart';
import 'settings_repository.dart';

class PurchaseReturnItemInput {
  final int purchaseItemId;
  final double quantity;
  const PurchaseReturnItemInput({
    required this.purchaseItemId,
    required this.quantity,
  });
}

class PurchaseRepository {
  PurchaseRepository({
    DatabaseHelper? dbHelper,
    SettingsRepository? settingsRepository,
  }) : _dbHelper = dbHelper ?? DatabaseHelper.instance,
       _settingsRepository = settingsRepository ?? SettingsRepository();
  final DatabaseHelper _dbHelper;
  final SettingsRepository _settingsRepository;

  Future<Purchase> createPurchase({
    required int supplierId,
    required String supplierName,
    required List<PurchaseItem> items,
    double discountAmount = 0,
    required double paidAmount,
    required String paymentType,
    String notes = '',
    String? purchaseDate,
  }) async {
    if (items.isEmpty) {
      throw ArgumentError('Please add at least one product to the purchase.');
    }
    final db = await _dbHelper.database;
    final now = DateTime.now().toIso8601String();
    final txDate = purchaseDate ?? now;
    return db.transaction((txn) async {
      final suppRows = await txn.query(
        'suppliers',
        where: 'id = ?',
        whereArgs: [supplierId],
        limit: 1,
      );
      if (suppRows.isEmpty) throw StateError('Selected supplier not found.');
      var subtotal = 0.0;
      final prepared = <PurchaseItem>[];
      for (final item in items) {
        if (item.quantity <= 0) {
          throw ArgumentError('Purchase quantity must be greater than zero.');
        }
        if (item.purchasePrice < 0) {
          throw ArgumentError('Purchase price cannot be negative.');
        }
        final rows = await txn.query(
          'products',
          where: 'id = ?',
          whereArgs: [item.productId],
          limit: 1,
        );
        if (rows.isEmpty) {
          throw StateError('Product "${item.productName}" not found.');
        }
        final product = ProductModel.fromMap(rows.first);
        final lineTotal = item.quantity * item.purchasePrice;
        subtotal += lineTotal;
        prepared.add(
          item.copyWith(
            productName: product.name,
            unit: product.unit,
            totalPrice: lineTotal,
          ),
        );
      }
      final clampedDiscount = discountAmount.clamp(0.0, subtotal);
      final totalAmount = (subtotal - clampedDiscount).clamp(
        0.0,
        double.infinity,
      );
      final effectivePaid = (paymentType == 'UNPAID' || paymentType == 'CREDIT')
          ? 0.0
          : paidAmount.clamp(0.0, totalAmount);
      final dueAmount = (totalAmount - effectivePaid).clamp(0.0, totalAmount);
      final status = dueAmount <= 0.01
          ? 'PAID'
          : (effectivePaid > 0 ? 'PARTIAL' : 'UNPAID');
      final discountRatio = subtotal > 0 ? totalAmount / subtotal : 1.0;
      // Suppliers table is the source of truth for the name snapshot.
      var resolvedSupplierName = supplierName.trim();
      final sRows = await txn.query(
        'suppliers',
        columns: ['company_name'],
        where: 'id = ?',
        whereArgs: [supplierId],
        limit: 1,
      );
      if (sRows.isEmpty) throw StateError('Selected supplier not found.');
      final liveSupplier = (sRows.first['company_name'] as String? ?? '')
          .trim();
      if (liveSupplier.isNotEmpty) resolvedSupplierName = liveSupplier;
      final purchaseNumber = await _settingsRepository
          .generateNextPurchaseNumber(txn: txn);
      final purchase = Purchase(
        purchaseNumber: purchaseNumber,
        supplierId: supplierId,
        supplierName: resolvedSupplierName,
        subtotal: subtotal,
        discountAmount: clampedDiscount,
        totalAmount: totalAmount,
        paidAmount: effectivePaid,
        dueAmount: dueAmount,
        paymentType: paymentType,
        paymentStatus: status,
        notes: notes.trim(),
        purchaseDate: txDate,
        createdAt: now,
        updatedAt: now,
      );
      final purchaseId = await txn.insert('purchases', purchase.toMap());
      final inserted = <PurchaseItem>[];
      for (final item in prepared) {
        final toInsert = item.copyWith(purchaseId: purchaseId);
        final itemId = await txn.insert('purchase_items', toInsert.toMap());
        inserted.add(toInsert.copyWith(id: itemId));
        final rows = await txn.query(
          'products',
          where: 'id = ?',
          whereArgs: [item.productId],
          limit: 1,
        );
        final product = ProductModel.fromMap(rows.first);
        final prevStock = product.currentStock;
        final newStock = prevStock + item.quantity;
        final effCost = item.purchasePrice * discountRatio;
        final existingStock = prevStock > 0 ? prevStock : 0.0;
        final existingAvg = product.avgCostPrice > 0
            ? product.avgCostPrice
            : product.purchasePrice;
        final newAvg = newStock > 0
            ? ((existingStock * existingAvg) + (item.quantity * effCost)) /
                  newStock
            : effCost;
        await txn.update(
          'products',
          {
            'current_stock': newStock,
            'purchase_price': item.purchasePrice,
            'avg_cost_price': newAvg,
            'updated_at': now,
          },
          where: 'id = ?',
          whereArgs: [item.productId],
        );
        await txn.insert(
          'stock_movements',
          StockMovement(
            productId: item.productId,
            movementType: 'IN',
            quantity: item.quantity,
            previousStock: prevStock,
            newStock: newStock,
            unitCost: effCost,
            referenceType: 'PURCHASE',
            referenceId: purchaseId,
            notes: 'Purchase $purchaseNumber',
            movementDate: txDate,
            createdAt: now,
          ).toMap(),
        );
      }
      if (dueAmount > 0.01) {
        final prev = ((suppRows.first['current_balance'] as num?) ?? 0)
            .toDouble();
        await txn.update(
          'suppliers',
          {'current_balance': prev + dueAmount, 'updated_at': now},
          where: 'id = ?',
          whereArgs: [supplierId],
        );
      }
      if (effectivePaid > 0) {
        final cash = await _cashBalance(txn);
        await txn.insert(
          'cash_transactions',
          CashTransaction(
            transactionType: 'OUT',
            sourceType: 'PURCHASE',
            referenceId: purchaseId,
            referenceNumber: purchaseNumber,
            title: 'Purchase $purchaseNumber',
            partyName: supplierName,
            amount: effectivePaid,
            runningBalance: cash - effectivePaid,
            notes: notes.trim(),
            transactionDate: txDate,
            createdAt: now,
          ).toMap(),
        );
      }
      return purchase.copyWith(id: purchaseId, items: inserted);
    });
  }

  Future<List<Purchase>> getPurchases({
    String? searchQuery,
    DateTime? startDate,
    DateTime? endDate,
    int? supplierId,
    bool includeVoid = false,
    int limit = 200,
  }) async {
    final db = await _dbHelper.database;
    final conds = <String>[];
    final args = <dynamic>[];
    if (!includeVoid) conds.add('is_void = 0');
    if (supplierId != null) {
      conds.add('supplier_id = ?');
      args.add(supplierId);
    }
    if (startDate != null) {
      conds.add('purchase_date >= ?');
      args.add(
        DateTime(
          startDate.year,
          startDate.month,
          startDate.day,
        ).toIso8601String(),
      );
    }
    if (endDate != null) {
      conds.add('purchase_date <= ?');
      args.add(
        DateTime(
          endDate.year,
          endDate.month,
          endDate.day,
          23,
          59,
          59,
          999,
        ).toIso8601String(),
      );
    }
    if (searchQuery != null && searchQuery.trim().isNotEmpty) {
      final q = '%${searchQuery.trim()}%';
      conds.add('(purchase_number LIKE ? OR supplier_name LIKE ?)');
      args.addAll([q, q]);
    }
    final where = conds.isEmpty ? '' : 'WHERE ${conds.join(' AND ')}';
    final rows = await db.rawQuery(
      'SELECT * FROM purchases $where ORDER BY purchase_date DESC, id DESC LIMIT ?',
      [...args, limit],
    );
    return rows.map((r) => Purchase.fromMap(r)).toList();
  }

  Future<Purchase?> getPurchaseDetails(int purchaseId) async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      'purchases',
      where: 'id = ?',
      whereArgs: [purchaseId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final itemRows = await db.query(
      'purchase_items',
      where: 'purchase_id = ?',
      whereArgs: [purchaseId],
      orderBy: 'id ASC',
    );
    return Purchase.fromMap(
      rows.first,
      items: itemRows.map(PurchaseItem.fromMap).toList(),
    );
  }

  Future<List<PurchaseReturn>> getPurchaseReturnsForPurchase(
    int purchaseId,
  ) async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      'purchase_returns',
      where: 'purchase_id = ?',
      whereArgs: [purchaseId],
      orderBy: 'return_date DESC, id DESC',
    );
    final result = <PurchaseReturn>[];
    for (final row in rows) {
      final itemRows = await db.query(
        'purchase_return_items',
        where: 'purchase_return_id = ?',
        whereArgs: [row['id']],
      );
      result.add(
        PurchaseReturn.fromMap(
          row,
          items: itemRows.map(PurchaseReturnItem.fromMap).toList(),
        ),
      );
    }
    return result;
  }

  Future<PurchaseReturn> createPurchaseReturn({
    required int purchaseId,
    required List<PurchaseReturnItemInput> returnItems,
    String refundMethod = 'CASH',
    String reason = '',
    double? customRefundAmount,
    String? returnDate,
  }) async {
    if (returnItems.isEmpty) {
      throw ArgumentError('Please select at least one item to return.');
    }
    final db = await _dbHelper.database;
    final now = DateTime.now().toIso8601String();
    final txDate = returnDate ?? now;
    return db.transaction((txn) async {
      final pRows = await txn.query(
        'purchases',
        where: 'id = ? AND is_void = 0',
        whereArgs: [purchaseId],
        limit: 1,
      );
      if (pRows.isEmpty) {
        throw StateError('Purchase not found or already voided.');
      }
      final purchase = Purchase.fromMap(pRows.first);
      final itemRows = await txn.query(
        'purchase_items',
        where: 'purchase_id = ?',
        whereArgs: [purchaseId],
      );
      final byId = {
        for (final r in itemRows) (r['id'] as int): PurchaseItem.fromMap(r),
      };
      final discountRatio = purchase.subtotal > 0
          ? purchase.totalAmount / purchase.subtotal
          : 1.0;
      var totalReturn = 0.0;
      final prepared = <PurchaseReturnItem>[];
      for (final input in returnItems) {
        if (input.quantity <= 0) continue;
        final pItem = byId[input.purchaseItemId];
        if (pItem == null) throw StateError('Purchase item not found.');
        if (input.quantity > pItem.returnableQuantity + 0.0001) {
          throw StateError(
            'Return quantity for ${pItem.productName} exceeds returnable quantity (${pItem.returnableQuantity}).',
          );
        }
        final prodRows = await txn.query(
          'products',
          columns: ['current_stock'],
          where: 'id = ?',
          whereArgs: [pItem.productId],
          limit: 1,
        );
        final avail = ((prodRows.first['current_stock'] as num?) ?? 0)
            .toDouble();
        if (avail < input.quantity) {
          throw StateError(
            'Insufficient stock for ${pItem.productName} to return. Available: $avail',
          );
        }
        final effPrice = pItem.purchasePrice * discountRatio;
        final lineTotal = effPrice * input.quantity;
        totalReturn += lineTotal;
        prepared.add(
          PurchaseReturnItem(
            purchaseItemId: pItem.id!,
            productId: pItem.productId,
            productName: pItem.productName,
            quantity: input.quantity,
            purchasePrice: effPrice,
            totalPrice: lineTotal,
          ),
        );
      }
      if (prepared.isEmpty) {
        throw ArgumentError('Please enter valid return quantities.');
      }
      final cashRefund = refundMethod == 'CASH'
          ? (customRefundAmount ?? totalReturn).clamp(0.0, totalReturn)
          : 0.0;
      final balanceCredit = (totalReturn - cashRefund).clamp(0.0, totalReturn);
      final returnNumber = await _settingsRepository
          .generateNextPurchaseReturnNumber(txn: txn);
      final purchaseReturn = PurchaseReturn(
        returnNumber: returnNumber,
        purchaseId: purchaseId,
        purchaseNumber: purchase.purchaseNumber,
        supplierId: purchase.supplierId,
        supplierName: purchase.supplierName,
        totalAmount: totalReturn,
        refundAmount: cashRefund,
        refundMethod: refundMethod,
        reason: reason.trim(),
        returnDate: txDate,
        createdAt: now,
      );
      final returnId = await txn.insert(
        'purchase_returns',
        purchaseReturn.toMap(),
      );
      final inserted = <PurchaseReturnItem>[];
      for (final item in prepared) {
        final toInsert = item.copyWith(purchaseReturnId: returnId);
        final id = await txn.insert('purchase_return_items', toInsert.toMap());
        inserted.add(toInsert.copyWith(id: id));
        final existing = byId[item.purchaseItemId]!;
        await txn.update(
          'purchase_items',
          {'returned_quantity': existing.returnedQuantity + item.quantity},
          where: 'id = ?',
          whereArgs: [item.purchaseItemId],
        );
        final prodRows = await txn.query(
          'products',
          columns: ['current_stock'],
          where: 'id = ?',
          whereArgs: [item.productId],
          limit: 1,
        );
        final prev = ((prodRows.first['current_stock'] as num?) ?? 0)
            .toDouble();
        final next = prev - item.quantity;
        await txn.update(
          'products',
          {'current_stock': next, 'updated_at': now},
          where: 'id = ?',
          whereArgs: [item.productId],
        );
        await txn.insert(
          'stock_movements',
          StockMovement(
            productId: item.productId,
            movementType: 'PURCHASE_RETURN',
            quantity: item.quantity,
            previousStock: prev,
            newStock: next,
            unitCost: item.purchasePrice,
            referenceType: 'PURCHASE_RETURN',
            referenceId: returnId,
            notes: 'Purchase Return $returnNumber (${purchase.purchaseNumber})',
            movementDate: txDate,
            createdAt: now,
          ).toMap(),
        );
      }
      if (balanceCredit > 0) {
        final suppRows = await txn.query(
          'suppliers',
          columns: ['current_balance'],
          where: 'id = ?',
          whereArgs: [purchase.supplierId],
          limit: 1,
        );
        if (suppRows.isNotEmpty) {
          final prev = ((suppRows.first['current_balance'] as num?) ?? 0)
              .toDouble();
          await txn.update(
            'suppliers',
            {'current_balance': prev - balanceCredit, 'updated_at': now},
            where: 'id = ?',
            whereArgs: [purchase.supplierId],
          );
        }
      }
      if (purchase.dueAmount > 0 && balanceCredit > 0) {
        final newDue = (purchase.dueAmount - balanceCredit).clamp(
          0.0,
          purchase.dueAmount,
        );
        await txn.update(
          'purchases',
          {
            'due_amount': newDue,
            'payment_status': newDue <= 0.01
                ? 'PAID'
                : (purchase.paidAmount > 0 ? 'PARTIAL' : 'UNPAID'),
            'updated_at': now,
          },
          where: 'id = ?',
          whereArgs: [purchaseId],
        );
      }
      if (cashRefund > 0) {
        final cash = await _cashBalance(txn);
        await txn.insert(
          'cash_transactions',
          CashTransaction(
            transactionType: 'IN',
            sourceType: 'PURCHASE_RETURN',
            referenceId: returnId,
            referenceNumber: returnNumber,
            title: 'Purchase Return $returnNumber (${purchase.purchaseNumber})',
            partyName: purchase.supplierName,
            amount: cashRefund,
            runningBalance: cash + cashRefund,
            notes: reason.trim(),
            transactionDate: txDate,
            createdAt: now,
          ).toMap(),
        );
      }
      return purchaseReturn.copyWith(id: returnId, items: inserted);
    });
  }

  Future<double> _cashBalance(Transaction txn) async {
    final rows = await txn.rawQuery(
      "SELECT COALESCE(SUM(CASE WHEN transaction_type='IN' THEN amount ELSE -amount END),0) AS balance FROM cash_transactions WHERE is_void = 0",
    );
    return ((rows.first['balance'] as num?) ?? 0).toDouble();
  }
}

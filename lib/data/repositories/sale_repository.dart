import 'package:sqflite/sqflite.dart';
import '../database/database_helper.dart';
import '../models/cash_model.dart';
import '../models/product_model.dart';
import '../models/return_model.dart';
import '../models/sale_model.dart';
import '../models/stock_movement_model.dart';
import 'settings_repository.dart';

class SaleReturnItemInput {
  final int saleItemId;
  final double quantity;
  const SaleReturnItemInput({required this.saleItemId, required this.quantity});
}

class SaleRepository {
  SaleRepository({
    DatabaseHelper? dbHelper,
    SettingsRepository? settingsRepository,
  }) : _dbHelper = dbHelper ?? DatabaseHelper.instance,
       _settingsRepository = settingsRepository ?? SettingsRepository();
  final DatabaseHelper _dbHelper;
  final SettingsRepository _settingsRepository;

  Future<Sale> createSale({
    int? customerId,
    String customerName = 'Walk-in Customer',
    required List<SaleItem> items,
    double invoiceDiscount = 0,
    required double paidAmount,
    required String paymentType,
    String notes = '',
    String? saleDate,
  }) async {
    if (items.isEmpty) {
      throw ArgumentError('Please add at least one product to the sale.');
    }
    final db = await _dbHelper.database;
    final now = DateTime.now().toIso8601String();
    final txDate = saleDate ?? now;
    return db.transaction((txn) async {
      var subtotal = 0.0, itemDiscountTotal = 0.0, totalCost = 0.0;
      final prepared = <SaleItem>[];
      for (final item in items) {
        if (item.quantity <= 0) {
          throw ArgumentError('Item quantity must be greater than zero.');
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
        if (product.currentStock < item.quantity) {
          throw StateError(
            'Insufficient stock for ${product.name}. Available: ${product.currentStock}',
          );
        }
        final lineGross = item.quantity * item.unitPrice;
        final lineDiscount = item.discountAmount.clamp(0.0, lineGross);
        final unitCost = product.avgCostPrice > 0
            ? product.avgCostPrice
            : product.purchasePrice;
        subtotal += lineGross;
        itemDiscountTotal += lineDiscount;
        totalCost += item.quantity * unitCost;
        prepared.add(
          item.copyWith(
            productName: product.name,
            unit: product.unit,
            costPrice: unitCost,
            discountAmount: lineDiscount,
            totalPrice: lineGross - lineDiscount,
          ),
        );
      }
      final net = (subtotal - itemDiscountTotal).clamp(0.0, double.infinity);
      final clampedInvDiscount = invoiceDiscount.clamp(0.0, net);
      final totalAmount = (net - clampedInvDiscount).clamp(
        0.0,
        double.infinity,
      );
      final effectivePaid = paymentType == 'CREDIT'
          ? 0.0
          : paidAmount.clamp(0.0, totalAmount);
      final dueAmount = (totalAmount - effectivePaid).clamp(0.0, totalAmount);
      if (dueAmount > 0.01 && customerId == null) {
        throw ArgumentError(
          'Please select a customer for Credit or Partial payment sales.',
        );
      }
      final status = dueAmount <= 0.01
          ? 'PAID'
          : (effectivePaid > 0 ? 'PARTIAL' : 'CREDIT');
      // The customers table is the source of truth for the name snapshot:
      // a sale with a customer_id must never be stored as 'Walk-in'.
      var resolvedCustomerName = customerName.trim();
      if (customerId != null) {
        final cRows = await txn.query(
          'customers',
          columns: ['name'],
          where: 'id = ?',
          whereArgs: [customerId],
          limit: 1,
        );
        if (cRows.isEmpty) throw StateError('Selected customer not found.');
        resolvedCustomerName = (cRows.first['name'] as String? ?? '').trim();
      }
      final invoiceNumber = await _settingsRepository.generateNextInvoiceNumber(
        txn: txn,
      );
      final sale = Sale(
        invoiceNumber: invoiceNumber,
        customerId: customerId,
        customerName: resolvedCustomerName.isEmpty
            ? 'Walk-in Customer'
            : resolvedCustomerName,
        subtotal: subtotal,
        itemDiscountTotal: itemDiscountTotal,
        invoiceDiscount: clampedInvDiscount,
        totalAmount: totalAmount,
        totalCost: totalCost,
        paidAmount: effectivePaid,
        dueAmount: dueAmount,
        paymentType: paymentType,
        paymentStatus: status,
        notes: notes.trim(),
        saleDate: txDate,
        createdAt: now,
        updatedAt: now,
      );
      final saleId = await txn.insert('sales', sale.toMap());
      final inserted = <SaleItem>[];
      for (final item in prepared) {
        final toInsert = item.copyWith(saleId: saleId);
        final itemId = await txn.insert('sale_items', toInsert.toMap());
        inserted.add(toInsert.copyWith(id: itemId));
        final rows = await txn.query(
          'products',
          columns: ['current_stock'],
          where: 'id = ?',
          whereArgs: [item.productId],
          limit: 1,
        );
        final prev = ((rows.first['current_stock'] as num?) ?? 0).toDouble();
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
            movementType: 'OUT',
            quantity: item.quantity,
            previousStock: prev,
            newStock: next,
            unitCost: item.costPrice,
            referenceType: 'SALE',
            referenceId: saleId,
            notes: 'Sale $invoiceNumber',
            movementDate: txDate,
            createdAt: now,
          ).toMap(),
        );
      }
      if (dueAmount > 0.01 && customerId != null) {
        final rows = await txn.query(
          'customers',
          columns: ['current_balance'],
          where: 'id = ?',
          whereArgs: [customerId],
          limit: 1,
        );
        if (rows.isEmpty) throw StateError('Selected customer not found.');
        final prev = ((rows.first['current_balance'] as num?) ?? 0).toDouble();
        await txn.update(
          'customers',
          {'current_balance': prev + dueAmount, 'updated_at': now},
          where: 'id = ?',
          whereArgs: [customerId],
        );
      }
      if (effectivePaid > 0) {
        final cash = await _cashBalance(txn);
        await txn.insert(
          'cash_transactions',
          CashTransaction(
            transactionType: 'IN',
            sourceType: 'SALE',
            referenceId: saleId,
            referenceNumber: invoiceNumber,
            title: 'Sale $invoiceNumber',
            partyName: sale.customerName,
            amount: effectivePaid,
            runningBalance: cash + effectivePaid,
            notes: notes.trim(),
            transactionDate: txDate,
            createdAt: now,
          ).toMap(),
        );
      }
      return sale.copyWith(id: saleId, items: inserted);
    });
  }

  /// Sale with the live customer name (by customer_id) when available,
  /// falling back to the stored snapshot. Fixes display of older sales
  /// whose snapshot was wrongly saved as 'Walk-in Customer'.
  Sale _saleWithLiveName(
    Map<String, Object?> row, {
    List<SaleItem> items = const [],
  }) {
    final sale = Sale.fromMap(row, items: items);
    final live = (row['live_customer_name'] as String?)?.trim() ?? '';
    if (sale.customerId != null && live.isNotEmpty) {
      return sale.copyWith(customerName: live);
    }
    return sale;
  }

  Future<List<Sale>> getSales({
    String? searchQuery,
    DateTime? startDate,
    DateTime? endDate,
    String? paymentStatus,
    int? customerId,
    bool includeVoid = false,
    int limit = 200,
  }) async {
    final db = await _dbHelper.database;
    final conds = <String>[];
    final args = <dynamic>[];
    if (!includeVoid) conds.add('s.is_void = 0');
    if (customerId != null) {
      conds.add('s.customer_id = ?');
      args.add(customerId);
    }
    if (paymentStatus != null && paymentStatus.isNotEmpty) {
      conds.add('s.payment_status = ?');
      args.add(paymentStatus);
    }
    if (startDate != null) {
      conds.add('s.sale_date >= ?');
      args.add(
        DateTime(
          startDate.year,
          startDate.month,
          startDate.day,
        ).toIso8601String(),
      );
    }
    if (endDate != null) {
      conds.add('s.sale_date <= ?');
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
      conds.add(
        '(s.invoice_number LIKE ? OR s.customer_name LIKE ? OR c.name LIKE ?)',
      );
      args.addAll([q, q, q]);
    }
    final where = conds.isEmpty ? '' : 'WHERE ${conds.join(' AND ')}';
    final rows = await db.rawQuery(
      'SELECT s.*, c.name AS live_customer_name FROM sales s '
      'LEFT JOIN customers c ON c.id = s.customer_id '
      '$where ORDER BY s.sale_date DESC, s.id DESC LIMIT ?',
      [...args, limit],
    );
    return rows.map(_saleWithLiveName).toList();
  }

  Future<Sale?> getSaleDetails(int saleId) async {
    final db = await _dbHelper.database;
    final rows = await db.rawQuery(
      'SELECT s.*, c.name AS live_customer_name FROM sales s '
      'LEFT JOIN customers c ON c.id = s.customer_id '
      'WHERE s.id = ? LIMIT 1',
      [saleId],
    );
    if (rows.isEmpty) return null;
    final itemRows = await db.query(
      'sale_items',
      where: 'sale_id = ?',
      whereArgs: [saleId],
      orderBy: 'id ASC',
    );
    return _saleWithLiveName(
      rows.first,
      items: itemRows.map(SaleItem.fromMap).toList(),
    );
  }

  Future<List<SaleReturn>> getSaleReturnsForSale(int saleId) async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      'sale_returns',
      where: 'sale_id = ?',
      whereArgs: [saleId],
      orderBy: 'return_date DESC, id DESC',
    );
    final result = <SaleReturn>[];
    for (final row in rows) {
      final itemRows = await db.query(
        'sale_return_items',
        where: 'sale_return_id = ?',
        whereArgs: [row['id']],
      );
      result.add(
        SaleReturn.fromMap(
          row,
          items: itemRows.map(SaleReturnItem.fromMap).toList(),
        ),
      );
    }
    return result;
  }

  Future<SaleReturn> createSaleReturn({
    required int saleId,
    required List<SaleReturnItemInput> returnItems,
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
      final saleRows = await txn.query(
        'sales',
        where: 'id = ? AND is_void = 0',
        whereArgs: [saleId],
        limit: 1,
      );
      if (saleRows.isEmpty)
        throw StateError('Sale not found or already voided.');
      final sale = Sale.fromMap(saleRows.first);
      final itemRows = await txn.query(
        'sale_items',
        where: 'sale_id = ?',
        whereArgs: [saleId],
      );
      final byId = {
        for (final r in itemRows) (r['id'] as int): SaleItem.fromMap(r),
      };
      final netItems = sale.subtotal - sale.itemDiscountTotal;
      final ratio = netItems > 0 ? sale.totalAmount / netItems : 1.0;
      var totalReturn = 0.0;
      final prepared = <SaleReturnItem>[];
      for (final input in returnItems) {
        if (input.quantity <= 0) continue;
        final saleItem = byId[input.saleItemId];
        if (saleItem == null) throw StateError('Sale item not found.');
        if (input.quantity > saleItem.returnableQuantity + 0.0001) {
          throw StateError(
            'Return quantity for ${saleItem.productName} exceeds returnable quantity (${saleItem.returnableQuantity}).',
          );
        }
        final effPrice = (saleItem.totalPrice / saleItem.quantity) * ratio;
        final lineTotal = effPrice * input.quantity;
        totalReturn += lineTotal;
        prepared.add(
          SaleReturnItem(
            saleItemId: saleItem.id!,
            productId: saleItem.productId,
            productName: saleItem.productName,
            quantity: input.quantity,
            unitPrice: effPrice,
            costPrice: saleItem.costPrice,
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
          .generateNextSaleReturnNumber(txn: txn);
      var returnCustomerName = sale.customerName;
      if (sale.customerId != null) {
        final cRows = await txn.query(
          'customers',
          columns: ['name'],
          where: 'id = ?',
          whereArgs: [sale.customerId],
          limit: 1,
        );
        final live = cRows.isEmpty
            ? ''
            : (cRows.first['name'] as String? ?? '').trim();
        if (live.isNotEmpty) returnCustomerName = live;
      }
      final saleReturn = SaleReturn(
        returnNumber: returnNumber,
        saleId: saleId,
        invoiceNumber: sale.invoiceNumber,
        customerId: sale.customerId,
        customerName: returnCustomerName,
        totalAmount: totalReturn,
        refundAmount: cashRefund,
        refundMethod: refundMethod,
        reason: reason.trim(),
        returnDate: txDate,
        createdAt: now,
      );
      final returnId = await txn.insert('sale_returns', saleReturn.toMap());
      final inserted = <SaleReturnItem>[];
      for (final item in prepared) {
        final toInsert = item.copyWith(saleReturnId: returnId);
        final id = await txn.insert('sale_return_items', toInsert.toMap());
        inserted.add(toInsert.copyWith(id: id));
        final existing = byId[item.saleItemId]!;
        await txn.update(
          'sale_items',
          {'returned_quantity': existing.returnedQuantity + item.quantity},
          where: 'id = ?',
          whereArgs: [item.saleItemId],
        );
        final rows = await txn.query(
          'products',
          columns: ['current_stock'],
          where: 'id = ?',
          whereArgs: [item.productId],
          limit: 1,
        );
        final prev = ((rows.first['current_stock'] as num?) ?? 0).toDouble();
        final next = prev + item.quantity;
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
            movementType: 'SALE_RETURN',
            quantity: item.quantity,
            previousStock: prev,
            newStock: next,
            unitCost: item.costPrice,
            referenceType: 'SALE_RETURN',
            referenceId: returnId,
            notes: 'Sale Return $returnNumber (${sale.invoiceNumber})',
            movementDate: txDate,
            createdAt: now,
          ).toMap(),
        );
      }
      if (sale.customerId != null && balanceCredit > 0) {
        final rows = await txn.query(
          'customers',
          columns: ['current_balance'],
          where: 'id = ?',
          whereArgs: [sale.customerId],
          limit: 1,
        );
        if (rows.isNotEmpty) {
          final prev = ((rows.first['current_balance'] as num?) ?? 0)
              .toDouble();
          await txn.update(
            'customers',
            {'current_balance': prev - balanceCredit, 'updated_at': now},
            where: 'id = ?',
            whereArgs: [sale.customerId],
          );
        }
      }
      if (sale.dueAmount > 0 && balanceCredit > 0) {
        final newDue = (sale.dueAmount - balanceCredit).clamp(
          0.0,
          sale.dueAmount,
        );
        await txn.update(
          'sales',
          {
            'due_amount': newDue,
            'payment_status': newDue <= 0.01
                ? 'PAID'
                : (sale.paidAmount > 0 ? 'PARTIAL' : 'CREDIT'),
            'updated_at': now,
          },
          where: 'id = ?',
          whereArgs: [saleId],
        );
      }
      if (cashRefund > 0) {
        final cash = await _cashBalance(txn);
        await txn.insert(
          'cash_transactions',
          CashTransaction(
            transactionType: 'OUT',
            sourceType: 'SALE_RETURN',
            referenceId: returnId,
            referenceNumber: returnNumber,
            title: 'Refund $returnNumber (${sale.invoiceNumber})',
            partyName: sale.customerName,
            amount: cashRefund,
            runningBalance: cash - cashRefund,
            notes: reason.trim(),
            transactionDate: txDate,
            createdAt: now,
          ).toMap(),
        );
      }
      return saleReturn.copyWith(id: returnId, items: inserted);
    });
  }

  Future<void> voidSale(int saleId, {String reason = 'Voided'}) async {
    final db = await _dbHelper.database;
    final now = DateTime.now().toIso8601String();
    await db.transaction((txn) async {
      final rows = await txn.query(
        'sales',
        where: 'id = ? AND is_void = 0',
        whereArgs: [saleId],
        limit: 1,
      );
      if (rows.isEmpty) throw StateError('Sale not found or already voided.');
      final sale = Sale.fromMap(rows.first);
      final itemRows = await txn.query(
        'sale_items',
        where: 'sale_id = ?',
        whereArgs: [saleId],
      );
      for (final row in itemRows) {
        final item = SaleItem.fromMap(row);
        final qty = item.returnableQuantity;
        if (qty > 0) {
          final pRows = await txn.query(
            'products',
            columns: ['current_stock'],
            where: 'id = ?',
            whereArgs: [item.productId],
            limit: 1,
          );
          final prev = ((pRows.first['current_stock'] as num?) ?? 0).toDouble();
          final next = prev + qty;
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
              movementType: 'ADJUSTMENT',
              quantity: qty,
              previousStock: prev,
              newStock: next,
              unitCost: item.costPrice,
              referenceType: 'SALE_VOID',
              referenceId: saleId,
              notes: 'Voided ${sale.invoiceNumber}: $reason',
              movementDate: now,
              createdAt: now,
            ).toMap(),
          );
        }
      }
      if (sale.customerId != null && sale.dueAmount > 0) {
        final rows2 = await txn.query(
          'customers',
          columns: ['current_balance'],
          where: 'id = ?',
          whereArgs: [sale.customerId],
          limit: 1,
        );
        if (rows2.isNotEmpty) {
          final prev = ((rows2.first['current_balance'] as num?) ?? 0)
              .toDouble();
          await txn.update(
            'customers',
            {'current_balance': prev - sale.dueAmount, 'updated_at': now},
            where: 'id = ?',
            whereArgs: [sale.customerId],
          );
        }
      }
      await txn.update(
        'cash_transactions',
        {'is_void': 1},
        where: "source_type = 'SALE' AND reference_id = ?",
        whereArgs: [saleId],
      );
      await txn.update(
        'sales',
        {
          'is_void': 1,
          'notes': '${sale.notes} [VOID: $reason]'.trim(),
          'updated_at': now,
        },
        where: 'id = ?',
        whereArgs: [saleId],
      );
    });
  }

  Future<double> _cashBalance(Transaction txn) async {
    final rows = await txn.rawQuery(
      "SELECT COALESCE(SUM(CASE WHEN transaction_type='IN' THEN amount ELSE -amount END),0) AS balance FROM cash_transactions WHERE is_void = 0",
    );
    return ((rows.first['balance'] as num?) ?? 0).toDouble();
  }
}

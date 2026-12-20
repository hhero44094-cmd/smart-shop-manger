import 'package:sqflite/sqflite.dart';
import '../database/database_helper.dart';
import '../models/cash_model.dart';
import '../models/payment_model.dart';
import '../models/supplier_model.dart';
import 'settings_repository.dart';

class SupplierLedgerEntry {
  final String entryType;
  final int? referenceId;
  final String title;
  final String subtitle;
  final String date;
  final double debit;
  final double credit;
  final double runningBalance;
  const SupplierLedgerEntry({
    required this.entryType,
    this.referenceId,
    required this.title,
    this.subtitle = '',
    required this.date,
    this.debit = 0,
    this.credit = 0,
    required this.runningBalance,
  });
}

class SupplierLedgerSummary {
  final SupplierModel supplier;
  final double totalPurchases;
  final double totalPaid;
  final double totalDebit;
  final double totalCredit;
  final double balancePayable;
  final List<SupplierLedgerEntry> entries;
  const SupplierLedgerSummary({
    required this.supplier,
    required this.totalPurchases,
    required this.totalPaid,
    required this.totalDebit,
    required this.totalCredit,
    required this.balancePayable,
    required this.entries,
  });
}

class SupplierRepository {
  SupplierRepository({
    DatabaseHelper? dbHelper,
    SettingsRepository? settingsRepository,
  }) : _dbHelper = dbHelper ?? DatabaseHelper.instance,
       _settingsRepository = settingsRepository ?? SettingsRepository();
  final DatabaseHelper _dbHelper;
  final SettingsRepository _settingsRepository;

  Future<List<SupplierModel>> getSuppliers({
    String? searchQuery,
    bool activeOnly = true,
    bool withPayableOnly = false,
  }) async {
    final db = await _dbHelper.database;
    final conds = <String>[];
    final args = <dynamic>[];
    if (activeOnly) conds.add('is_active = 1');
    if (withPayableOnly) conds.add('current_balance > 0');
    if (searchQuery != null && searchQuery.trim().isNotEmpty) {
      final q = '%${searchQuery.trim()}%';
      conds.add(
        '(company_name LIKE ? OR contact_person LIKE ? OR phone LIKE ?)',
      );
      args.addAll([q, q, q]);
    }
    final where = conds.isEmpty ? '' : 'WHERE ${conds.join(' AND ')}';
    final rows = await db.rawQuery(
      'SELECT * FROM suppliers $where ORDER BY current_balance DESC, company_name ASC',
      args,
    );
    return rows.map(SupplierModel.fromMap).toList();
  }

  Future<SupplierModel?> getSupplierById(int id) async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      'suppliers',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    return rows.isEmpty ? null : SupplierModel.fromMap(rows.first);
  }

  Future<SupplierModel> createSupplier(SupplierModel supplier) async {
    final db = await _dbHelper.database;
    final now = DateTime.now().toIso8601String();
    final name = supplier.companyName.trim();
    if (name.isEmpty) {
      throw ArgumentError('Supplier company name is required.');
    }
    final toInsert = supplier.copyWith(
      companyName: name,
      currentBalance: supplier.openingBalance,
      createdAt: supplier.createdAt.isEmpty ? now : supplier.createdAt,
      updatedAt: now,
    );
    final id = await db.insert('suppliers', toInsert.toMap());
    return toInsert.copyWith(id: id);
  }

  Future<SupplierModel> updateSupplier(SupplierModel supplier) async {
    if (supplier.id == null) {
      throw ArgumentError('Supplier ID is required for update.');
    }
    final db = await _dbHelper.database;
    final now = DateTime.now().toIso8601String();
    return db.transaction((txn) async {
      final rows = await txn.query(
        'suppliers',
        where: 'id = ?',
        whereArgs: [supplier.id],
        limit: 1,
      );
      if (rows.isEmpty) throw StateError('Supplier not found.');
      final existing = SupplierModel.fromMap(rows.first);
      final adjusted =
          existing.currentBalance +
          (supplier.openingBalance - existing.openingBalance);
      final updated = supplier.copyWith(
        companyName: supplier.companyName.trim(),
        currentBalance: adjusted,
        updatedAt: now,
      );
      await txn.update(
        'suppliers',
        updated.toMap(),
        where: 'id = ?',
        whereArgs: [supplier.id],
      );
      return updated;
    });
  }

  Future<Map<String, dynamic>> getPayablesSummary() async {
    final db = await _dbHelper.database;
    final rows = await db.rawQuery(
      'SELECT COUNT(*) AS total_suppliers, '
      'COALESCE(SUM(CASE WHEN current_balance > 0 THEN current_balance ELSE 0 END),0) AS total_payable, '
      'COALESCE(SUM(CASE WHEN current_balance > 0 THEN 1 ELSE 0 END),0) AS pending_count '
      'FROM suppliers WHERE is_active = 1',
    );
    final r = rows.first;
    return {
      'total_suppliers': (r['total_suppliers'] as int?) ?? 0,
      'total_payable': ((r['total_payable'] as num?) ?? 0).toDouble(),
      'pending_count': (r['pending_count'] as int?) ?? 0,
    };
  }

  Future<List<SupplierPayment>> getSupplierPayments(int supplierId) async {
    final db = await _dbHelper.database;
    final rows = await db.rawQuery(
      'SELECT sp.*, s.company_name AS supplier_name FROM supplier_payments sp '
      'INNER JOIN suppliers s ON sp.supplier_id = s.id '
      'WHERE sp.supplier_id = ? AND sp.is_void = 0 '
      'ORDER BY sp.payment_date DESC, sp.id DESC',
      [supplierId],
    );
    return rows.map(SupplierPayment.fromMap).toList();
  }

  Future<SupplierLedgerSummary> getSupplierLedger(int supplierId) async {
    final db = await _dbHelper.database;
    final supplier = await getSupplierById(supplierId);
    if (supplier == null) throw StateError('Supplier not found.');
    final purchases = await db.query(
      'purchases',
      where: 'supplier_id = ? AND is_void = 0',
      whereArgs: [supplierId],
      orderBy: 'purchase_date ASC, id ASC',
    );
    final payments = await db.query(
      'supplier_payments',
      where: 'supplier_id = ? AND is_void = 0',
      whereArgs: [supplierId],
      orderBy: 'payment_date ASC, id ASC',
    );
    final returns = await db.query(
      'purchase_returns',
      where: 'supplier_id = ?',
      whereArgs: [supplierId],
      orderBy: 'return_date ASC, id ASC',
    );
    final events = <Map<String, dynamic>>[];
    if (supplier.openingBalance != 0) {
      events.add({
        'type': 'OPENING',
        'id': null,
        'date': supplier.createdAt,
        'title': 'Opening Balance',
        'subtitle': '',
        'debit': supplier.openingBalance > 0 ? supplier.openingBalance : 0.0,
        'credit': supplier.openingBalance < 0
            ? supplier.openingBalance.abs()
            : 0.0,
        'sort': 0,
      });
    }
    var totalPurchases = 0.0, paidAtPurchase = 0.0, paymentsTotal = 0.0;
    for (final p in purchases) {
      final total = ((p['total_amount'] as num?) ?? 0).toDouble();
      final paid = ((p['paid_amount'] as num?) ?? 0).toDouble();
      totalPurchases += total;
      paidAtPurchase += paid;
      events.add({
        'type': 'PURCHASE',
        'id': p['id'],
        'date': p['purchase_date'],
        'title': 'Purchase ${p['purchase_number']}',
        'subtitle': paid > 0
            ? 'Paid at purchase: ${paid.toStringAsFixed(0)}'
            : 'Credit',
        'debit': total,
        'credit': paid,
        'sort': 1,
      });
    }
    for (final sp in payments) {
      final amount = ((sp['amount'] as num?) ?? 0).toDouble();
      paymentsTotal += amount;
      events.add({
        'type': 'PAYMENT',
        'id': sp['id'],
        'date': sp['payment_date'],
        'title': 'Payment Made',
        'subtitle': '${sp['receipt_number']} - ${sp['payment_method']}',
        'debit': 0.0,
        'credit': amount,
        'sort': 2,
      });
    }
    for (final r in returns) {
      final total = ((r['total_amount'] as num?) ?? 0).toDouble();
      final refund = ((r['refund_amount'] as num?) ?? 0).toDouble();
      final reduction = total - refund;
      if (reduction > 0) {
        events.add({
          'type': 'PURCHASE_RETURN',
          'id': r['id'],
          'date': r['return_date'],
          'title': 'Purchase Return ${r['return_number']}',
          'subtitle': 'Ref: ${r['purchase_number']}',
          'debit': 0.0,
          'credit': reduction,
          'sort': 3,
        });
      }
    }
    events.sort((a, b) {
      final c = (a['date'] as String).compareTo(b['date'] as String);
      return c != 0 ? c : (a['sort'] as int).compareTo(b['sort'] as int);
    });
    var running = 0.0, totalDebit = 0.0, totalCredit = 0.0;
    final entries = <SupplierLedgerEntry>[];
    for (final e in events) {
      final d = e['debit'] as double, cr = e['credit'] as double;
      running += d - cr;
      totalDebit += d;
      totalCredit += cr;
      entries.add(
        SupplierLedgerEntry(
          entryType: e['type'] as String,
          referenceId: e['id'] as int?,
          title: e['title'] as String,
          subtitle: e['subtitle'] as String,
          date: e['date'] as String,
          debit: d,
          credit: cr,
          runningBalance: running,
        ),
      );
    }
    return SupplierLedgerSummary(
      supplier: supplier,
      totalPurchases: totalPurchases,
      totalPaid: paidAtPurchase + paymentsTotal,
      totalDebit: totalDebit,
      totalCredit: totalCredit,
      balancePayable: supplier.currentBalance,
      entries: entries.reversed.toList(),
    );
  }

  Future<SupplierPayment> makePayment({
    required int supplierId,
    required double amount,
    String paymentMethod = 'CASH',
    int? purchaseId,
    String notes = '',
    String? paymentDate,
  }) async {
    if (amount <= 0) {
      throw ArgumentError('Payment amount must be greater than zero.');
    }
    final db = await _dbHelper.database;
    final now = DateTime.now().toIso8601String();
    final txDate = paymentDate ?? now;
    return db.transaction((txn) async {
      final rows = await txn.query(
        'suppliers',
        where: 'id = ?',
        whereArgs: [supplierId],
        limit: 1,
      );
      if (rows.isEmpty) throw StateError('Supplier not found.');
      final supplier = SupplierModel.fromMap(rows.first);
      final prev = supplier.currentBalance;
      final remaining = prev - amount;
      final receipt = await _settingsRepository.generateNextReceiptNumber(
        txn: txn,
      );
      final payment = SupplierPayment(
        receiptNumber: receipt,
        supplierId: supplierId,
        supplierName: supplier.companyName,
        purchaseId: purchaseId,
        amount: amount,
        previousBalance: prev,
        remainingBalance: remaining,
        paymentMethod: paymentMethod,
        notes: notes.trim(),
        paymentDate: txDate,
        createdAt: now,
      );
      final paymentId = await txn.insert('supplier_payments', payment.toMap());
      await txn.update(
        'suppliers',
        {'current_balance': remaining, 'updated_at': now},
        where: 'id = ?',
        whereArgs: [supplierId],
      );
      if (purchaseId != null) {
        final pRows = await txn.query(
          'purchases',
          where: 'id = ? AND is_void = 0',
          whereArgs: [purchaseId],
          limit: 1,
        );
        if (pRows.isNotEmpty) {
          final due = ((pRows.first['due_amount'] as num?) ?? 0).toDouble();
          final paid = ((pRows.first['paid_amount'] as num?) ?? 0).toDouble();
          final applied = amount > due ? due : amount;
          final newDue = (due - applied).clamp(0.0, double.infinity);
          await txn.update(
            'purchases',
            {
              'paid_amount': paid + applied,
              'due_amount': newDue,
              'payment_status': newDue <= 0.01 ? 'PAID' : 'PARTIAL',
              'updated_at': now,
            },
            where: 'id = ?',
            whereArgs: [purchaseId],
          );
        }
      }
      if (paymentMethod == 'CASH') {
        final cash = await _cashBalance(txn);
        await txn.insert(
          'cash_transactions',
          CashTransaction(
            transactionType: 'OUT',
            sourceType: 'SUPPLIER_PAYMENT',
            referenceId: paymentId,
            referenceNumber: receipt,
            title: 'Paid to ${supplier.companyName}',
            partyName: supplier.companyName,
            amount: amount,
            runningBalance: cash - amount,
            notes: notes.trim(),
            transactionDate: txDate,
            createdAt: now,
          ).toMap(),
        );
      }
      return payment.copyWith(id: paymentId);
    });
  }

  Future<double> _cashBalance(Transaction txn) async {
    final rows = await txn.rawQuery(
      "SELECT COALESCE(SUM(CASE WHEN transaction_type='IN' THEN amount ELSE -amount END),0) AS balance FROM cash_transactions WHERE is_void = 0",
    );
    return ((rows.first['balance'] as num?) ?? 0).toDouble();
  }
}

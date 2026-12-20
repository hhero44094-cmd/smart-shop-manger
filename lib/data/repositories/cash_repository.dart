import 'package:intl/intl.dart';
import 'package:sqflite/sqflite.dart';
import '../database/database_helper.dart';
import '../models/cash_model.dart';

class DailyCashSummary {
  final String dateKey;
  final double openingCash;
  final double totalCashSales;
  final double cashFromCustomers;
  final double totalExpenses;
  final double cashToSuppliers;
  final double otherCashIn;
  final double otherCashOut;
  final double totalCashIn;
  final double totalCashOut;
  final double netCashFlow;
  final double expectedClosingCash;
  final CashClosing? existingClosing;
  const DailyCashSummary({
    required this.dateKey,
    required this.openingCash,
    required this.totalCashSales,
    required this.cashFromCustomers,
    required this.totalExpenses,
    required this.cashToSuppliers,
    required this.otherCashIn,
    required this.otherCashOut,
    required this.totalCashIn,
    required this.totalCashOut,
    required this.netCashFlow,
    required this.expectedClosingCash,
    this.existingClosing,
  });
}

class CashRepository {
  CashRepository({DatabaseHelper? dbHelper})
    : _dbHelper = dbHelper ?? DatabaseHelper.instance;
  final DatabaseHelper _dbHelper;

  Future<double> getCashInHand() async {
    final db = await _dbHelper.database;
    final rows = await db.rawQuery(
      "SELECT COALESCE(SUM(CASE WHEN transaction_type='IN' THEN amount ELSE -amount END),0) AS balance FROM cash_transactions WHERE is_void = 0",
    );
    return ((rows.first['balance'] as num?) ?? 0).toDouble();
  }

  Future<CashTransaction> addManualCashTransaction({
    required String transactionType,
    required String title,
    required double amount,
    String sourceType = '',
    String partyName = '',
    String notes = '',
    String? transactionDate,
  }) async {
    if (amount <= 0) throw ArgumentError('Amount must be greater than zero.');
    if (transactionType != 'IN' && transactionType != 'OUT') {
      throw ArgumentError('Invalid cash transaction type.');
    }
    if (title.trim().isEmpty) {
      throw ArgumentError('Description title is required.');
    }
    final db = await _dbHelper.database;
    final now = DateTime.now().toIso8601String();
    final txDate = transactionDate ?? now;
    return db.transaction((txn) async {
      final current = await _cashBalance(txn);
      final entry = CashTransaction(
        transactionType: transactionType,
        sourceType: sourceType.isNotEmpty
            ? sourceType
            : (transactionType == 'IN' ? 'MANUAL_IN' : 'MANUAL_OUT'),
        title: title.trim(),
        partyName: partyName.trim(),
        amount: amount,
        runningBalance: transactionType == 'IN'
            ? current + amount
            : current - amount,
        notes: notes.trim(),
        transactionDate: txDate,
        createdAt: now,
      );
      final id = await txn.insert('cash_transactions', entry.toMap());
      return entry.copyWith(id: id);
    });
  }

  Future<List<CashTransaction>> getCashTransactions({
    String? searchQuery,
    DateTime? startDate,
    DateTime? endDate,
    String? transactionType,
    int limit = 200,
  }) async {
    final db = await _dbHelper.database;
    final conds = <String>['is_void = 0'];
    final args = <dynamic>[];
    if (transactionType == 'IN' || transactionType == 'OUT') {
      conds.add('transaction_type = ?');
      args.add(transactionType);
    }
    if (startDate != null) {
      conds.add('transaction_date >= ?');
      args.add(
        DateTime(
          startDate.year,
          startDate.month,
          startDate.day,
        ).toIso8601String(),
      );
    }
    if (endDate != null) {
      conds.add('transaction_date <= ?');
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
        '(title LIKE ? OR party_name LIKE ? OR reference_number LIKE ? OR notes LIKE ?)',
      );
      args.addAll([q, q, q, q]);
    }
    final rows = await db.rawQuery(
      'SELECT * FROM cash_transactions WHERE ${conds.join(' AND ')} ORDER BY transaction_date DESC, id DESC LIMIT ?',
      [...args, limit],
    );
    return rows.map(CashTransaction.fromMap).toList();
  }

  Future<List<Map<String, dynamic>>> getWeeklyCashFlow(int days) async {
    final db = await _dbHelper.database;
    final now = DateTime.now();
    final result = <Map<String, dynamic>>[];
    for (var i = days - 1; i >= 0; i--) {
      final day = DateTime(
        now.year,
        now.month,
        now.day,
      ).subtract(Duration(days: i));
      final start = day.toIso8601String();
      final end = DateTime(
        day.year,
        day.month,
        day.day,
        23,
        59,
        59,
        999,
      ).toIso8601String();
      final rows = await db.rawQuery(
        "SELECT COALESCE(SUM(CASE WHEN transaction_type='IN' THEN amount ELSE 0 END),0) AS cash_in, "
        "COALESCE(SUM(CASE WHEN transaction_type='OUT' THEN amount ELSE 0 END),0) AS cash_out "
        'FROM cash_transactions WHERE is_void = 0 AND transaction_date >= ? AND transaction_date <= ?',
        [start, end],
      );
      result.add({
        'date': day,
        'label': DateFormat('EEE').format(day),
        'cash_in': ((rows.first['cash_in'] as num?) ?? 0).toDouble(),
        'cash_out': ((rows.first['cash_out'] as num?) ?? 0).toDouble(),
      });
    }
    return result;
  }

  Future<DailyCashSummary> getDailyCashSummary(DateTime date) async {
    final db = await _dbHelper.database;
    final dateKey = DateFormat('yyyy-MM-dd').format(date);
    final startIso = DateTime(
      date.year,
      date.month,
      date.day,
    ).toIso8601String();
    final endIso = DateTime(
      date.year,
      date.month,
      date.day,
      23,
      59,
      59,
      999,
    ).toIso8601String();
    final openingRows = await db.rawQuery(
      "SELECT COALESCE(SUM(CASE WHEN transaction_type='IN' THEN amount ELSE -amount END),0) AS opening_cash FROM cash_transactions WHERE is_void = 0 AND transaction_date < ?",
      [startIso],
    );
    final opening = ((openingRows.first['opening_cash'] as num?) ?? 0)
        .toDouble();
    final dayRows = await db.rawQuery(
      "SELECT "
      "COALESCE(SUM(CASE WHEN transaction_type='IN' AND source_type='SALE' THEN amount ELSE 0 END),0) AS cash_sales, "
      "COALESCE(SUM(CASE WHEN transaction_type='IN' AND source_type='CUSTOMER_PAYMENT' THEN amount ELSE 0 END),0) AS customer_payments, "
      "COALESCE(SUM(CASE WHEN transaction_type='IN' AND source_type NOT IN ('SALE','CUSTOMER_PAYMENT') THEN amount ELSE 0 END),0) AS other_in, "
      "COALESCE(SUM(CASE WHEN transaction_type='OUT' AND source_type='EXPENSE' THEN amount ELSE 0 END),0) AS expenses, "
      "COALESCE(SUM(CASE WHEN transaction_type='OUT' AND source_type IN ('PURCHASE','SUPPLIER_PAYMENT') THEN amount ELSE 0 END),0) AS supplier_out, "
      "COALESCE(SUM(CASE WHEN transaction_type='OUT' AND source_type NOT IN ('EXPENSE','PURCHASE','SUPPLIER_PAYMENT') THEN amount ELSE 0 END),0) AS other_out "
      'FROM cash_transactions WHERE is_void = 0 AND transaction_date >= ? AND transaction_date <= ?',
      [startIso, endIso],
    );
    final r = dayRows.first;
    double v(String k) => ((r[k] as num?) ?? 0).toDouble();
    final cashSales = v('cash_sales');
    final customerPayments = v('customer_payments');
    final otherIn = v('other_in');
    final expenses = v('expenses');
    final supplierOut = v('supplier_out');
    final otherOut = v('other_out');
    final totalIn = cashSales + customerPayments + otherIn;
    final totalOut = expenses + supplierOut + otherOut;
    final closingRows = await db.query(
      'cash_closings',
      where: 'closing_date = ?',
      whereArgs: [dateKey],
      limit: 1,
    );
    return DailyCashSummary(
      dateKey: dateKey,
      openingCash: opening,
      totalCashSales: cashSales,
      cashFromCustomers: customerPayments,
      totalExpenses: expenses,
      cashToSuppliers: supplierOut,
      otherCashIn: otherIn,
      otherCashOut: otherOut,
      totalCashIn: totalIn,
      totalCashOut: totalOut,
      netCashFlow: totalIn - totalOut,
      expectedClosingCash: opening + totalIn - totalOut,
      existingClosing: closingRows.isNotEmpty
          ? CashClosing.fromMap(closingRows.first)
          : null,
    );
  }

  Future<CashClosing?> getCashClosingForDate(DateTime date) async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      'cash_closings',
      where: 'closing_date = ?',
      whereArgs: [DateFormat('yyyy-MM-dd').format(date)],
      limit: 1,
    );
    return rows.isEmpty ? null : CashClosing.fromMap(rows.first);
  }

  Future<CashClosing> saveDailyCashClosing({
    required DateTime date,
    required double actualCashCounted,
    String notes = '',
  }) async {
    if (actualCashCounted < 0) {
      throw ArgumentError('Counted cash cannot be negative.');
    }
    final summary = await getDailyCashSummary(date);
    if (summary.existingClosing != null && summary.existingClosing!.isLocked) {
      throw StateError(
        'Cash closing for ${summary.dateKey} is already closed and locked.',
      );
    }
    final db = await _dbHelper.database;
    final closing = CashClosing(
      closingDate: summary.dateKey,
      openingCash: summary.openingCash,
      totalCashSales: summary.totalCashSales,
      cashFromCustomers: summary.cashFromCustomers,
      totalExpenses: summary.totalExpenses,
      cashToSuppliers: summary.cashToSuppliers,
      otherCashIn: summary.otherCashIn,
      otherCashOut: summary.otherCashOut,
      expectedClosingCash: summary.expectedClosingCash,
      actualCashCounted: actualCashCounted,
      difference: actualCashCounted - summary.expectedClosingCash,
      notes: notes.trim(),
      isLocked: true,
      createdAt: DateTime.now().toIso8601String(),
    );
    final id = await db.insert('cash_closings', closing.toMap());
    return closing.copyWith(id: id);
  }

  Future<List<CashClosing>> getRecentCashClosings({int limit = 30}) async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      'cash_closings',
      orderBy: 'closing_date DESC',
      limit: limit,
    );
    return rows.map(CashClosing.fromMap).toList();
  }

  Future<double> _cashBalance(Transaction txn) async {
    final rows = await txn.rawQuery(
      "SELECT COALESCE(SUM(CASE WHEN transaction_type='IN' THEN amount ELSE -amount END),0) AS balance FROM cash_transactions WHERE is_void = 0",
    );
    return ((rows.first['balance'] as num?) ?? 0).toDouble();
  }
}

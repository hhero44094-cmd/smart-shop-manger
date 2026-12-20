import 'package:sqflite/sqflite.dart';
import '../database/database_helper.dart';
import '../models/cash_model.dart';
import '../models/customer_model.dart';
import '../models/payment_model.dart';
import 'settings_repository.dart';

class CustomerLedgerEntry {
  final String entryType;
  final int? referenceId;
  final String title;
  final String subtitle;
  final String date;
  final double debit;
  final double credit;
  final double runningBalance;
  const CustomerLedgerEntry({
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

class CustomerLedgerSummary {
  final CustomerModel customer;
  final double totalPurchases;
  final double totalPaid;
  final double totalDebit;
  final double totalCredit;
  final double balanceDue;
  final List<CustomerLedgerEntry> entries;
  const CustomerLedgerSummary({
    required this.customer,
    required this.totalPurchases,
    required this.totalPaid,
    required this.totalDebit,
    required this.totalCredit,
    required this.balanceDue,
    required this.entries,
  });
}

class CustomerRepository {
  CustomerRepository({
    DatabaseHelper? dbHelper,
    SettingsRepository? settingsRepository,
  }) : _dbHelper = dbHelper ?? DatabaseHelper.instance,
       _settingsRepository = settingsRepository ?? SettingsRepository();
  final DatabaseHelper _dbHelper;
  final SettingsRepository _settingsRepository;

  Future<List<CustomerModel>> getCustomers({
    String? searchQuery,
    bool activeOnly = true,
    bool withDueOnly = false,
  }) async {
    final db = await _dbHelper.database;
    final conds = <String>[];
    final args = <dynamic>[];
    if (activeOnly) conds.add('is_active = 1');
    if (withDueOnly) conds.add('current_balance > 0');
    if (searchQuery != null && searchQuery.trim().isNotEmpty) {
      final q = '%${searchQuery.trim()}%';
      conds.add('(name LIKE ? OR phone LIKE ? OR address LIKE ?)');
      args.addAll([q, q, q]);
    }
    final where = conds.isEmpty ? '' : 'WHERE ${conds.join(' AND ')}';
    final rows = await db.rawQuery(
      'SELECT * FROM customers $where ORDER BY current_balance DESC, name ASC',
      args,
    );
    return rows.map(CustomerModel.fromMap).toList();
  }

  Future<CustomerModel?> getCustomerById(int id) async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      'customers',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    return rows.isEmpty ? null : CustomerModel.fromMap(rows.first);
  }

  Future<CustomerModel> createCustomer(CustomerModel customer) async {
    final db = await _dbHelper.database;
    final now = DateTime.now().toIso8601String();
    final name = customer.name.trim();
    if (name.isEmpty) throw ArgumentError('Customer name is required.');
    final toInsert = customer.copyWith(
      name: name,
      currentBalance: customer.openingBalance,
      createdAt: customer.createdAt.isEmpty ? now : customer.createdAt,
      updatedAt: now,
    );
    final id = await db.insert('customers', toInsert.toMap());
    return toInsert.copyWith(id: id);
  }

  Future<CustomerModel> updateCustomer(CustomerModel customer) async {
    if (customer.id == null) {
      throw ArgumentError('Customer ID is required for update.');
    }
    final db = await _dbHelper.database;
    final now = DateTime.now().toIso8601String();
    return db.transaction((txn) async {
      final rows = await txn.query(
        'customers',
        where: 'id = ?',
        whereArgs: [customer.id],
        limit: 1,
      );
      if (rows.isEmpty) throw StateError('Customer not found.');
      final existing = CustomerModel.fromMap(rows.first);
      final adjusted =
          existing.currentBalance +
          (customer.openingBalance - existing.openingBalance);
      final updated = customer.copyWith(
        name: customer.name.trim(),
        currentBalance: adjusted,
        updatedAt: now,
      );
      await txn.update(
        'customers',
        updated.toMap(),
        where: 'id = ?',
        whereArgs: [customer.id],
      );
      return updated;
    });
  }

  Future<Map<String, dynamic>> getReceivablesSummary() async {
    final db = await _dbHelper.database;
    final rows = await db.rawQuery(
      'SELECT COUNT(*) AS total_customers, '
      'COALESCE(SUM(CASE WHEN current_balance > 0 THEN current_balance ELSE 0 END),0) AS total_udhaar, '
      'COALESCE(SUM(CASE WHEN current_balance > 0 THEN 1 ELSE 0 END),0) AS pending_count '
      'FROM customers WHERE is_active = 1',
    );
    final r = rows.first;
    return {
      'total_customers': (r['total_customers'] as int?) ?? 0,
      'total_udhaar': ((r['total_udhaar'] as num?) ?? 0).toDouble(),
      'pending_count': (r['pending_count'] as int?) ?? 0,
    };
  }

  Future<List<CustomerPayment>> getCustomerPayments(int customerId) async {
    final db = await _dbHelper.database;
    final rows = await db.rawQuery(
      'SELECT cp.*, c.name AS customer_name FROM customer_payments cp '
      'INNER JOIN customers c ON cp.customer_id = c.id '
      'WHERE cp.customer_id = ? AND cp.is_void = 0 '
      'ORDER BY cp.payment_date DESC, cp.id DESC',
      [customerId],
    );
    return rows.map(CustomerPayment.fromMap).toList();
  }

  Future<CustomerPayment?> getPaymentById(int paymentId) async {
    final db = await _dbHelper.database;
    final rows = await db.rawQuery(
      'SELECT cp.*, c.name AS customer_name FROM customer_payments cp '
      'INNER JOIN customers c ON cp.customer_id = c.id '
      'WHERE cp.id = ? LIMIT 1',
      [paymentId],
    );
    return rows.isEmpty ? null : CustomerPayment.fromMap(rows.first);
  }

  Future<CustomerLedgerSummary> getCustomerLedger(int customerId) async {
    final db = await _dbHelper.database;
    final customer = await getCustomerById(customerId);
    if (customer == null) throw StateError('Customer not found.');
    final sales = await db.query(
      'sales',
      where: 'customer_id = ? AND is_void = 0',
      whereArgs: [customerId],
      orderBy: 'sale_date ASC, id ASC',
    );
    final payments = await db.query(
      'customer_payments',
      where: 'customer_id = ? AND is_void = 0',
      whereArgs: [customerId],
      orderBy: 'payment_date ASC, id ASC',
    );
    final returns = await db.query(
      'sale_returns',
      where: 'customer_id = ?',
      whereArgs: [customerId],
      orderBy: 'return_date ASC, id ASC',
    );
    final events = <Map<String, dynamic>>[];
    if (customer.openingBalance != 0) {
      events.add({
        'type': 'OPENING',
        'id': null,
        'date': customer.createdAt,
        'title': 'Opening Balance',
        'subtitle': '',
        'debit': customer.openingBalance > 0 ? customer.openingBalance : 0.0,
        'credit': customer.openingBalance < 0
            ? customer.openingBalance.abs()
            : 0.0,
        'sort': 0,
      });
    }
    var totalPurchases = 0.0, paidAtSale = 0.0, paymentsTotal = 0.0;
    for (final s in sales) {
      final total = ((s['total_amount'] as num?) ?? 0).toDouble();
      final paid = ((s['paid_amount'] as num?) ?? 0).toDouble();
      totalPurchases += total;
      paidAtSale += paid;
      events.add({
        'type': 'SALE',
        'id': s['id'],
        'date': s['sale_date'],
        'title': 'Sale ${s['invoice_number']}',
        'subtitle': paid > 0
            ? 'Paid at sale: ${paid.toStringAsFixed(0)}'
            : 'Credit',
        'debit': total,
        'credit': paid,
        'sort': 1,
      });
    }
    for (final p in payments) {
      final amount = ((p['amount'] as num?) ?? 0).toDouble();
      paymentsTotal += amount;
      events.add({
        'type': 'PAYMENT',
        'id': p['id'],
        'date': p['payment_date'],
        'title': 'Payment Received',
        'subtitle': '${p['receipt_number']} - ${p['payment_method']}',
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
          'type': 'SALE_RETURN',
          'id': r['id'],
          'date': r['return_date'],
          'title': 'Sale Return ${r['return_number']}',
          'subtitle': 'Ref: ${r['invoice_number']}',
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
    final entries = <CustomerLedgerEntry>[];
    for (final e in events) {
      final d = e['debit'] as double, cr = e['credit'] as double;
      running += d - cr;
      totalDebit += d;
      totalCredit += cr;
      entries.add(
        CustomerLedgerEntry(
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
    return CustomerLedgerSummary(
      customer: customer,
      totalPurchases: totalPurchases,
      totalPaid: paidAtSale + paymentsTotal,
      totalDebit: totalDebit,
      totalCredit: totalCredit,
      balanceDue: customer.currentBalance,
      entries: entries.reversed.toList(),
    );
  }

  Future<CustomerPayment> receivePayment({
    required int customerId,
    required double amount,
    String paymentMethod = 'CASH',
    int? saleId,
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
        'customers',
        where: 'id = ?',
        whereArgs: [customerId],
        limit: 1,
      );
      if (rows.isEmpty) throw StateError('Customer not found.');
      final customer = CustomerModel.fromMap(rows.first);
      final prev = customer.currentBalance;
      final remaining = prev - amount;
      final receipt = await _settingsRepository.generateNextReceiptNumber(
        txn: txn,
      );
      final payment = CustomerPayment(
        receiptNumber: receipt,
        customerId: customerId,
        customerName: customer.name,
        saleId: saleId,
        amount: amount,
        previousBalance: prev,
        remainingBalance: remaining,
        paymentMethod: paymentMethod,
        notes: notes.trim(),
        paymentDate: txDate,
        createdAt: now,
      );
      final paymentId = await txn.insert('customer_payments', payment.toMap());
      await txn.update(
        'customers',
        {'current_balance': remaining, 'updated_at': now},
        where: 'id = ?',
        whereArgs: [customerId],
      );
      if (saleId != null) {
        final sRows = await txn.query(
          'sales',
          where: 'id = ? AND is_void = 0',
          whereArgs: [saleId],
          limit: 1,
        );
        if (sRows.isNotEmpty) {
          final due = ((sRows.first['due_amount'] as num?) ?? 0).toDouble();
          final paid = ((sRows.first['paid_amount'] as num?) ?? 0).toDouble();
          final applied = amount > due ? due : amount;
          final newDue = (due - applied).clamp(0.0, double.infinity);
          await txn.update(
            'sales',
            {
              'paid_amount': paid + applied,
              'due_amount': newDue,
              'payment_status': newDue <= 0.01 ? 'PAID' : 'PARTIAL',
              'updated_at': now,
            },
            where: 'id = ?',
            whereArgs: [saleId],
          );
        }
      }
      if (paymentMethod == 'CASH') {
        final cash = await _cashBalance(txn);
        await txn.insert(
          'cash_transactions',
          CashTransaction(
            transactionType: 'IN',
            sourceType: 'CUSTOMER_PAYMENT',
            referenceId: paymentId,
            referenceNumber: receipt,
            title: 'Payment from ${customer.name}',
            partyName: customer.name,
            amount: amount,
            runningBalance: cash + amount,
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

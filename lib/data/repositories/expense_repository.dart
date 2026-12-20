import 'package:sqflite/sqflite.dart';
import '../database/database_helper.dart';
import '../models/cash_model.dart';
import '../models/expense_model.dart';

class ExpenseCategorySummary {
  final int categoryId;
  final String categoryName;
  final String iconName;
  final String colorHex;
  final int entryCount;
  final double totalAmount;
  const ExpenseCategorySummary({
    required this.categoryId,
    required this.categoryName,
    required this.iconName,
    required this.colorHex,
    required this.entryCount,
    required this.totalAmount,
  });
}

class ExpenseRepository {
  ExpenseRepository({DatabaseHelper? dbHelper})
    : _dbHelper = dbHelper ?? DatabaseHelper.instance;
  final DatabaseHelper _dbHelper;

  Future<List<ExpenseCategory>> getExpenseCategories({
    bool activeOnly = true,
  }) async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      'expense_categories',
      where: activeOnly ? 'is_active = 1' : null,
      orderBy: 'id ASC',
    );
    return rows.map(ExpenseCategory.fromMap).toList();
  }

  Future<ExpenseCategory> createExpenseCategory(
    ExpenseCategory category,
  ) async {
    final db = await _dbHelper.database;
    final name = category.name.trim();
    if (name.isEmpty) {
      throw ArgumentError('Expense category name is required.');
    }
    final existing = await db.query(
      'expense_categories',
      where: 'LOWER(name) = LOWER(?)',
      whereArgs: [name],
      limit: 1,
    );
    if (existing.isNotEmpty) {
      final row = existing.first;
      if (((row['is_active'] as int?) ?? 1) == 1) {
        throw StateError('Expense category "$name" already exists.');
      }
      final revived = ExpenseCategory.fromMap(row).copyWith(
        nameUr: category.nameUr,
        colorHex: category.colorHex,
        isActive: true,
      );
      await db.update(
        'expense_categories',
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
    final id = await db.insert('expense_categories', toInsert.toMap());
    return toInsert.copyWith(id: id);
  }

  Future<void> updateExpenseCategory(ExpenseCategory category) async {
    if (category.id == null) {
      throw ArgumentError('Expense category ID is required.');
    }
    final name = category.name.trim();
    if (name.isEmpty) {
      throw ArgumentError('Expense category name is required.');
    }
    final db = await _dbHelper.database;
    final dup = await db.query(
      'expense_categories',
      where: 'LOWER(name) = LOWER(?) AND id <> ? AND is_active = 1',
      whereArgs: [name, category.id],
      limit: 1,
    );
    if (dup.isNotEmpty) {
      throw StateError('Expense category "$name" already exists.');
    }
    await db.update(
      'expense_categories',
      category.copyWith(name: name).toMap(),
      where: 'id = ?',
      whereArgs: [category.id],
    );
  }

  /// How many expenses use this category.
  Future<int> countExpensesInCategory(int categoryId) async {
    final db = await _dbHelper.database;
    final rows = await db.rawQuery(
      'SELECT COUNT(*) AS c FROM expenses WHERE expense_category_id = ? AND is_void = 0',
      [categoryId],
    );
    return (rows.first['c'] as int?) ?? 0;
  }

  /// Soft delete: category disappears from dropdowns, old expenses keep
  /// their recorded category name.
  Future<void> deleteExpenseCategory(int categoryId) async {
    final db = await _dbHelper.database;
    await db.update(
      'expense_categories',
      {'is_active': 0},
      where: 'id = ?',
      whereArgs: [categoryId],
    );
  }

  Future<List<Expense>> getExpenses({
    String? searchQuery,
    int? categoryId,
    DateTime? startDate,
    DateTime? endDate,
    bool includeVoid = false,
    int limit = 200,
  }) async {
    final db = await _dbHelper.database;
    final conds = <String>[];
    final args = <dynamic>[];
    if (!includeVoid) conds.add('is_void = 0');
    if (categoryId != null) {
      conds.add('expense_category_id = ?');
      args.add(categoryId);
    }
    if (startDate != null) {
      conds.add('expense_date >= ?');
      args.add(
        DateTime(
          startDate.year,
          startDate.month,
          startDate.day,
        ).toIso8601String(),
      );
    }
    if (endDate != null) {
      conds.add('expense_date <= ?');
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
      conds.add('(title LIKE ? OR category_name LIKE ? OR paid_to LIKE ?)');
      args.addAll([q, q, q]);
    }
    final where = conds.isEmpty ? '' : 'WHERE ${conds.join(' AND ')}';
    final rows = await db.rawQuery(
      'SELECT * FROM expenses $where ORDER BY expense_date DESC, id DESC LIMIT ?',
      [...args, limit],
    );
    return rows.map(Expense.fromMap).toList();
  }

  Future<Expense> createExpense(Expense expense) async {
    if (expense.amount <= 0) {
      throw ArgumentError('Expense amount must be greater than zero.');
    }
    if (expense.title.trim().isEmpty) {
      throw ArgumentError('Expense title is required.');
    }
    final db = await _dbHelper.database;
    final now = DateTime.now().toIso8601String();
    final txDate = expense.expenseDate.isEmpty ? now : expense.expenseDate;
    return db.transaction((txn) async {
      final toInsert = expense.copyWith(
        title: expense.title.trim(),
        paidTo: expense.paidTo.trim(),
        notes: expense.notes.trim(),
        isVoid: false,
        expenseDate: txDate,
        createdAt: now,
        updatedAt: now,
      );
      final expenseId = await txn.insert('expenses', toInsert.toMap());
      if (toInsert.paymentMethod == 'CASH') {
        final cash = await _cashBalance(txn);
        await txn.insert(
          'cash_transactions',
          CashTransaction(
            transactionType: 'OUT',
            sourceType: 'EXPENSE',
            referenceId: expenseId,
            title: toInsert.title,
            partyName: toInsert.paidTo.isNotEmpty
                ? toInsert.paidTo
                : toInsert.categoryName,
            amount: toInsert.amount,
            runningBalance: cash - toInsert.amount,
            notes: toInsert.notes,
            transactionDate: txDate,
            createdAt: now,
          ).toMap(),
        );
      }
      return toInsert.copyWith(id: expenseId);
    });
  }

  Future<Expense> updateExpense(Expense expense) async {
    if (expense.id == null) {
      throw ArgumentError('Expense ID is required for update.');
    }
    if (expense.amount <= 0) {
      throw ArgumentError('Expense amount must be greater than zero.');
    }
    final db = await _dbHelper.database;
    final now = DateTime.now().toIso8601String();
    return db.transaction((txn) async {
      final rows = await txn.query(
        'expenses',
        where: 'id = ? AND is_void = 0',
        whereArgs: [expense.id],
        limit: 1,
      );
      if (rows.isEmpty) {
        throw StateError('Expense not found or already voided.');
      }
      final updated = expense.copyWith(
        title: expense.title.trim(),
        paidTo: expense.paidTo.trim(),
        notes: expense.notes.trim(),
        updatedAt: now,
      );
      await txn.update(
        'expenses',
        updated.toMap(),
        where: 'id = ?',
        whereArgs: [expense.id],
      );
      await txn.update(
        'cash_transactions',
        {'is_void': 1},
        where: "source_type = 'EXPENSE' AND reference_id = ?",
        whereArgs: [expense.id],
      );
      if (updated.paymentMethod == 'CASH') {
        final cash = await _cashBalance(txn);
        await txn.insert(
          'cash_transactions',
          CashTransaction(
            transactionType: 'OUT',
            sourceType: 'EXPENSE',
            referenceId: expense.id,
            title: updated.title,
            partyName: updated.paidTo.isNotEmpty
                ? updated.paidTo
                : updated.categoryName,
            amount: updated.amount,
            runningBalance: cash - updated.amount,
            notes: updated.notes,
            transactionDate: updated.expenseDate,
            createdAt: now,
          ).toMap(),
        );
      }
      return updated;
    });
  }

  Future<void> voidExpense(int expenseId) async {
    final db = await _dbHelper.database;
    final now = DateTime.now().toIso8601String();
    await db.transaction((txn) async {
      await txn.update(
        'expenses',
        {'is_void': 1, 'updated_at': now},
        where: 'id = ?',
        whereArgs: [expenseId],
      );
      await txn.update(
        'cash_transactions',
        {'is_void': 1},
        where: "source_type = 'EXPENSE' AND reference_id = ?",
        whereArgs: [expenseId],
      );
    });
  }

  Future<double> getExpenseTotal({
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    final db = await _dbHelper.database;
    final startIso = DateTime(
      startDate.year,
      startDate.month,
      startDate.day,
    ).toIso8601String();
    final endIso = DateTime(
      endDate.year,
      endDate.month,
      endDate.day,
      23,
      59,
      59,
      999,
    ).toIso8601String();
    final rows = await db.rawQuery(
      'SELECT COALESCE(SUM(amount),0) AS total FROM expenses WHERE is_void = 0 AND expense_date >= ? AND expense_date <= ?',
      [startIso, endIso],
    );
    return ((rows.first['total'] as num?) ?? 0).toDouble();
  }

  Future<List<ExpenseCategorySummary>> getExpenseCategoryBreakdown({
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    final db = await _dbHelper.database;
    final startIso = DateTime(
      startDate.year,
      startDate.month,
      startDate.day,
    ).toIso8601String();
    final endIso = DateTime(
      endDate.year,
      endDate.month,
      endDate.day,
      23,
      59,
      59,
      999,
    ).toIso8601String();
    final rows = await db.rawQuery(
      'SELECT ec.id AS category_id, ec.name AS category_name, ec.icon_name, ec.color_hex, '
      'COUNT(e.id) AS entry_count, COALESCE(SUM(e.amount),0) AS total_amount '
      'FROM expense_categories ec LEFT JOIN expenses e '
      'ON e.expense_category_id = ec.id AND e.is_void = 0 AND e.expense_date >= ? AND e.expense_date <= ? '
      'WHERE ec.is_active = 1 GROUP BY ec.id HAVING total_amount > 0 ORDER BY total_amount DESC',
      [startIso, endIso],
    );
    return rows
        .map(
          (r) => ExpenseCategorySummary(
            categoryId: (r['category_id'] as int?) ?? 0,
            categoryName: (r['category_name'] as String?) ?? '',
            iconName: (r['icon_name'] as String?) ?? 'receipt',
            colorHex: (r['color_hex'] as String?) ?? '#16A36A',
            entryCount: (r['entry_count'] as int?) ?? 0,
            totalAmount: ((r['total_amount'] as num?) ?? 0).toDouble(),
          ),
        )
        .toList();
  }

  Future<double> _cashBalance(Transaction txn) async {
    final rows = await txn.rawQuery(
      "SELECT COALESCE(SUM(CASE WHEN transaction_type='IN' THEN amount ELSE -amount END),0) AS balance FROM cash_transactions WHERE is_void = 0",
    );
    return ((rows.first['balance'] as num?) ?? 0).toDouble();
  }
}

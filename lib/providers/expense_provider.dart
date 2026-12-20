import 'package:flutter/foundation.dart';
import '../data/models/expense_model.dart';
import '../data/repositories/expense_repository.dart';

class ExpenseProvider extends ChangeNotifier {
  ExpenseProvider({ExpenseRepository? repository})
    : _repository = repository ?? ExpenseRepository();
  final ExpenseRepository _repository;
  List<Expense> _expenses = [];
  List<ExpenseCategory> _categories = [];
  List<ExpenseCategorySummary> _breakdown = [];
  double _monthTotal = 0;
  bool _isLoading = false;
  String? _errorMessage;
  List<Expense> get expenses => _expenses;
  List<ExpenseCategory> get categories => _categories;
  List<ExpenseCategorySummary> get breakdown => _breakdown;
  double get monthTotal => _monthTotal;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  ExpenseRepository get repository => _repository;

  Future<void> loadExpenses({
    DateTime? startDate,
    DateTime? endDate,
    int? categoryId,
    String? searchQuery,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final now = DateTime.now();
      final monthStart = DateTime(now.year, now.month, 1);
      _categories = await _repository.getExpenseCategories();
      _expenses = await _repository.getExpenses(
        startDate: startDate,
        endDate: endDate,
        categoryId: categoryId,
        searchQuery: searchQuery,
      );
      _monthTotal = await _repository.getExpenseTotal(
        startDate: monthStart,
        endDate: now,
      );
      _breakdown = await _repository.getExpenseCategoryBreakdown(
        startDate: monthStart,
        endDate: now,
      );
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<Expense?> saveExpense(Expense expense) async {
    try {
      final saved = expense.id == null
          ? await _repository.createExpense(expense)
          : await _repository.updateExpense(expense);
      await loadExpenses();
      return saved;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Bad state: ', '');
      notifyListeners();
      return null;
    }
  }

  Future<bool> voidExpense(int id) async {
    try {
      await _repository.voidExpense(id);
      await loadExpenses();
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
      return false;
    }
  }

  Future<ExpenseCategory?> addCategory(
    String name, {
    String nameUr = '',
  }) async {
    try {
      final c = await _repository.createExpenseCategory(
        ExpenseCategory(
          name: name,
          nameUr: nameUr,
          createdAt: DateTime.now().toIso8601String(),
        ),
      );
      _categories = await _repository.getExpenseCategories();
      notifyListeners();
      return c;
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
      return null;
    }
  }

  void reset() {
    _expenses = [];
    _categories = [];
    _breakdown = [];
    _monthTotal = 0;
    _isLoading = false;
    _errorMessage = null;
    notifyListeners();
  }
}

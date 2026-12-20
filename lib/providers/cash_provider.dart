import 'package:flutter/foundation.dart';
import '../data/models/cash_model.dart';
import '../data/repositories/cash_repository.dart';

class CashProvider extends ChangeNotifier {
  CashProvider({CashRepository? repository})
    : _repository = repository ?? CashRepository();
  final CashRepository _repository;
  double _cashInHand = 0;
  List<CashTransaction> _transactions = [];
  DailyCashSummary? _todaySummary;
  List<CashClosing> _closings = [];
  bool _isLoading = false;
  String? _errorMessage;
  double get cashInHand => _cashInHand;
  List<CashTransaction> get transactions => _transactions;
  DailyCashSummary? get todaySummary => _todaySummary;
  List<CashClosing> get closings => _closings;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  CashRepository get repository => _repository;

  Future<void> loadCash() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      _cashInHand = await _repository.getCashInHand();
      _transactions = await _repository.getCashTransactions(limit: 100);
      _todaySummary = await _repository.getDailyCashSummary(DateTime.now());
      _closings = await _repository.getRecentCashClosings();
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> addManualTransaction({
    required String transactionType,
    required double amount,
    required String title,
    String notes = '',
  }) async {
    try {
      await _repository.addManualCashTransaction(
        transactionType: transactionType,
        title: title,
        amount: amount,
        notes: notes,
      );
      await loadCash();
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Bad state: ', '');
      notifyListeners();
      return false;
    }
  }

  Future<CashClosing?> saveClosing({
    required DateTime date,
    required double actualCash,
    String notes = '',
  }) async {
    try {
      final c = await _repository.saveDailyCashClosing(
        date: date,
        actualCashCounted: actualCash,
        notes: notes,
      );
      await loadCash();
      return c;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Bad state: ', '');
      notifyListeners();
      return null;
    }
  }

  void reset() {
    _cashInHand = 0;
    _transactions = [];
    _todaySummary = null;
    _closings = [];
    _isLoading = false;
    _errorMessage = null;
    notifyListeners();
  }
}

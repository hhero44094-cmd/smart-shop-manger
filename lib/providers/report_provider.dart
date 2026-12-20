import 'package:flutter/foundation.dart';
import '../data/repositories/report_repository.dart';

class ReportProvider extends ChangeNotifier {
  ReportProvider({ReportRepository? repository})
    : _repository = repository ?? ReportRepository();
  final ReportRepository _repository;
  bool _isLoading = false;
  String? _errorMessage;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  ReportRepository get repository => _repository;

  Future<T?> _run<T>(Future<T> Function() fn) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      return await fn();
    } catch (e) {
      _errorMessage = e.toString();
      return null;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<SalesReportData?> salesReport(DateTime s, DateTime e) =>
      _run(() => _repository.getSalesReport(s, e));
  Future<PurchaseReportData?> purchaseReport(DateTime s, DateTime e) =>
      _run(() => _repository.getPurchaseReport(s, e));
  Future<StockReportData?> stockReport() =>
      _run(() => _repository.getStockReport());
  Future<ProfitAndLossData?> profitAndLoss(DateTime s, DateTime e) =>
      _run(() => _repository.getProfitAndLoss(s, e));

  void reset() {
    _isLoading = false;
    _errorMessage = null;
    notifyListeners();
  }
}

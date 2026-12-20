import 'package:flutter/foundation.dart';
import '../data/models/return_model.dart';
import '../data/models/sale_model.dart';
import '../data/repositories/sale_repository.dart';

class SaleProvider extends ChangeNotifier {
  SaleProvider({SaleRepository? repository})
    : _repository = repository ?? SaleRepository();
  final SaleRepository _repository;
  List<Sale> _sales = [];
  bool _isLoading = false;
  String? _errorMessage;
  List<Sale> get sales => _sales;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  SaleRepository get repository => _repository;

  Future<void> loadSales({
    DateTime? startDate,
    DateTime? endDate,
    String? searchQuery,
    String? paymentStatus,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      _sales = await _repository.getSales(
        startDate: startDate,
        endDate: endDate,
        searchQuery: searchQuery,
        paymentStatus: paymentStatus,
      );
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<Sale?> getSaleDetails(int id) => _repository.getSaleDetails(id);
  Future<List<SaleReturn>> getReturns(int saleId) =>
      _repository.getSaleReturnsForSale(saleId);

  Future<Sale?> createSale({
    required int? customerId,
    required String customerName,
    required List<SaleItem> items,
    required double discountAmount,
    required double paidAmount,
    String paymentType = 'CASH',
    String notes = '',
    DateTime? saleDate,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final sale = await _repository.createSale(
        customerId: customerId,
        customerName: customerName,
        items: items,
        invoiceDiscount: discountAmount,
        paidAmount: paidAmount,
        paymentType: paymentType,
        notes: notes,
        saleDate: saleDate?.toIso8601String(),
      );
      await loadSales();
      return sale;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Bad state: ', '');
      return null;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<SaleReturn?> createReturn({
    required int saleId,
    required List<SaleReturnItemInput> items,
    String reason = '',
    String refundMethod = 'CASH',
  }) async {
    try {
      final r = await _repository.createSaleReturn(
        saleId: saleId,
        returnItems: items,
        reason: reason,
        refundMethod: refundMethod,
      );
      await loadSales();
      return r;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Bad state: ', '');
      notifyListeners();
      return null;
    }
  }

  Future<bool> voidSale(int saleId, {String reason = 'Voided'}) async {
    try {
      await _repository.voidSale(saleId, reason: reason);
      await loadSales();
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
      return false;
    }
  }

  void reset() {
    _sales = [];
    _isLoading = false;
    _errorMessage = null;
    notifyListeners();
  }
}

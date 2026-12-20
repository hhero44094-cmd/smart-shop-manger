import 'package:flutter/foundation.dart';
import '../data/models/purchase_model.dart';
import '../data/models/return_model.dart';
import '../data/repositories/purchase_repository.dart';

class PurchaseProvider extends ChangeNotifier {
  PurchaseProvider({PurchaseRepository? repository})
    : _repository = repository ?? PurchaseRepository();
  final PurchaseRepository _repository;
  List<Purchase> _purchases = [];
  bool _isLoading = false;
  String? _errorMessage;
  List<Purchase> get purchases => _purchases;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  PurchaseRepository get repository => _repository;

  Future<void> loadPurchases({
    DateTime? startDate,
    DateTime? endDate,
    String? searchQuery,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      _purchases = await _repository.getPurchases(
        startDate: startDate,
        endDate: endDate,
        searchQuery: searchQuery,
      );
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<Purchase?> getPurchaseDetails(int id) =>
      _repository.getPurchaseDetails(id);
  Future<List<PurchaseReturn>> getReturns(int purchaseId) =>
      _repository.getPurchaseReturnsForPurchase(purchaseId);

  Future<Purchase?> createPurchase({
    required int supplierId,
    required String supplierName,
    required List<PurchaseItem> items,
    required double discountAmount,
    required double paidAmount,
    String paymentType = 'CASH',
    String notes = '',
    DateTime? purchaseDate,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final p = await _repository.createPurchase(
        supplierId: supplierId,
        supplierName: supplierName,
        items: items,
        discountAmount: discountAmount,
        paidAmount: paidAmount,
        paymentType: paymentType,
        notes: notes,
        purchaseDate: purchaseDate?.toIso8601String(),
      );
      await loadPurchases();
      return p;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Bad state: ', '');
      return null;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<PurchaseReturn?> createReturn({
    required int purchaseId,
    required List<PurchaseReturnItemInput> items,
    String reason = '',
    String refundMethod = 'CASH',
  }) async {
    try {
      final r = await _repository.createPurchaseReturn(
        purchaseId: purchaseId,
        returnItems: items,
        reason: reason,
        refundMethod: refundMethod,
      );
      await loadPurchases();
      return r;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Bad state: ', '');
      notifyListeners();
      return null;
    }
  }

  void reset() {
    _purchases = [];
    _isLoading = false;
    _errorMessage = null;
    notifyListeners();
  }
}

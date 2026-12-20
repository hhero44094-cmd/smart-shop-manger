import 'package:flutter/foundation.dart';
import '../data/models/payment_model.dart';
import '../data/models/supplier_model.dart';
import '../data/repositories/supplier_repository.dart';

class SupplierProvider extends ChangeNotifier {
  SupplierProvider({SupplierRepository? supplierRepository})
    : _supplierRepository = supplierRepository ?? SupplierRepository();

  final SupplierRepository _supplierRepository;

  List<SupplierModel> _suppliers = [];
  int _totalSuppliers = 0;
  double _totalPayable = 0;
  int _pendingCount = 0;
  bool _isLoading = false;
  String? _errorMessage;

  List<SupplierModel> get suppliers => _suppliers;
  int get totalSuppliers => _totalSuppliers;
  double get totalPayable => _totalPayable;
  int get pendingCount => _pendingCount;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  Future<void> loadSuppliers({
    String? searchQuery,
    bool withPayableOnly = false,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      _suppliers = await _supplierRepository.getSuppliers(
        searchQuery: searchQuery,
        withPayableOnly: withPayableOnly,
      );
      final summary = await _supplierRepository.getPayablesSummary();
      _totalSuppliers = summary['total_suppliers'] as int;
      _totalPayable = summary['total_payable'] as double;
      _pendingCount = summary['pending_count'] as int;
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<SupplierModel?> getSupplierById(int id) async {
    return await _supplierRepository.getSupplierById(id);
  }

  Future<SupplierLedgerSummary?> getSupplierLedger(int supplierId) async {
    try {
      return await _supplierRepository.getSupplierLedger(supplierId);
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
      return null;
    }
  }

  Future<SupplierModel?> saveSupplier(SupplierModel supplier) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final saved = supplier.id == null
          ? await _supplierRepository.createSupplier(supplier)
          : await _supplierRepository.updateSupplier(supplier);
      await loadSuppliers();
      return saved;
    } catch (e) {
      _errorMessage = e.toString();
      return null;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<SupplierPayment?> makePayment({
    required int supplierId,
    required double amount,
    String paymentMethod = 'CASH',
    int? purchaseId,
    String notes = '',
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final payment = await _supplierRepository.makePayment(
        supplierId: supplierId,
        amount: amount,
        paymentMethod: paymentMethod,
        purchaseId: purchaseId,
        notes: notes,
      );
      await loadSuppliers();
      return payment;
    } catch (e) {
      _errorMessage = e.toString();
      return null;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void reset() {
    _suppliers = [];
    _totalSuppliers = 0;
    _totalPayable = 0;
    _pendingCount = 0;
    _isLoading = false;
    _errorMessage = null;
    notifyListeners();
  }
}

import 'package:flutter/foundation.dart';
import '../data/models/customer_model.dart';
import '../data/models/payment_model.dart';
import '../data/repositories/customer_repository.dart';

class CustomerProvider extends ChangeNotifier {
  CustomerProvider({CustomerRepository? customerRepository})
    : _customerRepository = customerRepository ?? CustomerRepository();

  final CustomerRepository _customerRepository;

  List<CustomerModel> _customers = [];
  int _totalCustomers = 0;
  double _totalUdhaar = 0;
  int _pendingCount = 0;
  bool _isLoading = false;
  String? _errorMessage;

  List<CustomerModel> get customers => _customers;
  int get totalCustomers => _totalCustomers;
  double get totalUdhaar => _totalUdhaar;
  int get pendingCount => _pendingCount;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  Future<void> loadCustomers({
    String? searchQuery,
    bool withDueOnly = false,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      _customers = await _customerRepository.getCustomers(
        searchQuery: searchQuery,
        withDueOnly: withDueOnly,
      );
      final summary = await _customerRepository.getReceivablesSummary();
      _totalCustomers = summary['total_customers'] as int;
      _totalUdhaar = summary['total_udhaar'] as double;
      _pendingCount = summary['pending_count'] as int;
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<CustomerModel?> getCustomerById(int id) async {
    return await _customerRepository.getCustomerById(id);
  }

  Future<CustomerLedgerSummary?> getCustomerLedger(int customerId) async {
    try {
      return await _customerRepository.getCustomerLedger(customerId);
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
      return null;
    }
  }

  Future<CustomerModel?> saveCustomer(CustomerModel customer) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final saved = customer.id == null
          ? await _customerRepository.createCustomer(customer)
          : await _customerRepository.updateCustomer(customer);
      await loadCustomers();
      return saved;
    } catch (e) {
      _errorMessage = e.toString();
      return null;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<CustomerPayment?> receivePayment({
    required int customerId,
    required double amount,
    String paymentMethod = 'CASH',
    int? saleId,
    String notes = '',
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final payment = await _customerRepository.receivePayment(
        customerId: customerId,
        amount: amount,
        paymentMethod: paymentMethod,
        saleId: saleId,
        notes: notes,
      );
      await loadCustomers();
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
    _customers = [];
    _totalCustomers = 0;
    _totalUdhaar = 0;
    _pendingCount = 0;
    _isLoading = false;
    _errorMessage = null;
    notifyListeners();
  }
}

class CustomerPayment {
  final int? id;
  final String receiptNumber;
  final int customerId;
  final String? customerName;
  final int? saleId;
  final double amount;
  final double previousBalance;
  final double remainingBalance;
  final String paymentMethod;
  final String notes;
  final bool isVoid;
  final String paymentDate;
  final String createdAt;

  const CustomerPayment({
    this.id,
    required this.receiptNumber,
    required this.customerId,
    this.customerName,
    this.saleId,
    required this.amount,
    this.previousBalance = 0,
    this.remainingBalance = 0,
    this.paymentMethod = 'CASH',
    this.notes = '',
    this.isVoid = false,
    required this.paymentDate,
    required this.createdAt,
  });

  factory CustomerPayment.fromMap(Map<String, dynamic> map) {
    return CustomerPayment(
      id: map['id'] as int?,
      receiptNumber: (map['receipt_number'] as String?) ?? '',
      customerId: (map['customer_id'] as int?) ?? 0,
      customerName: map['customer_name'] as String?,
      saleId: map['sale_id'] as int?,
      amount: ((map['amount'] as num?) ?? 0).toDouble(),
      previousBalance: ((map['previous_balance'] as num?) ?? 0).toDouble(),
      remainingBalance: ((map['remaining_balance'] as num?) ?? 0).toDouble(),
      paymentMethod: (map['payment_method'] as String?) ?? 'CASH',
      notes: (map['notes'] as String?) ?? '',
      isVoid: ((map['is_void'] as int?) ?? 0) == 1,
      paymentDate: (map['payment_date'] as String?) ?? '',
      createdAt: (map['created_at'] as String?) ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'receipt_number': receiptNumber,
      'customer_id': customerId,
      if (saleId != null) 'sale_id': saleId,
      'amount': amount,
      'previous_balance': previousBalance,
      'remaining_balance': remainingBalance,
      'payment_method': paymentMethod,
      'notes': notes,
      'is_void': isVoid ? 1 : 0,
      'payment_date': paymentDate,
      'created_at': createdAt,
    };
  }

  CustomerPayment copyWith({
    int? id,
    String? receiptNumber,
    int? customerId,
    String? customerName,
    int? saleId,
    double? amount,
    double? previousBalance,
    double? remainingBalance,
    String? paymentMethod,
    String? notes,
    bool? isVoid,
    String? paymentDate,
    String? createdAt,
  }) {
    return CustomerPayment(
      id: id ?? this.id,
      receiptNumber: receiptNumber ?? this.receiptNumber,
      customerId: customerId ?? this.customerId,
      customerName: customerName ?? this.customerName,
      saleId: saleId ?? this.saleId,
      amount: amount ?? this.amount,
      previousBalance: previousBalance ?? this.previousBalance,
      remainingBalance: remainingBalance ?? this.remainingBalance,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      notes: notes ?? this.notes,
      isVoid: isVoid ?? this.isVoid,
      paymentDate: paymentDate ?? this.paymentDate,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}

class SupplierPayment {
  final int? id;
  final String receiptNumber;
  final int supplierId;
  final String? supplierName;
  final int? purchaseId;
  final double amount;
  final double previousBalance;
  final double remainingBalance;
  final String paymentMethod;
  final String notes;
  final bool isVoid;
  final String paymentDate;
  final String createdAt;

  const SupplierPayment({
    this.id,
    required this.receiptNumber,
    required this.supplierId,
    this.supplierName,
    this.purchaseId,
    required this.amount,
    this.previousBalance = 0,
    this.remainingBalance = 0,
    this.paymentMethod = 'CASH',
    this.notes = '',
    this.isVoid = false,
    required this.paymentDate,
    required this.createdAt,
  });

  factory SupplierPayment.fromMap(Map<String, dynamic> map) {
    return SupplierPayment(
      id: map['id'] as int?,
      receiptNumber: (map['receipt_number'] as String?) ?? '',
      supplierId: (map['supplier_id'] as int?) ?? 0,
      supplierName: map['supplier_name'] as String?,
      purchaseId: map['purchase_id'] as int?,
      amount: ((map['amount'] as num?) ?? 0).toDouble(),
      previousBalance: ((map['previous_balance'] as num?) ?? 0).toDouble(),
      remainingBalance: ((map['remaining_balance'] as num?) ?? 0).toDouble(),
      paymentMethod: (map['payment_method'] as String?) ?? 'CASH',
      notes: (map['notes'] as String?) ?? '',
      isVoid: ((map['is_void'] as int?) ?? 0) == 1,
      paymentDate: (map['payment_date'] as String?) ?? '',
      createdAt: (map['created_at'] as String?) ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'receipt_number': receiptNumber,
      'supplier_id': supplierId,
      if (purchaseId != null) 'purchase_id': purchaseId,
      'amount': amount,
      'previous_balance': previousBalance,
      'remaining_balance': remainingBalance,
      'payment_method': paymentMethod,
      'notes': notes,
      'is_void': isVoid ? 1 : 0,
      'payment_date': paymentDate,
      'created_at': createdAt,
    };
  }

  SupplierPayment copyWith({
    int? id,
    String? receiptNumber,
    int? supplierId,
    String? supplierName,
    int? purchaseId,
    double? amount,
    double? previousBalance,
    double? remainingBalance,
    String? paymentMethod,
    String? notes,
    bool? isVoid,
    String? paymentDate,
    String? createdAt,
  }) {
    return SupplierPayment(
      id: id ?? this.id,
      receiptNumber: receiptNumber ?? this.receiptNumber,
      supplierId: supplierId ?? this.supplierId,
      supplierName: supplierName ?? this.supplierName,
      purchaseId: purchaseId ?? this.purchaseId,
      amount: amount ?? this.amount,
      previousBalance: previousBalance ?? this.previousBalance,
      remainingBalance: remainingBalance ?? this.remainingBalance,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      notes: notes ?? this.notes,
      isVoid: isVoid ?? this.isVoid,
      paymentDate: paymentDate ?? this.paymentDate,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}

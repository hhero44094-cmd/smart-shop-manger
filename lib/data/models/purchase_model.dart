class Purchase {
  final int? id;
  final String purchaseNumber;
  final int supplierId;
  final String supplierName;
  final double subtotal;
  final double discountAmount;
  final double totalAmount;
  final double paidAmount;
  final double dueAmount;
  final String paymentType;
  final String paymentStatus;
  final String notes;
  final bool isVoid;
  final String purchaseDate;
  final String createdAt;
  final String updatedAt;
  final List<PurchaseItem> items;

  const Purchase({
    this.id,
    required this.purchaseNumber,
    required this.supplierId,
    required this.supplierName,
    this.subtotal = 0,
    this.discountAmount = 0,
    this.totalAmount = 0,
    this.paidAmount = 0,
    this.dueAmount = 0,
    this.paymentType = 'CASH',
    this.paymentStatus = 'PAID',
    this.notes = '',
    this.isVoid = false,
    required this.purchaseDate,
    required this.createdAt,
    required this.updatedAt,
    this.items = const [],
  });

  factory Purchase.fromMap(
    Map<String, dynamic> map, {
    List<PurchaseItem> items = const [],
  }) {
    return Purchase(
      id: map['id'] as int?,
      purchaseNumber: (map['purchase_number'] as String?) ?? '',
      supplierId: (map['supplier_id'] as int?) ?? 0,
      supplierName: (map['supplier_name'] as String?) ?? '',
      subtotal: ((map['subtotal'] as num?) ?? 0).toDouble(),
      discountAmount: ((map['discount_amount'] as num?) ?? 0).toDouble(),
      totalAmount: ((map['total_amount'] as num?) ?? 0).toDouble(),
      paidAmount: ((map['paid_amount'] as num?) ?? 0).toDouble(),
      dueAmount: ((map['due_amount'] as num?) ?? 0).toDouble(),
      paymentType: (map['payment_type'] as String?) ?? 'CASH',
      paymentStatus: (map['payment_status'] as String?) ?? 'PAID',
      notes: (map['notes'] as String?) ?? '',
      isVoid: ((map['is_void'] as int?) ?? 0) == 1,
      purchaseDate: (map['purchase_date'] as String?) ?? '',
      createdAt: (map['created_at'] as String?) ?? '',
      updatedAt: (map['updated_at'] as String?) ?? '',
      items: items,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'purchase_number': purchaseNumber,
      'supplier_id': supplierId,
      'supplier_name': supplierName,
      'subtotal': subtotal,
      'discount_amount': discountAmount,
      'total_amount': totalAmount,
      'paid_amount': paidAmount,
      'due_amount': dueAmount,
      'payment_type': paymentType,
      'payment_status': paymentStatus,
      'notes': notes,
      'is_void': isVoid ? 1 : 0,
      'purchase_date': purchaseDate,
      'created_at': createdAt,
      'updated_at': updatedAt,
    };
  }

  Purchase copyWith({
    int? id,
    String? purchaseNumber,
    int? supplierId,
    String? supplierName,
    double? subtotal,
    double? discountAmount,
    double? totalAmount,
    double? paidAmount,
    double? dueAmount,
    String? paymentType,
    String? paymentStatus,
    String? notes,
    bool? isVoid,
    String? purchaseDate,
    String? createdAt,
    String? updatedAt,
    List<PurchaseItem>? items,
  }) {
    return Purchase(
      id: id ?? this.id,
      purchaseNumber: purchaseNumber ?? this.purchaseNumber,
      supplierId: supplierId ?? this.supplierId,
      supplierName: supplierName ?? this.supplierName,
      subtotal: subtotal ?? this.subtotal,
      discountAmount: discountAmount ?? this.discountAmount,
      totalAmount: totalAmount ?? this.totalAmount,
      paidAmount: paidAmount ?? this.paidAmount,
      dueAmount: dueAmount ?? this.dueAmount,
      paymentType: paymentType ?? this.paymentType,
      paymentStatus: paymentStatus ?? this.paymentStatus,
      notes: notes ?? this.notes,
      isVoid: isVoid ?? this.isVoid,
      purchaseDate: purchaseDate ?? this.purchaseDate,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      items: items ?? this.items,
    );
  }
}

class PurchaseItem {
  final int? id;
  final int? purchaseId;
  final int productId;
  final String productName;
  final String unit;
  final double quantity;
  final double returnedQuantity;
  final double purchasePrice;
  final double totalPrice;

  const PurchaseItem({
    this.id,
    this.purchaseId,
    required this.productId,
    required this.productName,
    this.unit = 'pcs',
    required this.quantity,
    this.returnedQuantity = 0,
    required this.purchasePrice,
    required this.totalPrice,
  });

  double get returnableQuantity => quantity - returnedQuantity;

  factory PurchaseItem.fromMap(Map<String, dynamic> map) {
    return PurchaseItem(
      id: map['id'] as int?,
      purchaseId: map['purchase_id'] as int?,
      productId: (map['product_id'] as int?) ?? 0,
      productName: (map['product_name'] as String?) ?? '',
      unit: (map['unit'] as String?) ?? 'pcs',
      quantity: ((map['quantity'] as num?) ?? 0).toDouble(),
      returnedQuantity: ((map['returned_quantity'] as num?) ?? 0).toDouble(),
      purchasePrice: ((map['purchase_price'] as num?) ?? 0).toDouble(),
      totalPrice: ((map['total_price'] as num?) ?? 0).toDouble(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      if (purchaseId != null) 'purchase_id': purchaseId,
      'product_id': productId,
      'product_name': productName,
      'unit': unit,
      'quantity': quantity,
      'returned_quantity': returnedQuantity,
      'purchase_price': purchasePrice,
      'total_price': totalPrice,
    };
  }

  PurchaseItem copyWith({
    int? id,
    int? purchaseId,
    int? productId,
    String? productName,
    String? unit,
    double? quantity,
    double? returnedQuantity,
    double? purchasePrice,
    double? totalPrice,
  }) {
    return PurchaseItem(
      id: id ?? this.id,
      purchaseId: purchaseId ?? this.purchaseId,
      productId: productId ?? this.productId,
      productName: productName ?? this.productName,
      unit: unit ?? this.unit,
      quantity: quantity ?? this.quantity,
      returnedQuantity: returnedQuantity ?? this.returnedQuantity,
      purchasePrice: purchasePrice ?? this.purchasePrice,
      totalPrice: totalPrice ?? this.totalPrice,
    );
  }
}

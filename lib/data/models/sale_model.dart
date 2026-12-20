class Sale {
  final int? id;
  final String invoiceNumber;
  final int? customerId;
  final String customerName;
  final double subtotal;
  final double itemDiscountTotal;
  final double invoiceDiscount;
  final double totalAmount;
  final double totalCost;
  final double paidAmount;
  final double dueAmount;
  final String paymentType;
  final String paymentStatus;
  final String notes;
  final bool isVoid;
  final String saleDate;
  final String createdAt;
  final String updatedAt;
  final List<SaleItem> items;

  const Sale({
    this.id,
    required this.invoiceNumber,
    this.customerId,
    this.customerName = 'Walk-in Customer',
    this.subtotal = 0,
    this.itemDiscountTotal = 0,
    this.invoiceDiscount = 0,
    this.totalAmount = 0,
    this.totalCost = 0,
    this.paidAmount = 0,
    this.dueAmount = 0,
    this.paymentType = 'CASH',
    this.paymentStatus = 'PAID',
    this.notes = '',
    this.isVoid = false,
    required this.saleDate,
    required this.createdAt,
    required this.updatedAt,
    this.items = const [],
  });

  double get totalDiscount => itemDiscountTotal + invoiceDiscount;
  double get grossProfit => totalAmount - totalCost;

  factory Sale.fromMap(
    Map<String, dynamic> map, {
    List<SaleItem> items = const [],
  }) {
    return Sale(
      id: map['id'] as int?,
      invoiceNumber: (map['invoice_number'] as String?) ?? '',
      customerId: map['customer_id'] as int?,
      customerName: (map['customer_name'] as String?) ?? 'Walk-in Customer',
      subtotal: ((map['subtotal'] as num?) ?? 0).toDouble(),
      itemDiscountTotal: ((map['item_discount_total'] as num?) ?? 0).toDouble(),
      invoiceDiscount: ((map['invoice_discount'] as num?) ?? 0).toDouble(),
      totalAmount: ((map['total_amount'] as num?) ?? 0).toDouble(),
      totalCost: ((map['total_cost'] as num?) ?? 0).toDouble(),
      paidAmount: ((map['paid_amount'] as num?) ?? 0).toDouble(),
      dueAmount: ((map['due_amount'] as num?) ?? 0).toDouble(),
      paymentType: (map['payment_type'] as String?) ?? 'CASH',
      paymentStatus: (map['payment_status'] as String?) ?? 'PAID',
      notes: (map['notes'] as String?) ?? '',
      isVoid: ((map['is_void'] as int?) ?? 0) == 1,
      saleDate: (map['sale_date'] as String?) ?? '',
      createdAt: (map['created_at'] as String?) ?? '',
      updatedAt: (map['updated_at'] as String?) ?? '',
      items: items,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'invoice_number': invoiceNumber,
      'customer_id': customerId,
      'customer_name': customerName,
      'subtotal': subtotal,
      'item_discount_total': itemDiscountTotal,
      'invoice_discount': invoiceDiscount,
      'total_amount': totalAmount,
      'total_cost': totalCost,
      'paid_amount': paidAmount,
      'due_amount': dueAmount,
      'payment_type': paymentType,
      'payment_status': paymentStatus,
      'notes': notes,
      'is_void': isVoid ? 1 : 0,
      'sale_date': saleDate,
      'created_at': createdAt,
      'updated_at': updatedAt,
    };
  }

  Sale copyWith({
    int? id,
    String? invoiceNumber,
    int? customerId,
    String? customerName,
    double? subtotal,
    double? itemDiscountTotal,
    double? invoiceDiscount,
    double? totalAmount,
    double? totalCost,
    double? paidAmount,
    double? dueAmount,
    String? paymentType,
    String? paymentStatus,
    String? notes,
    bool? isVoid,
    String? saleDate,
    String? createdAt,
    String? updatedAt,
    List<SaleItem>? items,
  }) {
    return Sale(
      id: id ?? this.id,
      invoiceNumber: invoiceNumber ?? this.invoiceNumber,
      customerId: customerId ?? this.customerId,
      customerName: customerName ?? this.customerName,
      subtotal: subtotal ?? this.subtotal,
      itemDiscountTotal: itemDiscountTotal ?? this.itemDiscountTotal,
      invoiceDiscount: invoiceDiscount ?? this.invoiceDiscount,
      totalAmount: totalAmount ?? this.totalAmount,
      totalCost: totalCost ?? this.totalCost,
      paidAmount: paidAmount ?? this.paidAmount,
      dueAmount: dueAmount ?? this.dueAmount,
      paymentType: paymentType ?? this.paymentType,
      paymentStatus: paymentStatus ?? this.paymentStatus,
      notes: notes ?? this.notes,
      isVoid: isVoid ?? this.isVoid,
      saleDate: saleDate ?? this.saleDate,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      items: items ?? this.items,
    );
  }
}

class SaleItem {
  final int? id;
  final int? saleId;
  final int productId;
  final String productName;
  final String unit;
  final double quantity;
  final double returnedQuantity;
  final double unitPrice;
  final double costPrice;
  final double discountAmount;
  final double totalPrice;

  const SaleItem({
    this.id,
    this.saleId,
    required this.productId,
    required this.productName,
    this.unit = 'pcs',
    required this.quantity,
    this.returnedQuantity = 0,
    required this.unitPrice,
    this.costPrice = 0,
    this.discountAmount = 0,
    required this.totalPrice,
  });

  double get returnableQuantity => quantity - returnedQuantity;

  factory SaleItem.fromMap(Map<String, dynamic> map) {
    return SaleItem(
      id: map['id'] as int?,
      saleId: map['sale_id'] as int?,
      productId: (map['product_id'] as int?) ?? 0,
      productName: (map['product_name'] as String?) ?? '',
      unit: (map['unit'] as String?) ?? 'pcs',
      quantity: ((map['quantity'] as num?) ?? 0).toDouble(),
      returnedQuantity: ((map['returned_quantity'] as num?) ?? 0).toDouble(),
      unitPrice: ((map['unit_price'] as num?) ?? 0).toDouble(),
      costPrice: ((map['cost_price'] as num?) ?? 0).toDouble(),
      discountAmount: ((map['discount_amount'] as num?) ?? 0).toDouble(),
      totalPrice: ((map['total_price'] as num?) ?? 0).toDouble(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      if (saleId != null) 'sale_id': saleId,
      'product_id': productId,
      'product_name': productName,
      'unit': unit,
      'quantity': quantity,
      'returned_quantity': returnedQuantity,
      'unit_price': unitPrice,
      'cost_price': costPrice,
      'discount_amount': discountAmount,
      'total_price': totalPrice,
    };
  }

  SaleItem copyWith({
    int? id,
    int? saleId,
    int? productId,
    String? productName,
    String? unit,
    double? quantity,
    double? returnedQuantity,
    double? unitPrice,
    double? costPrice,
    double? discountAmount,
    double? totalPrice,
  }) {
    return SaleItem(
      id: id ?? this.id,
      saleId: saleId ?? this.saleId,
      productId: productId ?? this.productId,
      productName: productName ?? this.productName,
      unit: unit ?? this.unit,
      quantity: quantity ?? this.quantity,
      returnedQuantity: returnedQuantity ?? this.returnedQuantity,
      unitPrice: unitPrice ?? this.unitPrice,
      costPrice: costPrice ?? this.costPrice,
      discountAmount: discountAmount ?? this.discountAmount,
      totalPrice: totalPrice ?? this.totalPrice,
    );
  }
}

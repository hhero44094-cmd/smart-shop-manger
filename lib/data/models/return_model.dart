class SaleReturn {
  final int? id;
  final String returnNumber;
  final int saleId;
  final String invoiceNumber;
  final int? customerId;
  final String customerName;
  final double totalAmount;
  final double refundAmount;
  final String refundMethod;
  final String reason;
  final String returnDate;
  final String createdAt;
  final List<SaleReturnItem> items;

  const SaleReturn({
    this.id,
    required this.returnNumber,
    required this.saleId,
    required this.invoiceNumber,
    this.customerId,
    this.customerName = 'Walk-in Customer',
    this.totalAmount = 0,
    this.refundAmount = 0,
    this.refundMethod = 'CASH',
    this.reason = '',
    required this.returnDate,
    required this.createdAt,
    this.items = const [],
  });

  factory SaleReturn.fromMap(
    Map<String, dynamic> map, {
    List<SaleReturnItem> items = const [],
  }) {
    return SaleReturn(
      id: map['id'] as int?,
      returnNumber: (map['return_number'] as String?) ?? '',
      saleId: (map['sale_id'] as int?) ?? 0,
      invoiceNumber: (map['invoice_number'] as String?) ?? '',
      customerId: map['customer_id'] as int?,
      customerName: (map['customer_name'] as String?) ?? 'Walk-in Customer',
      totalAmount: ((map['total_amount'] as num?) ?? 0).toDouble(),
      refundAmount: ((map['refund_amount'] as num?) ?? 0).toDouble(),
      refundMethod: (map['refund_method'] as String?) ?? 'CASH',
      reason: (map['reason'] as String?) ?? '',
      returnDate: (map['return_date'] as String?) ?? '',
      createdAt: (map['created_at'] as String?) ?? '',
      items: items,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'return_number': returnNumber,
      'sale_id': saleId,
      'invoice_number': invoiceNumber,
      'customer_id': customerId,
      'customer_name': customerName,
      'total_amount': totalAmount,
      'refund_amount': refundAmount,
      'refund_method': refundMethod,
      'reason': reason,
      'return_date': returnDate,
      'created_at': createdAt,
    };
  }

  SaleReturn copyWith({
    int? id,
    String? returnNumber,
    int? saleId,
    String? invoiceNumber,
    int? customerId,
    String? customerName,
    double? totalAmount,
    double? refundAmount,
    String? refundMethod,
    String? reason,
    String? returnDate,
    String? createdAt,
    List<SaleReturnItem>? items,
  }) {
    return SaleReturn(
      id: id ?? this.id,
      returnNumber: returnNumber ?? this.returnNumber,
      saleId: saleId ?? this.saleId,
      invoiceNumber: invoiceNumber ?? this.invoiceNumber,
      customerId: customerId ?? this.customerId,
      customerName: customerName ?? this.customerName,
      totalAmount: totalAmount ?? this.totalAmount,
      refundAmount: refundAmount ?? this.refundAmount,
      refundMethod: refundMethod ?? this.refundMethod,
      reason: reason ?? this.reason,
      returnDate: returnDate ?? this.returnDate,
      createdAt: createdAt ?? this.createdAt,
      items: items ?? this.items,
    );
  }
}

class SaleReturnItem {
  final int? id;
  final int? saleReturnId;
  final int saleItemId;
  final int productId;
  final String productName;
  final double quantity;
  final double unitPrice;
  final double costPrice;
  final double totalPrice;

  const SaleReturnItem({
    this.id,
    this.saleReturnId,
    required this.saleItemId,
    required this.productId,
    required this.productName,
    required this.quantity,
    required this.unitPrice,
    this.costPrice = 0,
    required this.totalPrice,
  });

  factory SaleReturnItem.fromMap(Map<String, dynamic> map) {
    return SaleReturnItem(
      id: map['id'] as int?,
      saleReturnId: map['sale_return_id'] as int?,
      saleItemId: (map['sale_item_id'] as int?) ?? 0,
      productId: (map['product_id'] as int?) ?? 0,
      productName: (map['product_name'] as String?) ?? '',
      quantity: ((map['quantity'] as num?) ?? 0).toDouble(),
      unitPrice: ((map['unit_price'] as num?) ?? 0).toDouble(),
      costPrice: ((map['cost_price'] as num?) ?? 0).toDouble(),
      totalPrice: ((map['total_price'] as num?) ?? 0).toDouble(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      if (saleReturnId != null) 'sale_return_id': saleReturnId,
      'sale_item_id': saleItemId,
      'product_id': productId,
      'product_name': productName,
      'quantity': quantity,
      'unit_price': unitPrice,
      'cost_price': costPrice,
      'total_price': totalPrice,
    };
  }

  SaleReturnItem copyWith({
    int? id,
    int? saleReturnId,
    int? saleItemId,
    int? productId,
    String? productName,
    double? quantity,
    double? unitPrice,
    double? costPrice,
    double? totalPrice,
  }) {
    return SaleReturnItem(
      id: id ?? this.id,
      saleReturnId: saleReturnId ?? this.saleReturnId,
      saleItemId: saleItemId ?? this.saleItemId,
      productId: productId ?? this.productId,
      productName: productName ?? this.productName,
      quantity: quantity ?? this.quantity,
      unitPrice: unitPrice ?? this.unitPrice,
      costPrice: costPrice ?? this.costPrice,
      totalPrice: totalPrice ?? this.totalPrice,
    );
  }
}

class PurchaseReturn {
  final int? id;
  final String returnNumber;
  final int purchaseId;
  final String purchaseNumber;
  final int supplierId;
  final String supplierName;
  final double totalAmount;
  final double refundAmount;
  final String refundMethod;
  final String reason;
  final String returnDate;
  final String createdAt;
  final List<PurchaseReturnItem> items;

  const PurchaseReturn({
    this.id,
    required this.returnNumber,
    required this.purchaseId,
    required this.purchaseNumber,
    required this.supplierId,
    required this.supplierName,
    this.totalAmount = 0,
    this.refundAmount = 0,
    this.refundMethod = 'CASH',
    this.reason = '',
    required this.returnDate,
    required this.createdAt,
    this.items = const [],
  });

  factory PurchaseReturn.fromMap(
    Map<String, dynamic> map, {
    List<PurchaseReturnItem> items = const [],
  }) {
    return PurchaseReturn(
      id: map['id'] as int?,
      returnNumber: (map['return_number'] as String?) ?? '',
      purchaseId: (map['purchase_id'] as int?) ?? 0,
      purchaseNumber: (map['purchase_number'] as String?) ?? '',
      supplierId: (map['supplier_id'] as int?) ?? 0,
      supplierName: (map['supplier_name'] as String?) ?? '',
      totalAmount: ((map['total_amount'] as num?) ?? 0).toDouble(),
      refundAmount: ((map['refund_amount'] as num?) ?? 0).toDouble(),
      refundMethod: (map['refund_method'] as String?) ?? 'CASH',
      reason: (map['reason'] as String?) ?? '',
      returnDate: (map['return_date'] as String?) ?? '',
      createdAt: (map['created_at'] as String?) ?? '',
      items: items,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'return_number': returnNumber,
      'purchase_id': purchaseId,
      'purchase_number': purchaseNumber,
      'supplier_id': supplierId,
      'supplier_name': supplierName,
      'total_amount': totalAmount,
      'refund_amount': refundAmount,
      'refund_method': refundMethod,
      'reason': reason,
      'return_date': returnDate,
      'created_at': createdAt,
    };
  }

  PurchaseReturn copyWith({
    int? id,
    String? returnNumber,
    int? purchaseId,
    String? purchaseNumber,
    int? supplierId,
    String? supplierName,
    double? totalAmount,
    double? refundAmount,
    String? refundMethod,
    String? reason,
    String? returnDate,
    String? createdAt,
    List<PurchaseReturnItem>? items,
  }) {
    return PurchaseReturn(
      id: id ?? this.id,
      returnNumber: returnNumber ?? this.returnNumber,
      purchaseId: purchaseId ?? this.purchaseId,
      purchaseNumber: purchaseNumber ?? this.purchaseNumber,
      supplierId: supplierId ?? this.supplierId,
      supplierName: supplierName ?? this.supplierName,
      totalAmount: totalAmount ?? this.totalAmount,
      refundAmount: refundAmount ?? this.refundAmount,
      refundMethod: refundMethod ?? this.refundMethod,
      reason: reason ?? this.reason,
      returnDate: returnDate ?? this.returnDate,
      createdAt: createdAt ?? this.createdAt,
      items: items ?? this.items,
    );
  }
}

class PurchaseReturnItem {
  final int? id;
  final int? purchaseReturnId;
  final int purchaseItemId;
  final int productId;
  final String productName;
  final double quantity;
  final double purchasePrice;
  final double totalPrice;

  const PurchaseReturnItem({
    this.id,
    this.purchaseReturnId,
    required this.purchaseItemId,
    required this.productId,
    required this.productName,
    required this.quantity,
    required this.purchasePrice,
    required this.totalPrice,
  });

  factory PurchaseReturnItem.fromMap(Map<String, dynamic> map) {
    return PurchaseReturnItem(
      id: map['id'] as int?,
      purchaseReturnId: map['purchase_return_id'] as int?,
      purchaseItemId: (map['purchase_item_id'] as int?) ?? 0,
      productId: (map['product_id'] as int?) ?? 0,
      productName: (map['product_name'] as String?) ?? '',
      quantity: ((map['quantity'] as num?) ?? 0).toDouble(),
      purchasePrice: ((map['purchase_price'] as num?) ?? 0).toDouble(),
      totalPrice: ((map['total_price'] as num?) ?? 0).toDouble(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      if (purchaseReturnId != null) 'purchase_return_id': purchaseReturnId,
      'purchase_item_id': purchaseItemId,
      'product_id': productId,
      'product_name': productName,
      'quantity': quantity,
      'purchase_price': purchasePrice,
      'total_price': totalPrice,
    };
  }

  PurchaseReturnItem copyWith({
    int? id,
    int? purchaseReturnId,
    int? purchaseItemId,
    int? productId,
    String? productName,
    double? quantity,
    double? purchasePrice,
    double? totalPrice,
  }) {
    return PurchaseReturnItem(
      id: id ?? this.id,
      purchaseReturnId: purchaseReturnId ?? this.purchaseReturnId,
      purchaseItemId: purchaseItemId ?? this.purchaseItemId,
      productId: productId ?? this.productId,
      productName: productName ?? this.productName,
      quantity: quantity ?? this.quantity,
      purchasePrice: purchasePrice ?? this.purchasePrice,
      totalPrice: totalPrice ?? this.totalPrice,
    );
  }
}

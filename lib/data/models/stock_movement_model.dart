class StockMovement {
  final int? id;
  final int productId;
  final String? productName;
  final String movementType;
  final double quantity;
  final double previousStock;
  final double newStock;
  final double unitCost;
  final String referenceType;
  final int? referenceId;
  final String notes;
  final String movementDate;
  final String createdAt;

  const StockMovement({
    this.id,
    required this.productId,
    this.productName,
    required this.movementType,
    required this.quantity,
    required this.previousStock,
    required this.newStock,
    this.unitCost = 0,
    this.referenceType = '',
    this.referenceId,
    this.notes = '',
    required this.movementDate,
    required this.createdAt,
  });

  bool get isStockIncrease => newStock >= previousStock;

  factory StockMovement.fromMap(Map<String, dynamic> map) {
    return StockMovement(
      id: map['id'] as int?,
      productId: (map['product_id'] as int?) ?? 0,
      productName: map['product_name'] as String?,
      movementType: (map['movement_type'] as String?) ?? '',
      quantity: ((map['quantity'] as num?) ?? 0).toDouble(),
      previousStock: ((map['previous_stock'] as num?) ?? 0).toDouble(),
      newStock: ((map['new_stock'] as num?) ?? 0).toDouble(),
      unitCost: ((map['unit_cost'] as num?) ?? 0).toDouble(),
      referenceType: (map['reference_type'] as String?) ?? '',
      referenceId: map['reference_id'] as int?,
      notes: (map['notes'] as String?) ?? '',
      movementDate: (map['movement_date'] as String?) ?? '',
      createdAt: (map['created_at'] as String?) ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'product_id': productId,
      'movement_type': movementType,
      'quantity': quantity,
      'previous_stock': previousStock,
      'new_stock': newStock,
      'unit_cost': unitCost,
      'reference_type': referenceType,
      'reference_id': referenceId,
      'notes': notes,
      'movement_date': movementDate,
      'created_at': createdAt,
    };
  }

  StockMovement copyWith({
    int? id,
    int? productId,
    String? productName,
    String? movementType,
    double? quantity,
    double? previousStock,
    double? newStock,
    double? unitCost,
    String? referenceType,
    int? referenceId,
    String? notes,
    String? movementDate,
    String? createdAt,
  }) {
    return StockMovement(
      id: id ?? this.id,
      productId: productId ?? this.productId,
      productName: productName ?? this.productName,
      movementType: movementType ?? this.movementType,
      quantity: quantity ?? this.quantity,
      previousStock: previousStock ?? this.previousStock,
      newStock: newStock ?? this.newStock,
      unitCost: unitCost ?? this.unitCost,
      referenceType: referenceType ?? this.referenceType,
      referenceId: referenceId ?? this.referenceId,
      notes: notes ?? this.notes,
      movementDate: movementDate ?? this.movementDate,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}

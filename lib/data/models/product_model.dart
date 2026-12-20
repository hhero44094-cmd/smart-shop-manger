class ProductModel {
  final int? id;
  final int? categoryId;
  final String? categoryName;
  final String name;
  final String nameUr;
  final String sku;
  final String? barcode;
  final String unit;
  final String? imagePath;
  final double purchasePrice;
  final double avgCostPrice;
  final double salePrice;
  final double currentStock;
  final double minStockAlert;
  final double damagedStock;
  final bool isActive;
  final String createdAt;
  final String updatedAt;

  const ProductModel({
    this.id,
    this.categoryId,
    this.categoryName,
    required this.name,
    this.nameUr = '',
    required this.sku,
    this.barcode,
    this.unit = 'pcs',
    this.imagePath,
    this.purchasePrice = 0,
    this.avgCostPrice = 0,
    this.salePrice = 0,
    this.currentStock = 0,
    this.minStockAlert = 5,
    this.damagedStock = 0,
    this.isActive = true,
    required this.createdAt,
    required this.updatedAt,
  });

  double get profitPerItem =>
      salePrice - (avgCostPrice > 0 ? avgCostPrice : purchasePrice);
  double get profitMarginPercent =>
      salePrice <= 0 ? 0 : (profitPerItem / salePrice) * 100;
  double get stockValue =>
      currentStock * (avgCostPrice > 0 ? avgCostPrice : purchasePrice);
  bool get isOutOfStock => currentStock <= 0;
  bool get isLowStock => currentStock > 0 && currentStock <= minStockAlert;

  factory ProductModel.fromMap(Map<String, dynamic> map) {
    return ProductModel(
      id: map['id'] as int?,
      categoryId: map['category_id'] as int?,
      categoryName: map['category_name'] as String?,
      name: (map['name'] as String?) ?? '',
      nameUr: (map['name_ur'] as String?) ?? '',
      sku: (map['sku'] as String?) ?? '',
      barcode: map['barcode'] as String?,
      unit: (map['unit'] as String?) ?? 'pcs',
      imagePath: map['image_path'] as String?,
      purchasePrice: ((map['purchase_price'] as num?) ?? 0).toDouble(),
      avgCostPrice: ((map['avg_cost_price'] as num?) ?? 0).toDouble(),
      salePrice: ((map['sale_price'] as num?) ?? 0).toDouble(),
      currentStock: ((map['current_stock'] as num?) ?? 0).toDouble(),
      minStockAlert: ((map['min_stock_alert'] as num?) ?? 5).toDouble(),
      damagedStock: ((map['damaged_stock'] as num?) ?? 0).toDouble(),
      isActive: ((map['is_active'] as int?) ?? 1) == 1,
      createdAt: (map['created_at'] as String?) ?? '',
      updatedAt: (map['updated_at'] as String?) ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'category_id': categoryId,
      'name': name,
      'name_ur': nameUr,
      'sku': sku,
      'barcode': barcode,
      'unit': unit,
      'image_path': imagePath,
      'purchase_price': purchasePrice,
      'avg_cost_price': avgCostPrice,
      'sale_price': salePrice,
      'current_stock': currentStock,
      'min_stock_alert': minStockAlert,
      'damaged_stock': damagedStock,
      'is_active': isActive ? 1 : 0,
      'created_at': createdAt,
      'updated_at': updatedAt,
    };
  }

  ProductModel copyWith({
    int? id,
    int? categoryId,
    String? categoryName,
    String? name,
    String? nameUr,
    String? sku,
    String? barcode,
    String? unit,
    String? imagePath,
    double? purchasePrice,
    double? avgCostPrice,
    double? salePrice,
    double? currentStock,
    double? minStockAlert,
    double? damagedStock,
    bool? isActive,
    String? createdAt,
    String? updatedAt,
  }) {
    return ProductModel(
      id: id ?? this.id,
      categoryId: categoryId ?? this.categoryId,
      categoryName: categoryName ?? this.categoryName,
      name: name ?? this.name,
      nameUr: nameUr ?? this.nameUr,
      sku: sku ?? this.sku,
      barcode: barcode ?? this.barcode,
      unit: unit ?? this.unit,
      imagePath: imagePath ?? this.imagePath,
      purchasePrice: purchasePrice ?? this.purchasePrice,
      avgCostPrice: avgCostPrice ?? this.avgCostPrice,
      salePrice: salePrice ?? this.salePrice,
      currentStock: currentStock ?? this.currentStock,
      minStockAlert: minStockAlert ?? this.minStockAlert,
      damagedStock: damagedStock ?? this.damagedStock,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

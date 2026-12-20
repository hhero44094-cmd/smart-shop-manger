class ExpenseCategory {
  final int? id;
  final String name;
  final String nameUr;
  final String iconName;
  final String colorHex;
  final bool isDefault;
  final bool isActive;
  final String createdAt;

  const ExpenseCategory({
    this.id,
    required this.name,
    this.nameUr = '',
    this.iconName = 'receipt',
    this.colorHex = '#16A36A',
    this.isDefault = false,
    this.isActive = true,
    required this.createdAt,
  });

  factory ExpenseCategory.fromMap(Map<String, dynamic> map) {
    return ExpenseCategory(
      id: map['id'] as int?,
      name: (map['name'] as String?) ?? '',
      nameUr: (map['name_ur'] as String?) ?? '',
      iconName: (map['icon_name'] as String?) ?? 'receipt',
      colorHex: (map['color_hex'] as String?) ?? '#16A36A',
      isDefault: ((map['is_default'] as int?) ?? 0) == 1,
      isActive: ((map['is_active'] as int?) ?? 1) == 1,
      createdAt: (map['created_at'] as String?) ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'name': name,
      'name_ur': nameUr,
      'icon_name': iconName,
      'color_hex': colorHex,
      'is_default': isDefault ? 1 : 0,
      'is_active': isActive ? 1 : 0,
      'created_at': createdAt,
    };
  }

  ExpenseCategory copyWith({
    int? id,
    String? name,
    String? nameUr,
    String? iconName,
    String? colorHex,
    bool? isDefault,
    bool? isActive,
    String? createdAt,
  }) {
    return ExpenseCategory(
      id: id ?? this.id,
      name: name ?? this.name,
      nameUr: nameUr ?? this.nameUr,
      iconName: iconName ?? this.iconName,
      colorHex: colorHex ?? this.colorHex,
      isDefault: isDefault ?? this.isDefault,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}

class Expense {
  final int? id;
  final int expenseCategoryId;
  final String categoryName;
  final String title;
  final String paidTo;
  final double amount;
  final String paymentMethod;
  final String notes;
  final String? receiptImagePath;
  final bool isVoid;
  final String expenseDate;
  final String createdAt;
  final String updatedAt;

  const Expense({
    this.id,
    required this.expenseCategoryId,
    required this.categoryName,
    required this.title,
    this.paidTo = '',
    required this.amount,
    this.paymentMethod = 'CASH',
    this.notes = '',
    this.receiptImagePath,
    this.isVoid = false,
    required this.expenseDate,
    required this.createdAt,
    required this.updatedAt,
  });

  factory Expense.fromMap(Map<String, dynamic> map) {
    return Expense(
      id: map['id'] as int?,
      expenseCategoryId: (map['expense_category_id'] as int?) ?? 0,
      categoryName: (map['category_name'] as String?) ?? '',
      title: (map['title'] as String?) ?? '',
      paidTo: (map['paid_to'] as String?) ?? '',
      amount: ((map['amount'] as num?) ?? 0).toDouble(),
      paymentMethod: (map['payment_method'] as String?) ?? 'CASH',
      notes: (map['notes'] as String?) ?? '',
      receiptImagePath: map['receipt_image_path'] as String?,
      isVoid: ((map['is_void'] as int?) ?? 0) == 1,
      expenseDate: (map['expense_date'] as String?) ?? '',
      createdAt: (map['created_at'] as String?) ?? '',
      updatedAt: (map['updated_at'] as String?) ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'expense_category_id': expenseCategoryId,
      'category_name': categoryName,
      'title': title,
      'paid_to': paidTo,
      'amount': amount,
      'payment_method': paymentMethod,
      'notes': notes,
      'receipt_image_path': receiptImagePath,
      'is_void': isVoid ? 1 : 0,
      'expense_date': expenseDate,
      'created_at': createdAt,
      'updated_at': updatedAt,
    };
  }

  Expense copyWith({
    int? id,
    int? expenseCategoryId,
    String? categoryName,
    String? title,
    String? paidTo,
    double? amount,
    String? paymentMethod,
    String? notes,
    String? receiptImagePath,
    bool? isVoid,
    String? expenseDate,
    String? createdAt,
    String? updatedAt,
  }) {
    return Expense(
      id: id ?? this.id,
      expenseCategoryId: expenseCategoryId ?? this.expenseCategoryId,
      categoryName: categoryName ?? this.categoryName,
      title: title ?? this.title,
      paidTo: paidTo ?? this.paidTo,
      amount: amount ?? this.amount,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      notes: notes ?? this.notes,
      receiptImagePath: receiptImagePath ?? this.receiptImagePath,
      isVoid: isVoid ?? this.isVoid,
      expenseDate: expenseDate ?? this.expenseDate,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

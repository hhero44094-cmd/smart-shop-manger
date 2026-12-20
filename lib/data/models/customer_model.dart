class CustomerModel {
  final int? id;
  final String name;
  final String phone;
  final String address;
  final double openingBalance;
  final double currentBalance;
  final double creditLimit;
  final String notes;
  final bool isActive;
  final String createdAt;
  final String updatedAt;

  const CustomerModel({
    this.id,
    required this.name,
    this.phone = '',
    this.address = '',
    this.openingBalance = 0,
    this.currentBalance = 0,
    this.creditLimit = 0,
    this.notes = '',
    this.isActive = true,
    required this.createdAt,
    required this.updatedAt,
  });

  bool get hasDueBalance => currentBalance > 0;

  factory CustomerModel.fromMap(Map<String, dynamic> map) {
    return CustomerModel(
      id: map['id'] as int?,
      name: (map['name'] as String?) ?? '',
      phone: (map['phone'] as String?) ?? '',
      address: (map['address'] as String?) ?? '',
      openingBalance: ((map['opening_balance'] as num?) ?? 0).toDouble(),
      currentBalance: ((map['current_balance'] as num?) ?? 0).toDouble(),
      creditLimit: ((map['credit_limit'] as num?) ?? 0).toDouble(),
      notes: (map['notes'] as String?) ?? '',
      isActive: ((map['is_active'] as int?) ?? 1) == 1,
      createdAt: (map['created_at'] as String?) ?? '',
      updatedAt: (map['updated_at'] as String?) ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'name': name,
      'phone': phone,
      'address': address,
      'opening_balance': openingBalance,
      'current_balance': currentBalance,
      'credit_limit': creditLimit,
      'notes': notes,
      'is_active': isActive ? 1 : 0,
      'created_at': createdAt,
      'updated_at': updatedAt,
    };
  }

  CustomerModel copyWith({
    int? id,
    String? name,
    String? phone,
    String? address,
    double? openingBalance,
    double? currentBalance,
    double? creditLimit,
    String? notes,
    bool? isActive,
    String? createdAt,
    String? updatedAt,
  }) {
    return CustomerModel(
      id: id ?? this.id,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      address: address ?? this.address,
      openingBalance: openingBalance ?? this.openingBalance,
      currentBalance: currentBalance ?? this.currentBalance,
      creditLimit: creditLimit ?? this.creditLimit,
      notes: notes ?? this.notes,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

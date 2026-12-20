class SupplierModel {
  final int? id;
  final String companyName;
  final String contactPerson;
  final String phone;
  final String address;
  final double openingBalance;
  final double currentBalance;
  final String notes;
  final bool isActive;
  final String createdAt;
  final String updatedAt;

  const SupplierModel({
    this.id,
    required this.companyName,
    this.contactPerson = '',
    this.phone = '',
    this.address = '',
    this.openingBalance = 0,
    this.currentBalance = 0,
    this.notes = '',
    this.isActive = true,
    required this.createdAt,
    required this.updatedAt,
  });

  bool get hasPayableBalance => currentBalance > 0;

  factory SupplierModel.fromMap(Map<String, dynamic> map) {
    return SupplierModel(
      id: map['id'] as int?,
      companyName: (map['company_name'] as String?) ?? '',
      contactPerson: (map['contact_person'] as String?) ?? '',
      phone: (map['phone'] as String?) ?? '',
      address: (map['address'] as String?) ?? '',
      openingBalance: ((map['opening_balance'] as num?) ?? 0).toDouble(),
      currentBalance: ((map['current_balance'] as num?) ?? 0).toDouble(),
      notes: (map['notes'] as String?) ?? '',
      isActive: ((map['is_active'] as int?) ?? 1) == 1,
      createdAt: (map['created_at'] as String?) ?? '',
      updatedAt: (map['updated_at'] as String?) ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'company_name': companyName,
      'contact_person': contactPerson,
      'phone': phone,
      'address': address,
      'opening_balance': openingBalance,
      'current_balance': currentBalance,
      'notes': notes,
      'is_active': isActive ? 1 : 0,
      'created_at': createdAt,
      'updated_at': updatedAt,
    };
  }

  SupplierModel copyWith({
    int? id,
    String? companyName,
    String? contactPerson,
    String? phone,
    String? address,
    double? openingBalance,
    double? currentBalance,
    String? notes,
    bool? isActive,
    String? createdAt,
    String? updatedAt,
  }) {
    return SupplierModel(
      id: id ?? this.id,
      companyName: companyName ?? this.companyName,
      contactPerson: contactPerson ?? this.contactPerson,
      phone: phone ?? this.phone,
      address: address ?? this.address,
      openingBalance: openingBalance ?? this.openingBalance,
      currentBalance: currentBalance ?? this.currentBalance,
      notes: notes ?? this.notes,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

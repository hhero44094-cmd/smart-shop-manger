class UserModel {
  final int? id;
  final String fullName;
  final String role;
  final String pinHash;
  final bool biometricEnabled;
  final bool isActive;
  final String? lastLoginAt;
  final String createdAt;
  final String updatedAt;

  const UserModel({
    this.id,
    required this.fullName,
    this.role = 'OWNER',
    required this.pinHash,
    this.biometricEnabled = false,
    this.isActive = true,
    this.lastLoginAt,
    required this.createdAt,
    required this.updatedAt,
  });

  factory UserModel.fromMap(Map<String, dynamic> map) {
    return UserModel(
      id: map['id'] as int?,
      fullName: (map['full_name'] as String?) ?? '',
      role: (map['role'] as String?) ?? 'OWNER',
      pinHash: (map['pin_hash'] as String?) ?? '',
      biometricEnabled: ((map['biometric_enabled'] as int?) ?? 0) == 1,
      isActive: ((map['is_active'] as int?) ?? 1) == 1,
      lastLoginAt: map['last_login_at'] as String?,
      createdAt: (map['created_at'] as String?) ?? '',
      updatedAt: (map['updated_at'] as String?) ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'full_name': fullName,
      'role': role,
      'pin_hash': pinHash,
      'biometric_enabled': biometricEnabled ? 1 : 0,
      'is_active': isActive ? 1 : 0,
      'last_login_at': lastLoginAt,
      'created_at': createdAt,
      'updated_at': updatedAt,
    };
  }

  UserModel copyWith({
    int? id,
    String? fullName,
    String? role,
    String? pinHash,
    bool? biometricEnabled,
    bool? isActive,
    String? lastLoginAt,
    String? createdAt,
    String? updatedAt,
  }) {
    return UserModel(
      id: id ?? this.id,
      fullName: fullName ?? this.fullName,
      role: role ?? this.role,
      pinHash: pinHash ?? this.pinHash,
      biometricEnabled: biometricEnabled ?? this.biometricEnabled,
      isActive: isActive ?? this.isActive,
      lastLoginAt: lastLoginAt ?? this.lastLoginAt,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

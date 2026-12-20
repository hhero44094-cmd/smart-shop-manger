class CategoryModel {
  final int? id;
  final String name;
  final String nameUr;
  final String colorHex;
  final bool isActive;
  final String createdAt;

  const CategoryModel({
    this.id,
    required this.name,
    this.nameUr = '',
    this.colorHex = '#16A36A',
    this.isActive = true,
    required this.createdAt,
  });

  factory CategoryModel.fromMap(Map<String, dynamic> map) {
    return CategoryModel(
      id: map['id'] as int?,
      name: (map['name'] as String?) ?? '',
      nameUr: (map['name_ur'] as String?) ?? '',
      colorHex: (map['color_hex'] as String?) ?? '#16A36A',
      isActive: ((map['is_active'] as int?) ?? 1) == 1,
      createdAt: (map['created_at'] as String?) ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'name': name,
      'name_ur': nameUr,
      'color_hex': colorHex,
      'is_active': isActive ? 1 : 0,
      'created_at': createdAt,
    };
  }

  CategoryModel copyWith({
    int? id,
    String? name,
    String? nameUr,
    String? colorHex,
    bool? isActive,
    String? createdAt,
  }) {
    return CategoryModel(
      id: id ?? this.id,
      name: name ?? this.name,
      nameUr: nameUr ?? this.nameUr,
      colorHex: colorHex ?? this.colorHex,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}

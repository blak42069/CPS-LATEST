import 'package:uuid/uuid.dart';

class CategoryModel {
  final String id;
  final String name;
  final String? description;
  final List<SubcategoryModel> subcategories;

  CategoryModel({
    String? id,
    required this.name,
    this.description,
    List<SubcategoryModel>? subcategories,
  }) : id = id ?? const Uuid().v4(),
       subcategories = subcategories ?? [];

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'description': description,
      'subcategories': subcategories
          .map((subcategory) => subcategory.toMap())
          .toList(),
    };
  }

  factory CategoryModel.fromMap(Map<String, dynamic> map, String id) {
    return CategoryModel(
      id: id,
      name: (map['name'] as String?) ?? '',
      description: map['description'] as String?,
      subcategories: map['subcategories'] != null
          ? List<SubcategoryModel>.from(
              (map['subcategories'] as List<dynamic>).map((subcategory) {
                final subcategoryMap = subcategory as Map<String, dynamic>;
                return SubcategoryModel.fromMap(
                  subcategoryMap,
                  (subcategoryMap['id'] as String?) ?? '',
                );
              }),
            )
          : [],
    );
  }

  CategoryModel copyWith({
    String? id,
    String? name,
    String? description,
    List<SubcategoryModel>? subcategories,
  }) {
    return CategoryModel(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      subcategories: subcategories ?? this.subcategories,
    );
  }
}

class SubcategoryModel {
  final String id;
  final String name;
  final String? description;
  final String categoryId;

  SubcategoryModel({
    String? id,
    required this.name,
    this.description,
    required this.categoryId,
  }) : id = id ?? const Uuid().v4();

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'description': description,
      'categoryId': categoryId,
    };
  }

  factory SubcategoryModel.fromMap(Map<String, dynamic> map, String id) {
    return SubcategoryModel(
      id: id,
      name: (map['name'] as String?) ?? '',
      description: map['description'] as String?,
      categoryId: (map['categoryId'] as String?) ?? '',
    );
  }

  SubcategoryModel copyWith({
    String? id,
    String? name,
    String? description,
    String? categoryId,
  }) {
    return SubcategoryModel(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      categoryId: categoryId ?? this.categoryId,
    );
  }
}

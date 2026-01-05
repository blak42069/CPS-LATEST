import '../utils/validators.dart';

class ItemModel {
  final String id;
  final String supplierCode;
  final String supplierName;
  final String description;
  final double unitPrice;
  final String addedByUserName;
  final String addedByUserPin;
  final List<String>? images;
  final List<String>? archivedImages;
  final String? categoryId;
  final String? subcategoryId;
  final String? categoryName;
  final String? subcategoryName;
  final String? modelNumber;
  final bool noModelNumber;

  // Stock management fields
  final bool inStockWithUs;
  final int? stockQuantity;
  final bool inStockWithSupplier;

  // Discontinued fields
  final bool isDiscontinued;
  final String? replacementItemId;
  final bool noReplacement;

  // Manufacturer information
  final String? manufacturerUrl;

  ItemModel({
    required this.id,
    required this.supplierCode,
    required this.supplierName,
    required this.description,
    required this.unitPrice,
    required this.addedByUserName,
    required this.addedByUserPin,
    this.images,
    this.archivedImages,
    this.categoryId,
    this.subcategoryId,
    this.categoryName,
    this.subcategoryName,
    this.modelNumber,
    this.noModelNumber = false,
    this.inStockWithUs = false,
    this.stockQuantity,
    this.inStockWithSupplier = false,
    this.isDiscontinued = false,
    this.replacementItemId,
    this.noReplacement = false,
    this.manufacturerUrl,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'supplierCode': supplierCode,
      'supplierName': supplierName,
      'description': description,
      'unitPrice': unitPrice,
      'addedByUserName': addedByUserName,
      'addedByUserPin': addedByUserPin,
      'images': images,
      'archivedImages': archivedImages,
      'categoryId': categoryId,
      'subcategoryId': subcategoryId,
      'categoryName': categoryName,
      'subcategoryName': subcategoryName,
      'modelNumber': modelNumber,
      'noModelNumber': noModelNumber,
      'inStockWithUs': inStockWithUs,
      'stockQuantity': stockQuantity,
      'inStockWithSupplier': inStockWithSupplier,
      'isDiscontinued': isDiscontinued,
      'replacementItemId': replacementItemId,
      'noReplacement': noReplacement,
      'manufacturerUrl': manufacturerUrl,
    };
  }

  factory ItemModel.fromMap(Map<String, dynamic> map, String id) {
    return ItemModel(
      id: id,
      supplierCode: (map['supplierCode'] as String?) ?? '',
      supplierName: (map['supplierName'] as String?) ?? '',
      description: (map['description'] as String?) ?? '',
      unitPrice: map['unitPrice'] is double
          ? (map['unitPrice'] as double)
          : double.parse(((map['unitPrice'] as num?) ?? 0.0).toString()),
      addedByUserName: (map['addedByUserName'] as String?) ?? '',
      addedByUserPin: (map['addedByUserPin'] as String?) ?? '',
      images: map['images'] != null
          ? List<String>.from((map['images'] as List<dynamic>))
          : null,
      archivedImages: map['archivedImages'] != null
          ? List<String>.from((map['archivedImages'] as List<dynamic>))
          : null,
      categoryId: map['categoryId'] as String?,
      subcategoryId: map['subcategoryId'] as String?,
      categoryName: map['categoryName'] as String?,
      subcategoryName: map['subcategoryName'] as String?,
      modelNumber: map['modelNumber'] as String?,
      noModelNumber: (map['noModelNumber'] as bool?) ?? false,
      inStockWithUs: (map['inStockWithUs'] as bool?) ?? false,
      stockQuantity: map['stockQuantity'] as int?,
      inStockWithSupplier: (map['inStockWithSupplier'] as bool?) ?? false,
      isDiscontinued: (map['isDiscontinued'] as bool?) ?? false,
      replacementItemId: map['replacementItemId'] as String?,
      noReplacement: (map['noReplacement'] as bool?) ?? false,
      manufacturerUrl: map['manufacturerUrl'] as String?,
    );
  }

  ItemModel copyWith({
    String? id,
    String? supplierCode,
    String? supplierName,
    String? description,
    double? unitPrice,
    String? addedByUserName,
    String? addedByUserPin,
    List<String>? images,
    List<String>? archivedImages,
    String? categoryId,
    String? subcategoryId,
    String? categoryName,
    String? subcategoryName,
    String? modelNumber,
    bool? noModelNumber,
    bool? inStockWithUs,
    int? stockQuantity,
    bool? inStockWithSupplier,
    bool? isDiscontinued,
    String? replacementItemId,
    bool? noReplacement,
    String? manufacturerUrl,
  }) {
    return ItemModel(
      id: id ?? this.id,
      supplierCode: supplierCode ?? this.supplierCode,
      supplierName: supplierName ?? this.supplierName,
      description: description ?? this.description,
      unitPrice: unitPrice ?? this.unitPrice,
      addedByUserName: addedByUserName ?? this.addedByUserName,
      addedByUserPin: addedByUserPin ?? this.addedByUserPin,
      images: images ?? this.images,
      archivedImages: archivedImages ?? this.archivedImages,
      categoryId: categoryId ?? this.categoryId,
      subcategoryId: subcategoryId ?? this.subcategoryId,
      categoryName: categoryName ?? this.categoryName,
      subcategoryName: subcategoryName ?? this.subcategoryName,
      modelNumber: modelNumber ?? this.modelNumber,
      noModelNumber: noModelNumber ?? this.noModelNumber,
      inStockWithUs: inStockWithUs ?? this.inStockWithUs,
      stockQuantity: stockQuantity ?? this.stockQuantity,
      inStockWithSupplier: inStockWithSupplier ?? this.inStockWithSupplier,
      isDiscontinued: isDiscontinued ?? this.isDiscontinued,
      replacementItemId: replacementItemId ?? this.replacementItemId,
      noReplacement: noReplacement ?? this.noReplacement,
      manufacturerUrl: manufacturerUrl ?? this.manufacturerUrl,
    );
  }

  /// Validate the item
  List<String> validate() {
    final errors = <String>[];

    // Validate supplier code
    final supplierCodeError = Validators.required(
      supplierCode,
      fieldName: 'Supplier code',
    );
    if (supplierCodeError != null) errors.add(supplierCodeError);

    // Validate supplier name
    final supplierNameError = Validators.required(
      supplierName,
      fieldName: 'Supplier name',
    );
    if (supplierNameError != null) errors.add(supplierNameError);

    // Validate description
    final descriptionError = Validators.required(
      description,
      fieldName: 'Description',
    );
    if (descriptionError != null) errors.add(descriptionError);

    // Validate unit price
    if (unitPrice <= 0) {
      errors.add('Unit price must be greater than 0');
    }

    // Validate model number if not disabled
    if (!noModelNumber && (modelNumber == null || modelNumber!.isEmpty)) {
      errors.add('Model number is required (or check "No Model Number")');
    }

    return errors;
  }
}

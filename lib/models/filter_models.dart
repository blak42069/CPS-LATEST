/// Filter criteria for items
class ItemFilterCriteria {
  final String? searchText;
  final double? minPrice;
  final double? maxPrice;
  final String? category;
  final String? subcategory;
  final String? supplierName;
  final bool? hasImage;
  final bool? inStockWithSupplier;
  final bool? inStockWithUs;

  ItemFilterCriteria({
    this.searchText,
    this.minPrice,
    this.maxPrice,
    this.category,
    this.subcategory,
    this.supplierName,
    this.hasImage,
    this.inStockWithSupplier,
    this.inStockWithUs,
  });

  bool get hasActiveFilters =>
      searchText != null ||
      minPrice != null ||
      maxPrice != null ||
      category != null ||
      subcategory != null ||
      supplierName != null ||
      hasImage != null ||
      inStockWithSupplier != null ||
      inStockWithUs != null;

  int get activeFilterCount {
    int count = 0;
    if (searchText != null && searchText!.isNotEmpty) count++;
    if (minPrice != null) count++;
    if (maxPrice != null) count++;
    if (category != null) count++;
    if (subcategory != null) count++;
    if (supplierName != null) count++;
    if (hasImage != null) count++;
    if (inStockWithSupplier != null) count++;
    if (inStockWithUs != null) count++;
    return count;
  }

  ItemFilterCriteria copyWith({
    String? searchText,
    double? minPrice,
    double? maxPrice,
    String? category,
    String? subcategory,
    String? supplierName,
    bool? hasImage,
    bool? inStockWithSupplier,
    bool? inStockWithUs,
    bool clearSearchText = false,
    bool clearMinPrice = false,
    bool clearMaxPrice = false,
    bool clearCategory = false,
    bool clearSubcategory = false,
    bool clearSupplierName = false,
    bool clearHasImage = false,
    bool clearInStockWithSupplier = false,
    bool clearInStockWithUs = false,
  }) {
    return ItemFilterCriteria(
      searchText: clearSearchText ? null : (searchText ?? this.searchText),
      minPrice: clearMinPrice ? null : (minPrice ?? this.minPrice),
      maxPrice: clearMaxPrice ? null : (maxPrice ?? this.maxPrice),
      category: clearCategory ? null : (category ?? this.category),
      subcategory: clearSubcategory ? null : (subcategory ?? this.subcategory),
      supplierName: clearSupplierName
          ? null
          : (supplierName ?? this.supplierName),
      hasImage: clearHasImage ? null : (hasImage ?? this.hasImage),
      inStockWithSupplier: clearInStockWithSupplier
          ? null
          : (inStockWithSupplier ?? this.inStockWithSupplier),
      inStockWithUs: clearInStockWithUs
          ? null
          : (inStockWithUs ?? this.inStockWithUs),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'searchText': searchText,
      'minPrice': minPrice,
      'maxPrice': maxPrice,
      'category': category,
      'subcategory': subcategory,
      'supplierName': supplierName,
      'hasImage': hasImage,
      'inStockWithSupplier': inStockWithSupplier,
      'inStockWithUs': inStockWithUs,
    };
  }

  factory ItemFilterCriteria.fromJson(Map<String, dynamic> json) {
    return ItemFilterCriteria(
      searchText: json['searchText'] as String?,
      minPrice: (json['minPrice'] as num?)?.toDouble(),
      maxPrice: (json['maxPrice'] as num?)?.toDouble(),
      category: json['category'] as String?,
      subcategory: json['subcategory'] as String?,
      supplierName: json['supplierName'] as String?,
      hasImage: json['hasImage'] as bool?,
      inStockWithSupplier: json['inStockWithSupplier'] as bool?,
      inStockWithUs: json['inStockWithUs'] as bool?,
    );
  }
}

/// Filter criteria for quotes
class QuoteFilterCriteria {
  final String? searchText;
  final DateTime? startDate;
  final DateTime? endDate;
  final String? status; // 'Quote', 'Proforma Invoice', 'Invoice'
  final String? clientId;
  final String? clientName;
  final double? minAmount;
  final double? maxAmount;
  final String? createdByUserId;

  QuoteFilterCriteria({
    this.searchText,
    this.startDate,
    this.endDate,
    this.status,
    this.clientId,
    this.clientName,
    this.minAmount,
    this.maxAmount,
    this.createdByUserId,
  });

  bool get hasActiveFilters =>
      searchText != null ||
      startDate != null ||
      endDate != null ||
      status != null ||
      clientId != null ||
      clientName != null ||
      minAmount != null ||
      maxAmount != null ||
      createdByUserId != null;

  int get activeFilterCount {
    int count = 0;
    if (searchText != null && searchText!.isNotEmpty) count++;
    if (startDate != null) count++;
    if (endDate != null) count++;
    if (status != null) count++;
    if (clientId != null) count++;
    if (clientName != null) count++;
    if (minAmount != null) count++;
    if (maxAmount != null) count++;
    if (createdByUserId != null) count++;
    return count;
  }

  QuoteFilterCriteria copyWith({
    String? searchText,
    DateTime? startDate,
    DateTime? endDate,
    String? status,
    String? clientId,
    String? clientName,
    double? minAmount,
    double? maxAmount,
    String? createdByUserId,
    bool clearSearchText = false,
    bool clearStartDate = false,
    bool clearEndDate = false,
    bool clearStatus = false,
    bool clearClientId = false,
    bool clearClientName = false,
    bool clearMinAmount = false,
    bool clearMaxAmount = false,
    bool clearCreatedByUserId = false,
  }) {
    return QuoteFilterCriteria(
      searchText: clearSearchText ? null : (searchText ?? this.searchText),
      startDate: clearStartDate ? null : (startDate ?? this.startDate),
      endDate: clearEndDate ? null : (endDate ?? this.endDate),
      status: clearStatus ? null : (status ?? this.status),
      clientId: clearClientId ? null : (clientId ?? this.clientId),
      clientName: clearClientName ? null : (clientName ?? this.clientName),
      minAmount: clearMinAmount ? null : (minAmount ?? this.minAmount),
      maxAmount: clearMaxAmount ? null : (maxAmount ?? this.maxAmount),
      createdByUserId: clearCreatedByUserId
          ? null
          : (createdByUserId ?? this.createdByUserId),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'searchText': searchText,
      'startDate': startDate?.toIso8601String(),
      'endDate': endDate?.toIso8601String(),
      'status': status,
      'clientId': clientId,
      'clientName': clientName,
      'minAmount': minAmount,
      'maxAmount': maxAmount,
      'createdByUserId': createdByUserId,
    };
  }

  factory QuoteFilterCriteria.fromJson(Map<String, dynamic> json) {
    return QuoteFilterCriteria(
      searchText: json['searchText'] as String?,
      startDate: json['startDate'] != null
          ? DateTime.parse(json['startDate'] as String)
          : null,
      endDate: json['endDate'] != null
          ? DateTime.parse(json['endDate'] as String)
          : null,
      status: json['status'] as String?,
      clientId: json['clientId'] as String?,
      clientName: json['clientName'] as String?,
      minAmount: (json['minAmount'] as num?)?.toDouble(),
      maxAmount: (json['maxAmount'] as num?)?.toDouble(),
      createdByUserId: json['createdByUserId'] as String?,
    );
  }
}

/// Filter criteria for clients
class ClientFilterCriteria {
  final String? searchText;
  final bool? hasVatNumber;
  final bool? hasEmail;
  final bool? hasPhone;
  final DateTime? createdAfter;
  final DateTime? createdBefore;

  ClientFilterCriteria({
    this.searchText,
    this.hasVatNumber,
    this.hasEmail,
    this.hasPhone,
    this.createdAfter,
    this.createdBefore,
  });

  bool get hasActiveFilters =>
      searchText != null ||
      hasVatNumber != null ||
      hasEmail != null ||
      hasPhone != null ||
      createdAfter != null ||
      createdBefore != null;

  int get activeFilterCount {
    int count = 0;
    if (searchText != null && searchText!.isNotEmpty) count++;
    if (hasVatNumber != null) count++;
    if (hasEmail != null) count++;
    if (hasPhone != null) count++;
    if (createdAfter != null) count++;
    if (createdBefore != null) count++;
    return count;
  }

  ClientFilterCriteria copyWith({
    String? searchText,
    bool? hasVatNumber,
    bool? hasEmail,
    bool? hasPhone,
    DateTime? createdAfter,
    DateTime? createdBefore,
    bool clearSearchText = false,
    bool clearHasVatNumber = false,
    bool clearHasEmail = false,
    bool clearHasPhone = false,
    bool clearCreatedAfter = false,
    bool clearCreatedBefore = false,
  }) {
    return ClientFilterCriteria(
      searchText: clearSearchText ? null : (searchText ?? this.searchText),
      hasVatNumber: clearHasVatNumber
          ? null
          : (hasVatNumber ?? this.hasVatNumber),
      hasEmail: clearHasEmail ? null : (hasEmail ?? this.hasEmail),
      hasPhone: clearHasPhone ? null : (hasPhone ?? this.hasPhone),
      createdAfter: clearCreatedAfter
          ? null
          : (createdAfter ?? this.createdAfter),
      createdBefore: clearCreatedBefore
          ? null
          : (createdBefore ?? this.createdBefore),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'searchText': searchText,
      'hasVatNumber': hasVatNumber,
      'hasEmail': hasEmail,
      'hasPhone': hasPhone,
      'createdAfter': createdAfter?.toIso8601String(),
      'createdBefore': createdBefore?.toIso8601String(),
    };
  }

  factory ClientFilterCriteria.fromJson(Map<String, dynamic> json) {
    return ClientFilterCriteria(
      searchText: json['searchText'] as String?,
      hasVatNumber: json['hasVatNumber'] as bool?,
      hasEmail: json['hasEmail'] as bool?,
      hasPhone: json['hasPhone'] as bool?,
      createdAfter: json['createdAfter'] != null
          ? DateTime.parse(json['createdAfter'] as String)
          : null,
      createdBefore: json['createdBefore'] != null
          ? DateTime.parse(json['createdBefore'] as String)
          : null,
    );
  }
}

/// Search preset for saving common filter combinations
class SearchPreset {
  final String id;
  final String name;
  final String entityType; // 'items', 'quotes', 'clients'
  final Map<String, dynamic> filterData;
  final DateTime createdAt;

  SearchPreset({
    required this.id,
    required this.name,
    required this.entityType,
    required this.filterData,
    required this.createdAt,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'entityType': entityType,
      'filterData': filterData,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory SearchPreset.fromJson(Map<String, dynamic> json) {
    return SearchPreset(
      id: json['id'] as String,
      name: json['name'] as String,
      entityType: json['entityType'] as String,
      filterData: Map<String, dynamic>.from(json['filterData'] as Map),
      createdAt: DateTime.parse(json['createdAt'] as String),
    );
  }
}

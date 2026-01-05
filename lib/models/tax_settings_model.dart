/// Model for tax settings
class TaxSettingsModel {
  final String id;
  final String name;
  final double rate;
  final bool isDefault;
  final bool isActive;
  final String? description;
  final DateTime createdAt;
  final DateTime updatedAt;

  TaxSettingsModel({
    required this.id,
    required this.name,
    required this.rate,
    this.isDefault = false,
    this.isActive = true,
    this.description,
    required this.createdAt,
    required this.updatedAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'rate': rate,
      'is_default': isDefault,
      'is_active': isActive,
      'description': description,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  factory TaxSettingsModel.fromMap(Map<String, dynamic> map) {
    return TaxSettingsModel(
      id: map['id'] as String,
      name: map['name'] as String,
      rate: (map['rate'] as num).toDouble(),
      isDefault: map['is_default'] as bool? ?? false,
      isActive: map['is_active'] as bool? ?? true,
      description: map['description'] as String?,
      createdAt: DateTime.parse(map['created_at'] as String),
      updatedAt: DateTime.parse(map['updated_at'] as String),
    );
  }

  TaxSettingsModel copyWith({
    String? id,
    String? name,
    double? rate,
    bool? isDefault,
    bool? isActive,
    String? description,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return TaxSettingsModel(
      id: id ?? this.id,
      name: name ?? this.name,
      rate: rate ?? this.rate,
      isDefault: isDefault ?? this.isDefault,
      isActive: isActive ?? this.isActive,
      description: description ?? this.description,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

/// Model for company settings
class CompanySettingsModel {
  final String id;
  final String companyName;
  final String? companyAddress;
  final String? companyPhone;
  final String? companyEmail;
  final String? companyWebsite;
  final String? companyLogo;
  final String? taxNumber;
  final String? registrationNumber;
  final String? bankName;
  final String? bankAccountNumber;
  final String? bankBranch;
  final DateTime updatedAt;

  CompanySettingsModel({
    required this.id,
    required this.companyName,
    this.companyAddress,
    this.companyPhone,
    this.companyEmail,
    this.companyWebsite,
    this.companyLogo,
    this.taxNumber,
    this.registrationNumber,
    this.bankName,
    this.bankAccountNumber,
    this.bankBranch,
    required this.updatedAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'company_name': companyName,
      'company_address': companyAddress,
      'company_phone': companyPhone,
      'company_email': companyEmail,
      'company_website': companyWebsite,
      'company_logo': companyLogo,
      'tax_number': taxNumber,
      'registration_number': registrationNumber,
      'bank_name': bankName,
      'bank_account_number': bankAccountNumber,
      'bank_branch': bankBranch,
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  factory CompanySettingsModel.fromMap(Map<String, dynamic> map) {
    return CompanySettingsModel(
      id: map['id'] as String,
      companyName: map['company_name'] as String,
      companyAddress: map['company_address'] as String?,
      companyPhone: map['company_phone'] as String?,
      companyEmail: map['company_email'] as String?,
      companyWebsite: map['company_website'] as String?,
      companyLogo: map['company_logo'] as String?,
      taxNumber: map['tax_number'] as String?,
      registrationNumber: map['registration_number'] as String?,
      bankName: map['bank_name'] as String?,
      bankAccountNumber: map['bank_account_number'] as String?,
      bankBranch: map['bank_branch'] as String?,
      updatedAt: DateTime.parse(map['updated_at'] as String),
    );
  }

  CompanySettingsModel copyWith({
    String? id,
    String? companyName,
    String? companyAddress,
    String? companyPhone,
    String? companyEmail,
    String? companyWebsite,
    String? companyLogo,
    String? taxNumber,
    String? registrationNumber,
    String? bankName,
    String? bankAccountNumber,
    String? bankBranch,
    DateTime? updatedAt,
  }) {
    return CompanySettingsModel(
      id: id ?? this.id,
      companyName: companyName ?? this.companyName,
      companyAddress: companyAddress ?? this.companyAddress,
      companyPhone: companyPhone ?? this.companyPhone,
      companyEmail: companyEmail ?? this.companyEmail,
      companyWebsite: companyWebsite ?? this.companyWebsite,
      companyLogo: companyLogo ?? this.companyLogo,
      taxNumber: taxNumber ?? this.taxNumber,
      registrationNumber: registrationNumber ?? this.registrationNumber,
      bankName: bankName ?? this.bankName,
      bankAccountNumber: bankAccountNumber ?? this.bankAccountNumber,
      bankBranch: bankBranch ?? this.bankBranch,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

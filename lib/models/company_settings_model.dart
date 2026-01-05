import 'package:uuid/uuid.dart';

/// Model for company settings
class CompanySettingsModel {
  final String id;
  final String companyName;
  final String? tradingName;
  final String? registrationNumber;
  final String? taxNumber;
  final String? vatNumber;
  final String? addressLine1;
  final String? addressLine2;
  final String? city;
  final String? province;
  final String? postalCode;
  final String country;
  final String? phone;
  final String? mobile;
  final String? email;
  final String? website;
  final String? logoUrl;
  final String? bankName;
  final String? bankAccountNumber;
  final String? bankBranchCode;
  final String? bankAccountType;
  final String? termsAndConditions;
  final String? footerText;
  final bool isActive;
  final DateTime createdAt;
  final DateTime updatedAt;

  CompanySettingsModel({
    required this.id,
    required this.companyName,
    this.tradingName,
    this.registrationNumber,
    this.taxNumber,
    this.vatNumber,
    this.addressLine1,
    this.addressLine2,
    this.city,
    this.province,
    this.postalCode,
    this.country = 'South Africa',
    this.phone,
    this.mobile,
    this.email,
    this.website,
    this.logoUrl,
    this.bankName,
    this.bankAccountNumber,
    this.bankBranchCode,
    this.bankAccountType,
    this.termsAndConditions,
    this.footerText,
    this.isActive = true,
    required this.createdAt,
    required this.updatedAt,
  });

  /// Create a new company settings instance with default values
  factory CompanySettingsModel.create({
    required String companyName,
    String? tradingName,
    String? registrationNumber,
    String? taxNumber,
    String? vatNumber,
    String? addressLine1,
    String? addressLine2,
    String? city,
    String? province,
    String? postalCode,
    String country = 'South Africa',
    String? phone,
    String? mobile,
    String? email,
    String? website,
    String? logoUrl,
    String? bankName,
    String? bankAccountNumber,
    String? bankBranchCode,
    String? bankAccountType,
    String? termsAndConditions,
    String? footerText,
    bool isActive = true,
  }) {
    final now = DateTime.now();
    return CompanySettingsModel(
      id: const Uuid().v4(),
      companyName: companyName,
      tradingName: tradingName,
      registrationNumber: registrationNumber,
      taxNumber: taxNumber,
      vatNumber: vatNumber,
      addressLine1: addressLine1,
      addressLine2: addressLine2,
      city: city,
      province: province,
      postalCode: postalCode,
      country: country,
      phone: phone,
      mobile: mobile,
      email: email,
      website: website,
      logoUrl: logoUrl,
      bankName: bankName,
      bankAccountNumber: bankAccountNumber,
      bankBranchCode: bankBranchCode,
      bankAccountType: bankAccountType,
      termsAndConditions: termsAndConditions,
      footerText: footerText,
      isActive: isActive,
      createdAt: now,
      updatedAt: now,
    );
  }

  /// Create from Supabase map
  factory CompanySettingsModel.fromMap(Map<String, dynamic> map) {
    return CompanySettingsModel(
      id: map['id'] as String,
      companyName: map['company_name'] as String,
      tradingName: map['trading_name'] as String?,
      registrationNumber: map['registration_number'] as String?,
      taxNumber: map['tax_number'] as String?,
      vatNumber: map['vat_number'] as String?,
      addressLine1: map['address_line1'] as String?,
      addressLine2: map['address_line2'] as String?,
      city: map['city'] as String?,
      province: map['province'] as String?,
      postalCode: map['postal_code'] as String?,
      country: map['country'] as String? ?? 'South Africa',
      phone: map['phone'] as String?,
      mobile: map['mobile'] as String?,
      email: map['email'] as String?,
      website: map['website'] as String?,
      logoUrl: map['logo_url'] as String?,
      bankName: map['bank_name'] as String?,
      bankAccountNumber: map['bank_account_number'] as String?,
      bankBranchCode: map['bank_branch_code'] as String?,
      bankAccountType: map['bank_account_type'] as String?,
      termsAndConditions: map['terms_and_conditions'] as String?,
      footerText: map['footer_text'] as String?,
      isActive: map['is_active'] as bool? ?? true,
      createdAt: DateTime.parse(map['created_at'] as String),
      updatedAt: DateTime.parse(map['updated_at'] as String),
    );
  }

  /// Convert to Supabase map
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'company_name': companyName,
      'trading_name': tradingName,
      'registration_number': registrationNumber,
      'tax_number': taxNumber,
      'vat_number': vatNumber,
      'address_line1': addressLine1,
      'address_line2': addressLine2,
      'city': city,
      'province': province,
      'postal_code': postalCode,
      'country': country,
      'phone': phone,
      'mobile': mobile,
      'email': email,
      'website': website,
      'logo_url': logoUrl,
      'bank_name': bankName,
      'bank_account_number': bankAccountNumber,
      'bank_branch_code': bankBranchCode,
      'bank_account_type': bankAccountType,
      'terms_and_conditions': termsAndConditions,
      'footer_text': footerText,
      'is_active': isActive,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  /// Create a copy with updated fields
  CompanySettingsModel copyWith({
    String? id,
    String? companyName,
    String? tradingName,
    String? registrationNumber,
    String? taxNumber,
    String? vatNumber,
    String? addressLine1,
    String? addressLine2,
    String? city,
    String? province,
    String? postalCode,
    String? country,
    String? phone,
    String? mobile,
    String? email,
    String? website,
    String? logoUrl,
    String? bankName,
    String? bankAccountNumber,
    String? bankBranchCode,
    String? bankAccountType,
    String? termsAndConditions,
    String? footerText,
    bool? isActive,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return CompanySettingsModel(
      id: id ?? this.id,
      companyName: companyName ?? this.companyName,
      tradingName: tradingName ?? this.tradingName,
      registrationNumber: registrationNumber ?? this.registrationNumber,
      taxNumber: taxNumber ?? this.taxNumber,
      vatNumber: vatNumber ?? this.vatNumber,
      addressLine1: addressLine1 ?? this.addressLine1,
      addressLine2: addressLine2 ?? this.addressLine2,
      city: city ?? this.city,
      province: province ?? this.province,
      postalCode: postalCode ?? this.postalCode,
      country: country ?? this.country,
      phone: phone ?? this.phone,
      mobile: mobile ?? this.mobile,
      email: email ?? this.email,
      website: website ?? this.website,
      logoUrl: logoUrl ?? this.logoUrl,
      bankName: bankName ?? this.bankName,
      bankAccountNumber: bankAccountNumber ?? this.bankAccountNumber,
      bankBranchCode: bankBranchCode ?? this.bankBranchCode,
      bankAccountType: bankAccountType ?? this.bankAccountType,
      termsAndConditions: termsAndConditions ?? this.termsAndConditions,
      footerText: footerText ?? this.footerText,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

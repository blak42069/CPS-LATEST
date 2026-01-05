import 'package:uuid/uuid.dart';

/// Model for document templates (Quote/Invoice templates)
/// Note: Document numbering system remains unchanged - this is for template content only
class DocumentTemplateModel {
  final String id;
  final String name;
  final String description;
  final String templateType; // 'quote' or 'invoice'
  final bool isSystemTemplate; // System templates are read-only
  final bool isActive;
  final String? headerHtml;
  final String? footerHtml;
  final String? termsAndConditions;
  final String? notesSection;
  final Map<String, dynamic>? styling; // Colors, fonts, etc.
  final String? logoPosition; // 'left', 'center', 'right'
  final bool showCompanyDetails;
  final bool showClientDetails;
  final bool showItemImages;
  final bool showItemCodes;
  final String createdBy;
  final DateTime createdAt;
  final DateTime updatedAt;

  DocumentTemplateModel({
    required this.id,
    required this.name,
    required this.description,
    required this.templateType,
    required this.isSystemTemplate,
    required this.isActive,
    this.headerHtml,
    this.footerHtml,
    this.termsAndConditions,
    this.notesSection,
    this.styling,
    this.logoPosition,
    this.showCompanyDetails = true,
    this.showClientDetails = true,
    this.showItemImages = false,
    this.showItemCodes = true,
    required this.createdBy,
    required this.createdAt,
    required this.updatedAt,
  });

  factory DocumentTemplateModel.fromJson(Map<String, dynamic> json) {
    return DocumentTemplateModel(
      id: json['id'] as String,
      name: json['name'] as String,
      description: json['description'] as String? ?? '',
      templateType: json['template_type'] as String,
      isSystemTemplate: json['is_system_template'] as bool? ?? false,
      isActive: json['is_active'] as bool? ?? true,
      headerHtml: json['header_html'] as String?,
      footerHtml: json['footer_html'] as String?,
      termsAndConditions: json['terms_and_conditions'] as String?,
      notesSection: json['notes_section'] as String?,
      styling: json['styling'] as Map<String, dynamic>?,
      logoPosition: json['logo_position'] as String?,
      showCompanyDetails: json['show_company_details'] as bool? ?? true,
      showClientDetails: json['show_client_details'] as bool? ?? true,
      showItemImages: json['show_item_images'] as bool? ?? false,
      showItemCodes: json['show_item_codes'] as bool? ?? true,
      createdBy: json['created_by'] as String,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'description': description,
      'template_type': templateType,
      'is_system_template': isSystemTemplate,
      'is_active': isActive,
      'header_html': headerHtml,
      'footer_html': footerHtml,
      'terms_and_conditions': termsAndConditions,
      'notes_section': notesSection,
      'styling': styling,
      'logo_position': logoPosition,
      'show_company_details': showCompanyDetails,
      'show_client_details': showClientDetails,
      'show_item_images': showItemImages,
      'show_item_codes': showItemCodes,
      'created_by': createdBy,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  DocumentTemplateModel copyWith({
    String? id,
    String? name,
    String? description,
    String? templateType,
    bool? isSystemTemplate,
    bool? isActive,
    String? headerHtml,
    String? footerHtml,
    String? termsAndConditions,
    String? notesSection,
    Map<String, dynamic>? styling,
    String? logoPosition,
    bool? showCompanyDetails,
    bool? showClientDetails,
    bool? showItemImages,
    bool? showItemCodes,
    String? createdBy,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return DocumentTemplateModel(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      templateType: templateType ?? this.templateType,
      isSystemTemplate: isSystemTemplate ?? this.isSystemTemplate,
      isActive: isActive ?? this.isActive,
      headerHtml: headerHtml ?? this.headerHtml,
      footerHtml: footerHtml ?? this.footerHtml,
      termsAndConditions: termsAndConditions ?? this.termsAndConditions,
      notesSection: notesSection ?? this.notesSection,
      styling: styling ?? this.styling,
      logoPosition: logoPosition ?? this.logoPosition,
      showCompanyDetails: showCompanyDetails ?? this.showCompanyDetails,
      showClientDetails: showClientDetails ?? this.showClientDetails,
      showItemImages: showItemImages ?? this.showItemImages,
      showItemCodes: showItemCodes ?? this.showItemCodes,
      createdBy: createdBy ?? this.createdBy,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  /// Create default quote template
  static DocumentTemplateModel createDefaultQuoteTemplate(String userId) {
    return DocumentTemplateModel(
      id: const Uuid().v4(),
      name: 'Default Quote Template',
      description: 'Standard quote template with company branding',
      templateType: 'quote',
      isSystemTemplate: true,
      isActive: true,
      termsAndConditions:
          'This quote is valid for 30 days from the date of issue.',
      notesSection: 'Thank you for your business!',
      logoPosition: 'left',
      showCompanyDetails: true,
      showClientDetails: true,
      showItemImages: false,
      showItemCodes: true,
      createdBy: userId,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );
  }

  /// Create default invoice template
  static DocumentTemplateModel createDefaultInvoiceTemplate(String userId) {
    return DocumentTemplateModel(
      id: const Uuid().v4(),
      name: 'Default Invoice Template',
      description: 'Standard invoice template with payment terms',
      templateType: 'invoice',
      isSystemTemplate: true,
      isActive: true,
      termsAndConditions: 'Payment is due within 30 days of invoice date.',
      notesSection: 'Thank you for your business!',
      logoPosition: 'left',
      showCompanyDetails: true,
      showClientDetails: true,
      showItemImages: false,
      showItemCodes: true,
      createdBy: userId,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );
  }
}

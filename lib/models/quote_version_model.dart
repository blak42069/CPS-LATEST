import 'package:uuid/uuid.dart';
import 'quote_model.dart';
import '../utils/constants.dart';

/// Represents a version/revision of a quote
class QuoteVersionModel {
  final String id;
  final String quoteId; // Reference to the main quote
  final int versionNumber; // Sequential version number (1, 2, 3, etc.)
  final DateTime createdAt;
  final String createdByUserName;
  final String? createdByUserId; // Foreign key to users table
  final String changeDescription; // Description of what changed

  // Snapshot of the quote data at this version
  final String docNumber;
  final String custCode;
  final DateTime date;
  final String clientName;
  final String clientAddress;
  final String deliveryAddress;
  final List<QuoteItemModel> items;
  final double discount;
  final String remarks;
  final String documentType;

  // Client additional information
  final String clientVatNumber;
  final String clientLocation;
  final String clientContactFirstName;
  final String clientContactLastName;
  final String clientContactPhone;
  final String clientContactEmail;

  // Surveyor information
  final String surveyorName;
  final String surveyorPhone;
  final String surveyorEmail;

  // Quote preparer information
  final String preparerName;
  final String preparerPhone;
  final String preparerEmail;

  // Survey and terms options
  final bool includeSurveySection;
  final bool includeSurveyPhone;
  final bool includePreparerPhone;
  final String termsAndConditions;

  // Delivery address options
  final bool sameDeliveryAsInvoice;
  final String deliveryContactPerson;
  final String deliveryContactPhone;

  // Site survey completed by options
  final bool surveyCompletedByMe;
  final String surveyCompletedByName;
  final String surveyCompletedByEmail;
  final String surveyCompletedByPhone;

  // Computed values
  double get subTotal => items.fold(0.0, (sum, item) => sum + item.total);
  double get vat => (subTotal - discount) * AppConstants.vatRate;
  double get total => (subTotal - discount) + vat;

  QuoteVersionModel({
    String? id,
    required this.quoteId,
    required this.versionNumber,
    DateTime? createdAt,
    required this.createdByUserName,
    this.createdByUserId, // Optional - may be null for legacy versions
    required this.changeDescription,
    required this.docNumber,
    required this.custCode,
    required this.date,
    required this.clientName,
    required this.clientAddress,
    required this.deliveryAddress,
    required this.items,
    this.discount = 0.0,
    this.remarks = '',
    required this.documentType,
    this.clientVatNumber = '',
    this.clientLocation = '',
    this.clientContactFirstName = '',
    this.clientContactLastName = '',
    this.clientContactPhone = '',
    this.clientContactEmail = '',
    this.surveyorName = '',
    this.surveyorPhone = '',
    this.surveyorEmail = '',
    this.preparerName = '',
    this.preparerPhone = '',
    this.preparerEmail = '',
    this.includeSurveySection = true,
    this.includeSurveyPhone = false,
    this.includePreparerPhone = false,
    this.termsAndConditions =
        'Quotes valid for 60 days from quotation date. Our standard T\'s & C\'s apply',
    this.sameDeliveryAsInvoice = false,
    this.deliveryContactPerson = '',
    this.deliveryContactPhone = '',
    this.surveyCompletedByMe = true,
    this.surveyCompletedByName = '',
    this.surveyCompletedByEmail = '',
    this.surveyCompletedByPhone = '',
  }) : id = id ?? const Uuid().v4(),
       createdAt = createdAt ?? DateTime.now();

  /// Create a version from a QuoteModel
  factory QuoteVersionModel.fromQuote({
    required QuoteModel quote,
    required int versionNumber,
    required String createdByUserName,
    String? createdByUserId, // Optional user ID
    required String changeDescription,
  }) {
    return QuoteVersionModel(
      quoteId: quote.id,
      versionNumber: versionNumber,
      createdByUserName: createdByUserName,
      createdByUserId:
          createdByUserId ??
          quote.createdByUserId, // Use quote's user ID if not provided
      changeDescription: changeDescription,
      docNumber: quote.docNumber,
      custCode: quote.custCode,
      date: quote.date,
      clientName: quote.clientName,
      clientAddress: quote.clientAddress,
      deliveryAddress: quote.deliveryAddress,
      items: quote.items,
      discount: quote.discount,
      remarks: quote.remarks,
      documentType: quote.documentType,
      clientVatNumber: quote.clientVatNumber,
      clientLocation: quote.clientLocation,
      clientContactFirstName: quote.clientContactFirstName,
      clientContactLastName: quote.clientContactLastName,
      clientContactPhone: quote.clientContactPhone,
      clientContactEmail: quote.clientContactEmail,
      surveyorName: quote.surveyorName,
      surveyorPhone: quote.surveyorPhone,
      surveyorEmail: quote.surveyorEmail,
      preparerName: quote.preparerName,
      preparerPhone: quote.preparerPhone,
      preparerEmail: quote.preparerEmail,
      includeSurveySection: quote.includeSurveySection,
      includeSurveyPhone: quote.includeSurveyPhone,
      includePreparerPhone: quote.includePreparerPhone,
      termsAndConditions: quote.termsAndConditions,
      sameDeliveryAsInvoice: quote.sameDeliveryAsInvoice,
      deliveryContactPerson: quote.deliveryContactPerson,
      deliveryContactPhone: quote.deliveryContactPhone,
      surveyCompletedByMe: quote.surveyCompletedByMe,
      surveyCompletedByName: quote.surveyCompletedByName,
      surveyCompletedByEmail: quote.surveyCompletedByEmail,
      surveyCompletedByPhone: quote.surveyCompletedByPhone,
    );
  }

  /// Convert this version back to a QuoteModel
  QuoteModel toQuote() {
    return QuoteModel(
      id: quoteId,
      docNumber: docNumber,
      custCode: custCode,
      date: date,
      clientName: clientName,
      clientAddress: clientAddress,
      deliveryAddress: deliveryAddress,
      createdByUserName: createdByUserName,
      createdByUserId: createdByUserId, // Include user ID in quote
      items: items,
      discount: discount,
      remarks: remarks,
      documentType: documentType,
      clientVatNumber: clientVatNumber,
      clientLocation: clientLocation,
      clientContactFirstName: clientContactFirstName,
      clientContactLastName: clientContactLastName,
      clientContactPhone: clientContactPhone,
      clientContactEmail: clientContactEmail,
      surveyorName: surveyorName,
      surveyorPhone: surveyorPhone,
      surveyorEmail: surveyorEmail,
      preparerName: preparerName,
      preparerPhone: preparerPhone,
      preparerEmail: preparerEmail,
      includeSurveySection: includeSurveySection,
      includeSurveyPhone: includeSurveyPhone,
      includePreparerPhone: includePreparerPhone,
      termsAndConditions: termsAndConditions,
      sameDeliveryAsInvoice: sameDeliveryAsInvoice,
      deliveryContactPerson: deliveryContactPerson,
      deliveryContactPhone: deliveryContactPhone,
      surveyCompletedByMe: surveyCompletedByMe,
      surveyCompletedByName: surveyCompletedByName,
      surveyCompletedByEmail: surveyCompletedByEmail,
      surveyCompletedByPhone: surveyCompletedByPhone,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'quote_id': quoteId,
      'version_number': versionNumber,
      'created_at': createdAt.toIso8601String(),
      'created_by_user_name': createdByUserName,
      'created_by_user_id': createdByUserId, // Include user ID
      'change_description': changeDescription,
      'doc_number': docNumber,
      'cust_code': custCode,
      'date': date.toIso8601String(),
      'client_name': clientName,
      'client_address': clientAddress,
      'delivery_address': deliveryAddress,
      'discount': discount,
      'remarks': remarks,
      'document_type': documentType,
      'client_vat_number': clientVatNumber,
      'client_location': clientLocation,
      'client_contact_first_name': clientContactFirstName,
      'client_contact_last_name': clientContactLastName,
      'client_contact_phone': clientContactPhone,
      'client_contact_email': clientContactEmail,
      'surveyor_name': surveyorName,
      'surveyor_phone': surveyorPhone,
      'surveyor_email': surveyorEmail,
      'preparer_name': preparerName,
      'preparer_phone': preparerPhone,
      'preparer_email': preparerEmail,
      'include_survey_section': includeSurveySection,
      'include_survey_phone': includeSurveyPhone,
      'include_preparer_phone': includePreparerPhone,
      'terms_and_conditions': termsAndConditions,
      'same_delivery_as_invoice': sameDeliveryAsInvoice,
      'delivery_contact_person': deliveryContactPerson,
      'delivery_contact_phone': deliveryContactPhone,
      'survey_completed_by_me': surveyCompletedByMe,
      'survey_completed_by_name': surveyCompletedByName,
      'survey_completed_by_email': surveyCompletedByEmail,
      'survey_completed_by_phone': surveyCompletedByPhone,
    };
  }

  QuoteVersionModel copyWith({
    String? id,
    String? quoteId,
    int? versionNumber,
    DateTime? createdAt,
    String? createdByUserName,
    String? createdByUserId, // Add user ID parameter
    String? changeDescription,
    String? docNumber,
    String? custCode,
    DateTime? date,
    String? clientName,
    String? clientAddress,
    String? deliveryAddress,
    List<QuoteItemModel>? items,
    double? discount,
    String? remarks,
    String? documentType,
  }) {
    return QuoteVersionModel(
      id: id ?? this.id,
      quoteId: quoteId ?? this.quoteId,
      versionNumber: versionNumber ?? this.versionNumber,
      createdAt: createdAt ?? this.createdAt,
      createdByUserName: createdByUserName ?? this.createdByUserName,
      createdByUserId:
          createdByUserId ?? this.createdByUserId, // Preserve user ID
      changeDescription: changeDescription ?? this.changeDescription,
      docNumber: docNumber ?? this.docNumber,
      custCode: custCode ?? this.custCode,
      date: date ?? this.date,
      clientName: clientName ?? this.clientName,
      clientAddress: clientAddress ?? this.clientAddress,
      deliveryAddress: deliveryAddress ?? this.deliveryAddress,
      items: items ?? this.items,
      discount: discount ?? this.discount,
      remarks: remarks ?? this.remarks,
      documentType: documentType ?? this.documentType,
    );
  }
}

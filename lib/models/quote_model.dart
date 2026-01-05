import 'package:uuid/uuid.dart';
import '../utils/validators.dart';
import '../utils/constants.dart';
import '../utils/helpers.dart';
import '../utils/model_adapter.dart';
import '../services/document_number_service.dart';

class QuoteItemModel {
  final String id;
  final String itemCode;
  final String description;
  final int quantity;
  final double unitPrice;
  final double
  profitMarginPercentage; // Profit margin as percentage (e.g., 10 for 10%)
  final double total;

  QuoteItemModel({
    String? id,
    required this.itemCode,
    required this.description,
    required this.quantity,
    required this.unitPrice,
    this.profitMarginPercentage = 0.0, // Default: no profit margin
  }) : id = id ?? const Uuid().v4(),
       total = Helpers.roundCurrency(
         unitPrice * quantity * (1 + (profitMarginPercentage / 100)),
       ); // Total includes profit margin, rounded to 2 decimals

  // Get the unit price with profit margin applied
  double get unitPriceWithMargin =>
      unitPrice * (1 + (profitMarginPercentage / 100));

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'itemCode': itemCode,
      'description': description,
      'quantity': quantity,
      'unitPrice': unitPrice,
      'profitMarginPercentage': profitMarginPercentage,
      'total': total,
    };
  }

  factory QuoteItemModel.fromMap(Map<String, dynamic> map) {
    return QuoteItemModel(
      id: map['id'] as String?,
      itemCode: (map['itemCode'] as String?) ?? '',
      description: (map['description'] as String?) ?? '',
      quantity: ModelAdapter.parseQuantity(map['quantity']),
      unitPrice: map['unitPrice'] is double
          ? (map['unitPrice'] as double)
          : double.parse(((map['unitPrice'] as num?) ?? 0.0).toString()),
      profitMarginPercentage: map['profitMarginPercentage'] is double
          ? (map['profitMarginPercentage'] as double)
          : double.parse(
              ((map['profitMarginPercentage'] as num?) ?? 0.0).toString(),
            ),
    );
  }

  QuoteItemModel copyWith({
    String? id,
    String? itemCode,
    String? description,
    int? quantity,
    double? unitPrice,
    double? profitMarginPercentage,
  }) {
    return QuoteItemModel(
      id: id ?? this.id,
      itemCode: itemCode ?? this.itemCode,
      description: description ?? this.description,
      quantity: quantity ?? this.quantity,
      unitPrice: unitPrice ?? this.unitPrice,
      profitMarginPercentage:
          profitMarginPercentage ?? this.profitMarginPercentage,
    );
  }

  /// Validate the quote item
  List<String> validate() {
    final errors = <String>[];

    // Validate item code
    final itemCodeError = Validators.required(itemCode, fieldName: 'Item code');
    if (itemCodeError != null) errors.add(itemCodeError);

    // Validate description
    final descriptionError = Validators.required(
      description,
      fieldName: 'Description',
    );
    if (descriptionError != null) errors.add(descriptionError);

    // Validate quantity
    if (quantity <= 0) {
      errors.add('Quantity must be greater than 0');
    }

    // Validate unit price
    if (unitPrice <= 0) {
      errors.add('Unit price must be greater than 0');
    }

    // Validate profit margin
    if (profitMarginPercentage < 0 || profitMarginPercentage > 1000) {
      errors.add('Profit margin must be between 0% and 1000%');
    }

    return errors;
  }
}

class QuoteModel {
  final String id;
  final String docNumber;
  final String custCode;
  final DateTime date;
  final String clientName;
  final String clientAddress;
  final String deliveryAddress;
  final String createdByUserName;
  final String? createdByUserId; // Foreign key to users table
  final List<QuoteItemModel> items;
  final double subTotal;
  final double discount;
  final double vat;
  final double total;
  final String remarks;
  final String documentType; // "Quote", "Proforma Invoice", or "Invoice"
  final String status; // "pending", "approved", "rejected" - only for quotes
  
  // Quote approval workflow fields
  final String? approvedByUserId; // User ID who approved the quote
  final String? rejectedByUserId; // User ID who rejected the quote
  final String? rejectionReason; // Reason for rejection
  final DateTime? approvedAt; // When quote was approved
  final DateTime? rejectedAt; // When quote was rejected
  final DateTime? resubmittedAt; // When quote was resubmitted after rejection
  final int resubmissionCount; // Number of times resubmitted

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
  final String deliveryContactEmail;

  // Site survey completed by options
  final bool surveyCompletedByMe;
  final String surveyCompletedByName;
  final String surveyCompletedByEmail;
  final String surveyCompletedByPhone;

  // Document template
  final String? templateId;

  // Document references for tracking
  final String? originalQuoteDocNumber; // Reference to original quote (for invoices and deposit invoices)
  final String? parentDepositInvoiceDocNumber; // Reference to 60% deposit invoice (for 40% remaining invoices)

  QuoteModel({
    String? id,
    required this.docNumber,
    required this.custCode,
    required this.date,
    required this.clientName,
    required this.clientAddress,
    required this.deliveryAddress,
    required this.createdByUserName,
    this.createdByUserId, // Optional - may be null for legacy quotes
    required this.items,
      this.discount = 0.0,
      this.remarks = '',
      required this.documentType,
      this.status = 'pending', // Default status for new quotes
      // Quote approval workflow fields
      this.approvedByUserId,
      this.rejectedByUserId,
      this.rejectionReason,
      this.approvedAt,
      this.rejectedAt,
      this.resubmittedAt,
      this.resubmissionCount = 0,
      // Client additional information
    this.clientVatNumber = '',
    this.clientLocation = '',
    this.clientContactFirstName = '',
    this.clientContactLastName = '',
    this.clientContactPhone = '',
    this.clientContactEmail = '',
    // Surveyor information
    this.surveyorName = '',
    this.surveyorPhone = '',
    this.surveyorEmail = '',
    // Quote preparer information
    this.preparerName = '',
    this.preparerPhone = '',
    this.preparerEmail = '',
    // Survey and terms options
    this.includeSurveySection = true,
    this.includeSurveyPhone = false,
    this.includePreparerPhone = false,
    this.termsAndConditions =
        'Quotes valid for 60 days from quotation date. Our standard T\'s & C\'s apply',
    // Delivery address options
    this.sameDeliveryAsInvoice = false,
    this.deliveryContactPerson = '',
    this.deliveryContactPhone = '',
    this.deliveryContactEmail = '',
    // Site survey completed by options
    this.surveyCompletedByMe = true,
    this.surveyCompletedByName = '',
    this.surveyCompletedByEmail = '',
    this.surveyCompletedByPhone = '',
    // Document template
    this.templateId,
    // Document references
    this.originalQuoteDocNumber,
    this.parentDepositInvoiceDocNumber,
  }) : id = id ?? const Uuid().v4(),
       // Use static method to calculate totals accurately with proper rounding
       subTotal = _calculateSubTotal(items),
       vat = _calculateVat(items, discount),
       total = _calculateTotal(items, discount);

  // Static helper method to calculate subtotal with proper rounding
  static double _calculateSubTotal(List<QuoteItemModel> items) {
    return Helpers.roundCurrency(
      items.fold(0.0, (sum, item) => sum + item.total),
    );
  }

  // Static helper method to calculate VAT with proper rounding
  static double _calculateVat(List<QuoteItemModel> items, double discount) {
    final subtotal = _calculateSubTotal(items);
    return Helpers.roundCurrency((subtotal - discount) * AppConstants.vatRate);
  }

  // Static helper method to calculate total with proper rounding
  static double _calculateTotal(List<QuoteItemModel> items, double discount) {
    final subtotal = _calculateSubTotal(items);
    final vat = _calculateVat(items, discount);
    return Helpers.roundCurrency((subtotal - discount) + vat);
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'docNumber': docNumber,
      'custCode': custCode,
      'date': date.millisecondsSinceEpoch,
      'clientName': clientName,
      'clientAddress': clientAddress,
      'deliveryAddress': deliveryAddress,
      'createdByUserName': createdByUserName,
      'createdByUserId': createdByUserId, // Include user ID
      'items': items.map((item) => item.toMap()).toList(),
      'subTotal': subTotal,
      'discount': discount,
      'vat': vat,
      'total': total,
      'remarks': remarks,
      'documentType': documentType,
      'status': status,
      // Quote approval workflow fields
      'approvedByUserId': approvedByUserId,
      'rejectedByUserId': rejectedByUserId,
      'rejectionReason': rejectionReason,
      'approvedAt': approvedAt?.millisecondsSinceEpoch,
      'rejectedAt': rejectedAt?.millisecondsSinceEpoch,
      'resubmittedAt': resubmittedAt?.millisecondsSinceEpoch,
      'resubmissionCount': resubmissionCount,
      // Client additional information
      'clientVatNumber': clientVatNumber,
      'clientLocation': clientLocation,
      'clientContactFirstName': clientContactFirstName,
      'clientContactLastName': clientContactLastName,
      'clientContactPhone': clientContactPhone,
      'clientContactEmail': clientContactEmail,
      // Surveyor information
      'surveyorName': surveyorName,
      'surveyorPhone': surveyorPhone,
      'surveyorEmail': surveyorEmail,
      // Quote preparer information
      'preparerName': preparerName,
      'preparerPhone': preparerPhone,
      'preparerEmail': preparerEmail,
      // Survey and terms options
      'includeSurveySection': includeSurveySection,
      'includeSurveyPhone': includeSurveyPhone,
      'includePreparerPhone': includePreparerPhone,
      'termsAndConditions': termsAndConditions,
      // Delivery address options
      'sameDeliveryAsInvoice': sameDeliveryAsInvoice,
      'deliveryContactPerson': deliveryContactPerson,
      'deliveryContactPhone': deliveryContactPhone,
      'deliveryContactEmail': deliveryContactEmail,
      // Site survey completed by options
      'surveyCompletedByMe': surveyCompletedByMe,
      'surveyCompletedByName': surveyCompletedByName,
      'surveyCompletedByEmail': surveyCompletedByEmail,
      'surveyCompletedByPhone': surveyCompletedByPhone,
      // Document template
      'templateId': templateId,
      // Document references
      'originalQuoteDocNumber': originalQuoteDocNumber,
      'parentDepositInvoiceDocNumber': parentDepositInvoiceDocNumber,
    };
  }

  factory QuoteModel.fromMap(Map<String, dynamic> map, String id) {
    return QuoteModel(
      id: id,
      docNumber: (map['docNumber'] as String?) ?? '',
      custCode: (map['custCode'] as String?) ?? '',
      date: DateTime.fromMillisecondsSinceEpoch((map['date'] as int)),
      clientName: (map['clientName'] as String?) ?? '',
      clientAddress: (map['clientAddress'] as String?) ?? '',
      deliveryAddress: (map['deliveryAddress'] as String?) ?? '',
      createdByUserName: (map['createdByUserName'] as String?) ?? '',
      createdByUserId:
          map['createdByUserId'] as String?, // May be null for legacy quotes
      items: List<QuoteItemModel>.from(
        ((map['items'] as List<dynamic>?) ?? []).map(
          (item) => QuoteItemModel.fromMap(item as Map<String, dynamic>),
        ),
      ),
      discount: map['discount'] is double
          ? (map['discount'] as double)
          : double.parse(((map['discount'] as num?) ?? 0.0).toString()),
      remarks: (map['remarks'] as String?) ?? '',
      documentType: (map['documentType'] as String?) ?? 'quote',
      status: (map['status'] as String?) ?? 'pending',
      // Quote approval workflow fields
      approvedByUserId: map['approvedByUserId'] as String?,
      rejectedByUserId: map['rejectedByUserId'] as String?,
      rejectionReason: map['rejectionReason'] as String?,
      approvedAt: map['approvedAt'] != null
          ? DateTime.fromMillisecondsSinceEpoch(map['approvedAt'] as int)
          : null,
      rejectedAt: map['rejectedAt'] != null
          ? DateTime.fromMillisecondsSinceEpoch(map['rejectedAt'] as int)
          : null,
      resubmittedAt: map['resubmittedAt'] != null
          ? DateTime.fromMillisecondsSinceEpoch(map['resubmittedAt'] as int)
          : null,
      resubmissionCount: (map['resubmissionCount'] as int?) ?? 0,
      // Client additional information
      clientVatNumber: (map['clientVatNumber'] as String?) ?? '',
      clientLocation: (map['clientLocation'] as String?) ?? '',
      clientContactFirstName: (map['clientContactFirstName'] as String?) ?? '',
      clientContactLastName: (map['clientContactLastName'] as String?) ?? '',
      clientContactPhone: (map['clientContactPhone'] as String?) ?? '',
      clientContactEmail: (map['clientContactEmail'] as String?) ?? '',
      // Surveyor information
      surveyorName: (map['surveyorName'] as String?) ?? '',
      surveyorPhone: (map['surveyorPhone'] as String?) ?? '',
      surveyorEmail: (map['surveyorEmail'] as String?) ?? '',
      // Quote preparer information
      preparerName: (map['preparerName'] as String?) ?? '',
      preparerPhone: (map['preparerPhone'] as String?) ?? '',
      preparerEmail: (map['preparerEmail'] as String?) ?? '',
      // Survey and terms options
      includeSurveySection: (map['includeSurveySection'] as bool?) ?? true,
      includeSurveyPhone: (map['includeSurveyPhone'] as bool?) ?? false,
      includePreparerPhone: (map['includePreparerPhone'] as bool?) ?? false,
      termsAndConditions:
          (map['termsAndConditions'] as String?) ??
          'Quotes valid for 60 days from quotation date. Our standard T\'s & C\'s apply',
      // Delivery address options
      sameDeliveryAsInvoice: (map['sameDeliveryAsInvoice'] as bool?) ?? false,
      deliveryContactPerson: (map['deliveryContactPerson'] as String?) ?? '',
      deliveryContactPhone: (map['deliveryContactPhone'] as String?) ?? '',
      deliveryContactEmail: (map['deliveryContactEmail'] as String?) ?? '',
      // Site survey completed by options
      surveyCompletedByMe: (map['surveyCompletedByMe'] as bool?) ?? true,
      surveyCompletedByName: (map['surveyCompletedByName'] as String?) ?? '',
      surveyCompletedByEmail: (map['surveyCompletedByEmail'] as String?) ?? '',
      surveyCompletedByPhone: (map['surveyCompletedByPhone'] as String?) ?? '',
      // Document template
      templateId: map['templateId'] as String?,
      // Document references
      originalQuoteDocNumber: map['originalQuoteDocNumber'] as String?,
      parentDepositInvoiceDocNumber: map['parentDepositInvoiceDocNumber'] as String?,
    );
  }

  // Create a copy of this quote as a Proforma Invoice
  // Converts the document number from QT#0001-(dd-mm-yy)_CC to INV#0001-(dd-mm-yy)_CC
  QuoteModel toProformaInvoice() {
    // Replace QT# prefix with INV# prefix to maintain the same number and client code
    final invoiceDocNumber = docNumber.replaceFirst('QT#', 'INV#');

    return QuoteModel(
      docNumber: invoiceDocNumber,
      custCode: custCode,
      date: date,
      clientName: clientName,
      clientAddress: clientAddress,
      deliveryAddress: deliveryAddress,
      createdByUserName: createdByUserName,
      createdByUserId: createdByUserId, // Preserve user ID
      items: items,
      discount: discount,
      remarks: remarks,
      documentType:
          'invoice', // Proforma invoices use 'invoice' type in database
      status: status, // Preserve status
      // Client additional information
      clientVatNumber: clientVatNumber,
      clientLocation: clientLocation,
      clientContactFirstName: clientContactFirstName,
      clientContactLastName: clientContactLastName,
      clientContactPhone: clientContactPhone,
      clientContactEmail: clientContactEmail,
      // Surveyor information
      surveyorName: surveyorName,
      surveyorPhone: surveyorPhone,
      surveyorEmail: surveyorEmail,
      // Quote preparer information
      preparerName: preparerName,
      preparerPhone: preparerPhone,
      preparerEmail: preparerEmail,
      // Survey and terms options
      includeSurveySection: includeSurveySection,
      includeSurveyPhone: includeSurveyPhone,
      includePreparerPhone: includePreparerPhone,
      termsAndConditions: termsAndConditions,
      // Delivery address options
      sameDeliveryAsInvoice: sameDeliveryAsInvoice,
      deliveryContactPerson: deliveryContactPerson,
      deliveryContactPhone: deliveryContactPhone,
      deliveryContactEmail: deliveryContactEmail,
      // Site survey completed by options
      surveyCompletedByMe: surveyCompletedByMe,
      surveyCompletedByName: surveyCompletedByName,
      surveyCompletedByEmail: surveyCompletedByEmail,
      surveyCompletedByPhone: surveyCompletedByPhone,
      // Document template
      templateId: templateId,
    );
  }

  // Update the date and timestamp in the document number to reflect when the quote was edited
  // Format: QT#0006-(18-11-25)_CC0002_T[hh]:[mm]:[ss]
  QuoteModel updateDocumentNumberDateAndTime() {
    // Get current date and time for quote update
    final now = DateTime.now();
    final currentDateStr = Helpers.formatDateShort(now);
    final currentTimeStr = Helpers.formatTimeForDocNumber(now);

    // Replace the date in the document number with the current date
    // Format: QT#0006-(18-11-25)_CC0002_T[hh]:[mm]:[ss]
    // Pattern: (dd-mm-yy) - date in parentheses
    var updatedDocNumber = docNumber.replaceFirst(
      RegExp(r'\(\d{2}-\d{2}-\d{2}\)'),
      '($currentDateStr)',
    );

    // Replace or add the timestamp
    // Check if there's already a timestamp (_T[hh]:[mm]:[ss])
    if (updatedDocNumber.contains(RegExp(r'_T\d{2}:\d{2}:\d{2}'))) {
      // Replace existing timestamp
      updatedDocNumber = updatedDocNumber.replaceFirst(
        RegExp(r'_T\d{2}:\d{2}:\d{2}'),
        currentTimeStr,
      );
    } else {
      // Add timestamp if it doesn't exist (for backward compatibility)
      updatedDocNumber = '$updatedDocNumber$currentTimeStr';
    }

    return copyWith(
      docNumber: updatedDocNumber,
      date: now, // Update the date field as well
    );
  }

  // Create a copy of this quote as a Deposit Invoice (60% or 40%)
  // Creates an invoice with a single item representing the deposit
  QuoteModel toDepositInvoice(
    int percentage,
    String originalQuoteNumber, {
    String? parentDepositInvoiceDocNumber,
  }) {
    // Generate deposit invoice document number
    // Format: DEP60#0001-(dd-mm-yy)_CC_T[hh]:[mm]:[ss] or DEP40#0001-(dd-mm-yy)_CC_T[hh]:[mm]:[ss]
    final now = DateTime.now();
    final currentDateStr = Helpers.formatDateShort(now);
    final currentTimeStr = Helpers.formatTimeForDocNumber(now);
    
    // Extract sequential number and client code from original quote
    final docNumberService = DocumentNumberService();
    final sequentialNumber = docNumberService.extractSequentialNumber(docNumber);
    final clientCode = docNumberService.extractClientCode(docNumber);
    final formattedNumber = sequentialNumber.toString().padLeft(4, '0');
    
    final prefix = percentage == 60 ? 'DEP60#' : 'DEP40#';
    final depositDocNumber = '$prefix$formattedNumber-($currentDateStr)_$clientCode$currentTimeStr';
    
    // Calculate deposit amount (percentage of subtotal)
    final depositSubtotal = Helpers.roundCurrency(subTotal * (percentage / 100));
    
    // Create a single item for the deposit
    String description;
    if (percentage == 60) {
      description = '60% Deposit of the accepted quote $originalQuoteNumber';
    } else {
      // For 40% remaining invoice, reference both the 60% deposit invoice and original quote
      if (parentDepositInvoiceDocNumber != null &&
          parentDepositInvoiceDocNumber.isNotEmpty) {
        description =
            '40% Remaining balance of the accepted quote $originalQuoteNumber (60% Deposit Invoice: $parentDepositInvoiceDocNumber)';
      } else {
        description = '40% Remaining balance of the accepted quote $originalQuoteNumber';
      }
    }
    
    final depositItem = QuoteItemModel(
      itemCode: percentage == 60 ? '60%-Dep' : '40%-Rem',
      description: description,
      quantity: 1,
      unitPrice: depositSubtotal,
      profitMarginPercentage: 0.0,
    );
    
    return QuoteModel(
      docNumber: depositDocNumber,
      custCode: custCode,
      date: now,
      clientName: clientName,
      clientAddress: clientAddress,
      deliveryAddress: deliveryAddress,
      createdByUserName: createdByUserName,
      createdByUserId: createdByUserId,
      items: [depositItem],
      discount: 0.0,
      remarks: remarks,
      documentType: percentage == 60 ? 'deposit_invoice_60' : 'deposit_invoice_40',
      status: status, // Preserve status
      // Client additional information
      clientVatNumber: clientVatNumber,
      clientLocation: clientLocation,
      clientContactFirstName: clientContactFirstName,
      clientContactLastName: clientContactLastName,
      clientContactPhone: clientContactPhone,
      clientContactEmail: clientContactEmail,
      // Surveyor information
      surveyorName: surveyorName,
      surveyorPhone: surveyorPhone,
      surveyorEmail: surveyorEmail,
      // Quote preparer information
      preparerName: preparerName,
      preparerPhone: preparerPhone,
      preparerEmail: preparerEmail,
      // Survey and terms options
      includeSurveySection: includeSurveySection,
      includeSurveyPhone: includeSurveyPhone,
      includePreparerPhone: includePreparerPhone,
      termsAndConditions: termsAndConditions,
      // Delivery address options
      sameDeliveryAsInvoice: sameDeliveryAsInvoice,
      deliveryContactPerson: deliveryContactPerson,
      deliveryContactPhone: deliveryContactPhone,
      deliveryContactEmail: deliveryContactEmail,
      // Site survey completed by options
      surveyCompletedByMe: surveyCompletedByMe,
      surveyCompletedByName: surveyCompletedByName,
      surveyCompletedByEmail: surveyCompletedByEmail,
      surveyCompletedByPhone: surveyCompletedByPhone,
      // Document template
      templateId: templateId,
      // Document references
      originalQuoteDocNumber: originalQuoteNumber,
      parentDepositInvoiceDocNumber: parentDepositInvoiceDocNumber,
    );
  }

  // Create a copy of this quote as an Invoice
  // Converts the document number from QT#0001-(dd-mm-yy)_CC_T[hh]:[mm]:[ss] to INV#0001-(dd-mm-yy)_CC_T[hh]:[mm]:[ss]
  // Updates the date and time in the invoice number to reflect when the invoice was generated
  QuoteModel toInvoice() {
    // Replace QT# prefix with INV# prefix
    final docNumberWithInvPrefix = docNumber.replaceFirst('QT#', 'INV#');

    // Get current date and time for invoice generation
    final now = DateTime.now();
    final currentDateStr = Helpers.formatDateShort(now);
    final currentTimeStr = Helpers.formatTimeForDocNumber(now);

    // Replace the date in the document number with the current date
    // Format: INV#0006-(18-11-25)_CC0002_T[hh]:[mm]:[ss]
    // Pattern: (dd-mm-yy) - date in parentheses
    var invoiceDocNumber = docNumberWithInvPrefix.replaceFirst(
      RegExp(r'\(\d{2}-\d{2}-\d{2}\)'),
      '($currentDateStr)',
    );

    // Replace or add the timestamp
    // Check if there's already a timestamp (_T[hh]:[mm]:[ss])
    if (invoiceDocNumber.contains(RegExp(r'_T\d{2}:\d{2}:\d{2}'))) {
      // Replace existing timestamp
      invoiceDocNumber = invoiceDocNumber.replaceFirst(
        RegExp(r'_T\d{2}:\d{2}:\d{2}'),
        currentTimeStr,
      );
    } else {
      // Add timestamp if it doesn't exist (for backward compatibility)
      invoiceDocNumber = '$invoiceDocNumber$currentTimeStr';
    }

    return QuoteModel(
      docNumber: invoiceDocNumber,
      custCode: custCode,
      date: now, // Use current date for invoice
      clientName: clientName,
      clientAddress: clientAddress,
      deliveryAddress: deliveryAddress,
      createdByUserName: createdByUserName,
      createdByUserId: createdByUserId, // Preserve user ID
      items: items,
      discount: discount,
      remarks: remarks,
      documentType: 'invoice',
      status: status, // Preserve status
      // Client additional information
      clientVatNumber: clientVatNumber,
      clientLocation: clientLocation,
      clientContactFirstName: clientContactFirstName,
      clientContactLastName: clientContactLastName,
      clientContactPhone: clientContactPhone,
      clientContactEmail: clientContactEmail,
      // Surveyor information
      surveyorName: surveyorName,
      surveyorPhone: surveyorPhone,
      surveyorEmail: surveyorEmail,
      // Quote preparer information
      preparerName: preparerName,
      preparerPhone: preparerPhone,
      preparerEmail: preparerEmail,
      // Survey and terms options
      includeSurveySection: includeSurveySection,
      includeSurveyPhone: includeSurveyPhone,
      includePreparerPhone: includePreparerPhone,
      termsAndConditions: termsAndConditions,
      // Delivery address options
      sameDeliveryAsInvoice: sameDeliveryAsInvoice,
      deliveryContactPerson: deliveryContactPerson,
      deliveryContactPhone: deliveryContactPhone,
      deliveryContactEmail: deliveryContactEmail,
      // Site survey completed by options
      surveyCompletedByMe: surveyCompletedByMe,
      surveyCompletedByName: surveyCompletedByName,
      surveyCompletedByEmail: surveyCompletedByEmail,
      surveyCompletedByPhone: surveyCompletedByPhone,
      // Document template
      templateId: templateId,
    );
  }

  // Create a copy with updated fields
  QuoteModel copyWith({
    String? id,
    String? docNumber,
    String? custCode,
    DateTime? date,
    String? clientName,
    String? clientAddress,
    String? deliveryAddress,
    String? createdByUserName,
    String? createdByUserId, // Add user ID parameter
    List<QuoteItemModel>? items,
    double? subTotal,
    double? discount,
    double? vat,
    double? total,
    String? remarks,
    String? documentType,
    String? status,
    String? approvedByUserId,
    String? rejectedByUserId,
    String? rejectionReason,
    DateTime? approvedAt,
    DateTime? rejectedAt,
    DateTime? resubmittedAt,
    int? resubmissionCount,
    // Client additional information
    String? clientVatNumber,
    String? clientLocation,
    String? clientContactFirstName,
    String? clientContactLastName,
    String? clientContactPhone,
    String? clientContactEmail,
    // Surveyor information
    String? surveyorName,
    String? surveyorPhone,
    String? surveyorEmail,
    // Quote preparer information
    String? preparerName,
    String? preparerPhone,
    String? preparerEmail,
    // Survey and terms options
    bool? includeSurveySection,
    bool? includeSurveyPhone,
    bool? includePreparerPhone,
    String? termsAndConditions,
    // Delivery address options
    bool? sameDeliveryAsInvoice,
    String? deliveryContactPerson,
    String? deliveryContactPhone,
    String? deliveryContactEmail,
    // Site survey completed by options
    bool? surveyCompletedByMe,
    String? surveyCompletedByName,
    String? surveyCompletedByEmail,
    String? surveyCompletedByPhone,
    // Document references
    String? originalQuoteDocNumber,
    String? parentDepositInvoiceDocNumber,
  }) {
    return QuoteModel(
      id: id ?? this.id,
      docNumber: docNumber ?? this.docNumber,
      custCode: custCode ?? this.custCode,
      date: date ?? this.date,
      clientName: clientName ?? this.clientName,
      clientAddress: clientAddress ?? this.clientAddress,
      deliveryAddress: deliveryAddress ?? this.deliveryAddress,
      createdByUserName: createdByUserName ?? this.createdByUserName,
      createdByUserId:
          createdByUserId ?? this.createdByUserId, // Preserve user ID
      items: items ?? this.items,
      discount: discount ?? this.discount,
      remarks: remarks ?? this.remarks,
      documentType: documentType ?? this.documentType,
      status: status ?? this.status,
      approvedByUserId: approvedByUserId ?? this.approvedByUserId,
      rejectedByUserId: rejectedByUserId ?? this.rejectedByUserId,
      rejectionReason: rejectionReason ?? this.rejectionReason,
      approvedAt: approvedAt ?? this.approvedAt,
      rejectedAt: rejectedAt ?? this.rejectedAt,
      resubmittedAt: resubmittedAt ?? this.resubmittedAt,
      resubmissionCount: resubmissionCount ?? this.resubmissionCount,
      // Client additional information
      clientVatNumber: clientVatNumber ?? this.clientVatNumber,
      clientLocation: clientLocation ?? this.clientLocation,
      clientContactFirstName:
          clientContactFirstName ?? this.clientContactFirstName,
      clientContactLastName:
          clientContactLastName ?? this.clientContactLastName,
      clientContactPhone: clientContactPhone ?? this.clientContactPhone,
      clientContactEmail: clientContactEmail ?? this.clientContactEmail,
      // Surveyor information
      surveyorName: surveyorName ?? this.surveyorName,
      surveyorPhone: surveyorPhone ?? this.surveyorPhone,
      surveyorEmail: surveyorEmail ?? this.surveyorEmail,
      // Quote preparer information
      preparerName: preparerName ?? this.preparerName,
      preparerPhone: preparerPhone ?? this.preparerPhone,
      preparerEmail: preparerEmail ?? this.preparerEmail,
      // Survey and terms options
      includeSurveySection: includeSurveySection ?? this.includeSurveySection,
      includeSurveyPhone: includeSurveyPhone ?? this.includeSurveyPhone,
      includePreparerPhone: includePreparerPhone ?? this.includePreparerPhone,
      termsAndConditions: termsAndConditions ?? this.termsAndConditions,
      // Delivery address options
      sameDeliveryAsInvoice:
          sameDeliveryAsInvoice ?? this.sameDeliveryAsInvoice,
      deliveryContactPerson:
          deliveryContactPerson ?? this.deliveryContactPerson,
      deliveryContactPhone: deliveryContactPhone ?? this.deliveryContactPhone,
      deliveryContactEmail: deliveryContactEmail ?? this.deliveryContactEmail,
      // Site survey completed by options
      surveyCompletedByMe: surveyCompletedByMe ?? this.surveyCompletedByMe,
      surveyCompletedByName:
          surveyCompletedByName ?? this.surveyCompletedByName,
      surveyCompletedByEmail:
          surveyCompletedByEmail ?? this.surveyCompletedByEmail,
      surveyCompletedByPhone:
          surveyCompletedByPhone ?? this.surveyCompletedByPhone,
      // Document references
      originalQuoteDocNumber:
          originalQuoteDocNumber ?? this.originalQuoteDocNumber,
      parentDepositInvoiceDocNumber:
          parentDepositInvoiceDocNumber ?? this.parentDepositInvoiceDocNumber,
    );
  }

  /// Validate the quote
  List<String> validate() {
    final errors = <String>[];

    // Validate doc number
    final docNumberError = Validators.required(
      docNumber,
      fieldName: 'Document number',
    );
    if (docNumberError != null) errors.add(docNumberError);

    // Validate customer code
    final custCodeError = Validators.required(
      custCode,
      fieldName: 'Customer code',
    );
    if (custCodeError != null) errors.add(custCodeError);

    // Validate client name
    final clientNameError = Validators.required(
      clientName,
      fieldName: 'Client name',
    );
    if (clientNameError != null) errors.add(clientNameError);

    // Validate client address
    final clientAddressError = Validators.required(
      clientAddress,
      fieldName: 'Client address',
    );
    if (clientAddressError != null) errors.add(clientAddressError);

    // Validate created by user name
    final createdByError = Validators.required(
      createdByUserName,
      fieldName: 'Created by user',
    );
    if (createdByError != null) errors.add(createdByError);

    // Validate document type
    if (documentType != 'quote' &&
        documentType != 'invoice' &&
        documentType != 'deposit_invoice_60' &&
        documentType != 'deposit_invoice_40') {
      errors.add(
        'Document type must be "quote", "invoice", "deposit_invoice_60", or "deposit_invoice_40"',
      );
    }

    // Validate discount
    if (discount < 0) {
      errors.add('Discount cannot be negative');
    }

    // Validate items
    if (items.isEmpty) {
      errors.add('Quote must have at least one item');
    }

    // Validate each item
    for (var i = 0; i < items.length; i++) {
      final itemErrors = items[i].validate();
      for (var error in itemErrors) {
        errors.add('Item ${i + 1}: $error');
      }
    }

    // Validate email if provided
    if (clientContactEmail.isNotEmpty) {
      final emailError = Validators.email(clientContactEmail);
      if (emailError != null) errors.add('Client email: $emailError');
    }

    // Validate phone if provided
    if (clientContactPhone.isNotEmpty) {
      final phoneError = Validators.phone(clientContactPhone);
      if (phoneError != null) errors.add('Client phone: $phoneError');
    }

    // Validate surveyor email if provided
    if (surveyorEmail.isNotEmpty) {
      final emailError = Validators.email(surveyorEmail);
      if (emailError != null) errors.add('Surveyor email: $emailError');
    }

    // Validate preparer email if provided
    if (preparerEmail.isNotEmpty) {
      final emailError = Validators.email(preparerEmail);
      if (emailError != null) errors.add('Preparer email: $emailError');
    }

    return errors;
  }
}

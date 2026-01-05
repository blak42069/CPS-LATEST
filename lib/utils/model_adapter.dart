import '../models/item_model.dart';
import '../models/quote_model.dart';
import '../models/user_model.dart';
import '../models/client_model.dart';
import '../models/user_request_model.dart';
import '../models/notification_model.dart';
import 'db_setup.dart';

/// This class provides adapter methods to convert between model objects and database maps
class ModelAdapter {
  // Convert ItemModel to database map
  static Map<String, dynamic> itemToDb(ItemModel item) {
    // Create the base map with required fields only
    final Map<String, dynamic> dbMap = {
      'id': item.id,
      'supplier_code': item.supplierCode.trim(),
      'supplier_name': item.supplierName.trim(),
      'description': item.description.trim(),
      'unit_price': item.unitPrice,
      'added_by_user_name': item.addedByUserName.trim(),
      'added_by_user_pin': item.addedByUserPin.trim(),
    };

    // Handle the images field specially to ensure it's properly formatted for Supabase
    // If images is null or empty, set it to an empty array
    if (item.images == null || item.images!.isEmpty) {
      dbMap['images'] = <String>[];
    } else {
      // Filter out any empty strings from images list
      dbMap['images'] = item.images!
          .where((img) => img.isNotEmpty)
          .map((img) => img.trim())
          .toList();
    }

    // Only include archived_images field if the column exists in the database
    if (DbSetup.hasArchivedImagesColumn()) {
      // Handle the archivedImages field
      // If archivedImages is null or empty, set it to an empty array
      if (item.archivedImages == null || item.archivedImages!.isEmpty) {
        dbMap['archived_images'] = <String>[];
      } else {
        // Filter out any empty strings from archived images list
        dbMap['archived_images'] = item.archivedImages!
            .where((img) => img.isNotEmpty)
            .map((img) => img.trim())
            .toList();
      }
    }

    // Only include category fields if the columns exist in the database
    if (DbSetup.hasCategoryColumns()) {
      if (item.categoryId != null && item.categoryId!.isNotEmpty) {
        dbMap['category_id'] = item.categoryId!.trim();
      }

      if (item.subcategoryId != null && item.subcategoryId!.isNotEmpty) {
        dbMap['subcategory_id'] = item.subcategoryId!.trim();
      }

      if (item.categoryName != null && item.categoryName!.isNotEmpty) {
        dbMap['category_name'] = item.categoryName!.trim();
      }

      if (item.subcategoryName != null && item.subcategoryName!.isNotEmpty) {
        dbMap['subcategory_name'] = item.subcategoryName!.trim();
      }
    }

    // Add model number fields
    if (item.modelNumber != null && item.modelNumber!.isNotEmpty) {
      dbMap['model_number'] = item.modelNumber!.trim();
    }
    dbMap['no_model_number'] = item.noModelNumber;

    // Add stock management fields
    dbMap['in_stock_with_us'] = item.inStockWithUs;
    if (item.stockQuantity != null) {
      dbMap['stock_quantity'] = item.stockQuantity;
    }
    dbMap['in_stock_with_supplier'] = item.inStockWithSupplier;

    // Add discontinued fields
    dbMap['is_discontinued'] = item.isDiscontinued;
    if (item.replacementItemId != null && item.replacementItemId!.isNotEmpty) {
      dbMap['replacement_item_id'] = item.replacementItemId;
    }
    dbMap['no_replacement'] = item.noReplacement;

    // Add manufacturer URL
    // Note: Requires migration 20251117000001_add_manufacturer_url_to_items.sql to be applied
    if (item.manufacturerUrl != null && item.manufacturerUrl!.isNotEmpty) {
      dbMap['manufacturer_url'] = item.manufacturerUrl!.trim();
    }

    return dbMap;
  }

  // Convert database map to ItemModel
  static ItemModel dbToItem(Map<String, dynamic> map) {
    // Create a base ItemModel with required fields
    final itemBuilder = ItemModel(
      id: map['id']?.toString() ?? '',
      supplierCode: (map['supplier_code'] as String?) ?? '',
      supplierName: (map['supplier_name'] as String?) ?? '',
      description: (map['description'] as String?) ?? '',
      unitPrice: map['unit_price'] is double
          ? map['unit_price'] as double
          : double.parse((map['unit_price'] ?? 0.0).toString()),
      addedByUserName: (map['added_by_user_name'] as String?) ?? '',
      addedByUserPin: (map['added_by_user_pin'] as String?) ?? '',
      images: map['images'] != null
          ? List<String>.from(map['images'] as List)
          : null,
    );

    // Create a map for optional fields
    final Map<String, dynamic> optionalFields = {};

    // Add archived_images if the column exists and has data
    if (DbSetup.hasArchivedImagesColumn() &&
        map.containsKey('archived_images') &&
        map['archived_images'] != null) {
      optionalFields['archivedImages'] = List<String>.from(
        map['archived_images'] as List,
      );
    }

    // Add category fields if the columns exist and have data
    if (DbSetup.hasCategoryColumns()) {
      if (map.containsKey('category_id')) {
        optionalFields['categoryId'] = map['category_id'] as String?;
      }

      if (map.containsKey('subcategory_id')) {
        optionalFields['subcategoryId'] = map['subcategory_id'] as String?;
      }

      if (map.containsKey('category_name')) {
        optionalFields['categoryName'] = map['category_name'] as String?;
      }

      if (map.containsKey('subcategory_name')) {
        optionalFields['subcategoryName'] = map['subcategory_name'] as String?;
      }
    }

    // Add model number fields to optional fields
    optionalFields['modelNumber'] = map['model_number'] as String?;
    optionalFields['noModelNumber'] =
        (map['no_model_number'] as bool?) ?? false;

    // Add stock management fields
    optionalFields['inStockWithUs'] =
        (map['in_stock_with_us'] as bool?) ?? false;
    optionalFields['stockQuantity'] = map['stock_quantity'] as int?;
    optionalFields['inStockWithSupplier'] =
        (map['in_stock_with_supplier'] as bool?) ?? false;

    // Add discontinued fields
    optionalFields['isDiscontinued'] =
        (map['is_discontinued'] as bool?) ?? false;
    optionalFields['replacementItemId'] = map['replacement_item_id'] as String?;
    optionalFields['noReplacement'] = (map['no_replacement'] as bool?) ?? false;

    // Add manufacturer URL
    optionalFields['manufacturerUrl'] = map['manufacturer_url'] as String?;

    // Return the item with optional fields if any were added
    return optionalFields.isEmpty
        ? itemBuilder
        : itemBuilder.copyWith(
            archivedImages: optionalFields['archivedImages'] as List<String>?,
            categoryId: optionalFields['categoryId'] as String?,
            subcategoryId: optionalFields['subcategoryId'] as String?,
            categoryName: optionalFields['categoryName'] as String?,
            subcategoryName: optionalFields['subcategoryName'] as String?,
            modelNumber: optionalFields['modelNumber'] as String?,
            noModelNumber: optionalFields['noModelNumber'] as bool?,
            inStockWithUs: optionalFields['inStockWithUs'] as bool?,
            stockQuantity: optionalFields['stockQuantity'] as int?,
            inStockWithSupplier: optionalFields['inStockWithSupplier'] as bool?,
            isDiscontinued: optionalFields['isDiscontinued'] as bool?,
            replacementItemId: optionalFields['replacementItemId'] as String?,
            noReplacement: optionalFields['noReplacement'] as bool?,
            manufacturerUrl: optionalFields['manufacturerUrl'] as String?,
          );
  }

  // Convert QuoteItemModel to database map
  static Map<String, dynamic> quoteItemToDb(
    QuoteItemModel item,
    String quoteId,
  ) {
    // Don't include the ID field to let Supabase generate it
    return {
      'quote_id': quoteId,
      'item_code': item.itemCode,
      'description': item.description,
      'quantity': item.quantity,
      'unit_price': item.unitPrice,
      'profit_margin_percentage': item.profitMarginPercentage,
    };
  }

  // Helper function to safely parse quantity from database
  // Handles int, bool, num, and null values
  static int parseQuantity(dynamic value) {
    if (value == null) return 0;
    if (value is int) return value;
    if (value is bool) return value ? 1 : 0;
    if (value is num) return value.toInt();
    // Try to parse as string
    if (value is String) {
      final parsed = int.tryParse(value);
      if (parsed != null) return parsed;
    }
    return 0;
  }

  // Helper function to safely parse boolean/int fields from database
  // Handles int (0/1), bool, and null values
  static bool parseBooleanInt(dynamic value) {
    if (value == null) return false;
    if (value is bool) return value;
    if (value is int) return value == 1;
    if (value is num) return value.toInt() == 1;
    // Try to parse as string
    if (value is String) {
      final parsed = int.tryParse(value);
      if (parsed != null) return parsed == 1;
      // Check for boolean strings
      final lower = value.toLowerCase();
      if (lower == 'true' || lower == '1') return true;
      if (lower == 'false' || lower == '0') return false;
    }
    return false;
  }

  // Convert database map to QuoteItemModel
  static QuoteItemModel dbToQuoteItem(Map<String, dynamic> map) {
    return QuoteItemModel(
      id: map['id']?.toString(),
      itemCode: (map['item_code'] as String?) ?? '',
      description: (map['description'] as String?) ?? '',
      quantity: parseQuantity(map['quantity']),
      unitPrice: map['unit_price'] is double
          ? map['unit_price'] as double
          : double.parse((map['unit_price'] ?? 0.0).toString()),
      profitMarginPercentage: map['profit_margin_percentage'] is double
          ? map['profit_margin_percentage'] as double
          : double.parse((map['profit_margin_percentage'] ?? 0.0).toString()),
    );
  }

  // Convert QuoteModel to database map
  static Map<String, dynamic> quoteToDb(QuoteModel quote) {
    return {
      'id': quote.id,
      'doc_number': quote.docNumber,
      'cust_code': quote.custCode,
      'date': quote.date.toIso8601String(),
      'client_name': quote.clientName,
      'client_address': quote.clientAddress,
      'delivery_address': quote.deliveryAddress,
      'created_by_user_name': quote.createdByUserName,
      'created_by_user_id': quote.createdByUserId, // Include user ID
      'discount': quote.discount,
      'remarks': quote.remarks,
      'document_type': quote.documentType,
      'status': quote.status, // Quote status: pending, approved, rejected
      // Quote approval workflow fields
      if (quote.approvedByUserId != null) 'approved_by_user_id': quote.approvedByUserId,
      if (quote.rejectedByUserId != null) 'rejected_by_user_id': quote.rejectedByUserId,
      if (quote.rejectionReason != null) 'rejection_reason': quote.rejectionReason,
      if (quote.approvedAt != null) 'approved_at': quote.approvedAt!.toIso8601String(),
      if (quote.rejectedAt != null) 'rejected_at': quote.rejectedAt!.toIso8601String(),
      if (quote.resubmittedAt != null) 'resubmitted_at': quote.resubmittedAt!.toIso8601String(),
      'resubmission_count': quote.resubmissionCount,
      // Client additional information
      'client_vat_number': quote.clientVatNumber,
      'client_location': quote.clientLocation,
      'client_contact_first_name': quote.clientContactFirstName,
      'client_contact_last_name': quote.clientContactLastName,
      'client_contact_phone': quote.clientContactPhone,
      'client_contact_email': quote.clientContactEmail,
      // Surveyor information
      'surveyor_name': quote.surveyorName,
      'surveyor_phone': quote.surveyorPhone,
      'surveyor_email': quote.surveyorEmail,
      // Quote preparer information
      'preparer_name': quote.preparerName,
      'preparer_phone': quote.preparerPhone,
      'preparer_email': quote.preparerEmail,
      // Delivery address options
      'same_delivery_as_invoice': quote.sameDeliveryAsInvoice ? 1 : 0,
      'delivery_contact_person': quote.deliveryContactPerson,
      'delivery_contact_phone': quote.deliveryContactPhone,
      'delivery_contact_email': quote.deliveryContactEmail,
      // Site survey completed by options
      'survey_completed_by_me': quote.surveyCompletedByMe ? 1 : 0,
      'survey_completed_by_name': quote.surveyCompletedByName,
      'survey_completed_by_email': quote.surveyCompletedByEmail,
      'survey_completed_by_phone': quote.surveyCompletedByPhone,
      // Survey and terms options
      'include_survey_section': quote.includeSurveySection ? 1 : 0,
      'include_survey_phone': quote.includeSurveyPhone ? 1 : 0,
      'include_preparer_phone': quote.includePreparerPhone ? 1 : 0,
      'terms_and_conditions': quote.termsAndConditions,
      // Document references (only include if not null)
      if (quote.originalQuoteDocNumber != null)
        'original_quote_doc_number': quote.originalQuoteDocNumber,
      if (quote.parentDepositInvoiceDocNumber != null)
        'parent_deposit_invoice_doc_number': quote.parentDepositInvoiceDocNumber,
    };
  }

  // Convert UserModel to database map
  static Map<String, dynamic> userToDb(UserModel user) {
    return {
      'id': user.id,
      'first_name': user.firstName,
      'last_name': user.lastName,
      'pin': user.pin,
      'email': user.email,
      'phone': user.phone,
      'is_admin': user.isAdmin,
      'failed_attempts': user.failedAttempts,
      'locked_until': user.lockedUntil?.toIso8601String(),
      'is_locked': user.isLocked,
      'profile_picture': user.profilePicture,
      'contact_number': user.contactNumber,
      'is_active': user.isActive,
      'auth_id': user.authId,
    };
  }

  // Convert database map to UserModel
  static UserModel dbToUser(Map<String, dynamic> map) {
    return UserModel(
      id: map['id']?.toString() ?? '',
      firstName: (map['first_name'] as String?) ?? '',
      lastName: (map['last_name'] as String?) ?? '',
      pin: (map['pin'] as String?) ?? '',
      email: map['email'] as String?,
      phone: map['phone'] as String?,
      isAdmin: (map['is_admin'] as bool?) ?? false,
      failedAttempts: (map['failed_attempts'] as int?) ?? 0,
      lockedUntil: map['locked_until'] != null
          ? DateTime.parse(map['locked_until'].toString())
          : null,
      isLocked: (map['is_locked'] as bool?) ?? false,
      profilePicture: map['profile_picture'] as String?,
      contactNumber: map['contact_number'] as String?,
      isActive: (map['is_active'] as bool?) ?? true,
      authId: map['auth_id'] as String?,
    );
  }

  // Convert ClientModel to database map
  static Map<String, dynamic> clientToDb(ClientModel client) {
    return {
      'id': client.id,
      'name': client.name,
      'address': client.address,
      'delivery_address': client.deliveryAddress.isEmpty
          ? null
          : client.deliveryAddress,
      'contact_person': client.contactPerson.isEmpty
          ? null
          : client.contactPerson,
      'phone': client.phone.isEmpty ? null : client.phone,
      'email': client.email.isEmpty ? null : client.email,
      // New company fields
      'vat_number': client.vatNumber.isEmpty ? null : client.vatNumber,
      'location': client.location.isEmpty ? null : client.location,
      'location_map_pin': client.locationMapPin.isEmpty
          ? null
          : client.locationMapPin,
      // New contact person fields
      'contact_first_name': client.contactFirstName.isEmpty
          ? null
          : client.contactFirstName,
      'contact_last_name': client.contactLastName.isEmpty
          ? null
          : client.contactLastName,
      'contact_phone': client.contactPhone.isEmpty ? null : client.contactPhone,
      'contact_email': client.contactEmail.isEmpty ? null : client.contactEmail,
      // Surveyor fields
      'surveyor_name': client.surveyorName.isEmpty ? null : client.surveyorName,
      'surveyor_phone': client.surveyorPhone.isEmpty
          ? null
          : client.surveyorPhone,
      'surveyor_email': client.surveyorEmail.isEmpty
          ? null
          : client.surveyorEmail,
      // Quote preparer fields
      'preparer_name': client.preparerName.isEmpty ? null : client.preparerName,
      'preparer_phone': client.preparerPhone.isEmpty
          ? null
          : client.preparerPhone,
      'preparer_email': client.preparerEmail.isEmpty
          ? null
          : client.preparerEmail,
    };
  }

  // Convert database map to ClientModel
  static ClientModel dbToClient(Map<String, dynamic> map) {
    return ClientModel(
      id: map['id']?.toString() ?? '',
      name: (map['name'] as String?) ?? '',
      clientCode: (map['client_code'] as String?) ?? '',
      address: (map['address'] as String?) ?? '',
      deliveryAddress: (map['delivery_address'] as String?) ?? '',
      contactPerson: (map['contact_person'] as String?) ?? '',
      phone: (map['phone'] as String?) ?? '',
      email: (map['email'] as String?) ?? '',
      // New company fields
      vatNumber: (map['vat_number'] as String?) ?? '',
      location: (map['location'] as String?) ?? '',
      locationMapPin: (map['location_map_pin'] as String?) ?? '',
      // New contact person fields
      contactFirstName: (map['contact_first_name'] as String?) ?? '',
      contactLastName: (map['contact_last_name'] as String?) ?? '',
      contactPhone: (map['contact_phone'] as String?) ?? '',
      contactEmail: (map['contact_email'] as String?) ?? '',
      // Surveyor fields
      surveyorName: (map['surveyor_name'] as String?) ?? '',
      surveyorPhone: (map['surveyor_phone'] as String?) ?? '',
      surveyorEmail: (map['surveyor_email'] as String?) ?? '',
      // Quote preparer fields
      preparerName: (map['preparer_name'] as String?) ?? '',
      preparerPhone: (map['preparer_phone'] as String?) ?? '',
      preparerEmail: (map['preparer_email'] as String?) ?? '',
    );
  }

  // Convert UserRequestModel to database map
  static Map<String, dynamic> userRequestToDb(UserRequestModel request) {
    return {
      'id': request.id,
      'first_name': request.firstName,
      'last_name': request.lastName,
      'email': request.email,
      'phone': request.phone,
      'pin': request.pin,
      'request_date': request.requestDate.toIso8601String(),
      'status': request.status,
    };
  }

  // Convert database map to UserRequestModel
  static UserRequestModel dbToUserRequest(Map<String, dynamic> map) {
    return UserRequestModel(
      id: map['id']?.toString() ?? '',
      firstName: (map['first_name'] as String?) ?? '',
      lastName: (map['last_name'] as String?) ?? '',
      email: (map['email'] as String?) ?? '',
      phone: (map['phone'] as String?) ?? '',
      pin: (map['pin'] as String?) ?? '',
      requestDate: map['request_date'] != null
          ? DateTime.parse(map['request_date'].toString())
          : DateTime.now(),
      status: (map['status'] as String?) ?? 'pending',
      actionedAt: map['actioned_at'] != null
          ? DateTime.parse(map['actioned_at'].toString())
          : null,
      actionedBy: map['actioned_by'] as String?,
    );
  }

  // Convert NotificationModel to database map
  static Map<String, dynamic> notificationToDb(NotificationModel notification) {
    return {
      'id': notification.id,
      'user_id': notification.userId,
      'title': notification.title,
      'message': notification.message,
      'type': notification.type,
      'related_id': notification.relatedId,
      'created_at': notification.createdAt.toIso8601String(),
      'is_read': notification.isRead,
    };
  }

  // Convert database map to NotificationModel
  static NotificationModel dbToNotification(Map<String, dynamic> map) {
    return NotificationModel(
      id: map['id']?.toString() ?? '',
      userId: (map['user_id'] as String?) ?? '',
      title: (map['title'] as String?) ?? '',
      message: (map['message'] as String?) ?? '',
      type: (map['type'] as String?) ?? '',
      relatedId: map['related_id'] as String?,
      createdAt: map['created_at'] != null
          ? DateTime.parse(map['created_at'].toString())
          : DateTime.now(),
      isRead: (map['is_read'] as bool?) ?? false,
      snoozedUntil: map['snoozed_until'] != null
          ? DateTime.parse(map['snoozed_until'].toString())
          : null,
      updatedAt: map['updated_at'] != null
          ? DateTime.parse(map['updated_at'].toString())
          : DateTime.now(),
    );
  }
}

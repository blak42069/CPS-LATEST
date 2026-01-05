import '../models/quote_model.dart';
import '../models/quote_version_model.dart';
import '../models/quote_version_comparison.dart';
import '../utils/error_handler.dart';
import '../utils/supabase_config.dart';
import '../utils/logger.dart';
import '../utils/helpers.dart';
import '../utils/model_adapter.dart';
import 'storage/storage_provider.dart';
import 'storage/storage_provider_factory.dart';
import 'package:intl/intl.dart';

/// Service for managing quote versions and revision history
class QuoteVersionService {
  static final QuoteVersionService _instance = QuoteVersionService._internal();
  factory QuoteVersionService() => _instance;
  QuoteVersionService._internal();

  static final Logger _logger = Logger.getLogger('QuoteVersionService');
  late StorageProvider _storageProvider;
  bool _isInitialized = false;

  Future<void> _initializeProvider() async {
    if (!_isInitialized) {
      _storageProvider = await StorageProviderFactory().getCurrentProvider();
      await _storageProvider.initialize();
      _isInitialized = true;
    }
  }

  /// Create a new version when a quote is updated
  Future<QuoteVersionModel> createVersion({
    required QuoteModel quote,
    required String createdByUserName,
    String? createdByUserId, // Add user ID parameter
    required String changeDescription,
  }) async {
    return await ErrorHandler.handleAsync(() async {
      await _initializeProvider();
      _logger.d('Creating version for quote: ${quote.id}');

      // Get the current version number
      final currentVersionNumber = await _getLatestVersionNumber(quote.id);
      final newVersionNumber = currentVersionNumber + 1;

      // Create the version
      final version = QuoteVersionModel.fromQuote(
        quote: quote,
        versionNumber: newVersionNumber,
        createdByUserName: createdByUserName,
        createdByUserId: createdByUserId, // Pass user ID
        changeDescription: changeDescription,
      );

      // Save version metadata
      final versionData = version.toMap();
      final versionResponse = await _storageProvider.insert(
        SupabaseConfig.quoteVersionsTable,
        versionData,
      );

      final versionId = versionResponse['id'];
      _logger.d('Version created with ID: $versionId');

      // Save version items in batch (much faster)
      if (quote.items.isNotEmpty) {
        final itemsData = quote.items
            .map(
              (item) => {
                'version_id': versionId,
                'item_code': item.itemCode,
                'description': item.description,
                'quantity': item.quantity,
                'unit_price': item.unitPrice,
                'profit_margin_percentage': item.profitMarginPercentage,
                'created_at': DateTime.now().toIso8601String(),
              },
            )
            .toList();

        await _storageProvider.insertBatch(
          SupabaseConfig.quoteVersionItemsTable,
          itemsData,
        );
        _logger.d('Inserted ${quote.items.length} version items in batch');
      }

      _logger.i(
        'Version $newVersionNumber created for quote ${quote.docNumber}',
      );
      return version;
    }, context: 'Creating quote version');
  }

  /// Get all versions for a quote
  Future<List<QuoteVersionModel>> getVersionsForQuote(String quoteId) async {
    return await ErrorHandler.handleAsync(
      () async {
        await _initializeProvider();
        _logger.d('Fetching versions for quote: $quoteId');

        // Get all versions for this quote, ordered by version number descending
        final versionsResponse = await _storageProvider.select(
          SupabaseConfig.quoteVersionsTable,
          equalTo: {'quote_id': quoteId},
        );

        // Sort by version number descending
        versionsResponse.sort(
          (a, b) => (b['version_number'] as int).compareTo(
            a['version_number'] as int,
          ),
        );

        final versions = <QuoteVersionModel>[];

        for (var versionData in versionsResponse) {
          final versionId = (versionData['id'] as String?) ?? '';

          // Get items for this version
          final itemsResponse = await _storageProvider.select(
            SupabaseConfig.quoteVersionItemsTable,
            equalTo: {'version_id': versionId},
          );

          final items = itemsResponse.map((itemData) {
            return QuoteItemModel(
              itemCode: (itemData['item_code'] as String?) ?? '',
              description: (itemData['description'] as String?) ?? '',
              quantity: ModelAdapter.parseQuantity(itemData['quantity']),
              unitPrice: (itemData['unit_price'] as num).toDouble(),
              profitMarginPercentage:
                  (itemData['profit_margin_percentage'] as num?)?.toDouble() ??
                  0.0,
            );
          }).toList();

          versions.add(
            QuoteVersionModel(
              id: versionId,
              quoteId: (versionData['quote_id'] as String?) ?? '',
              versionNumber: (versionData['version_number'] as int?) ?? 0,
              createdAt: DateTime.parse(versionData['created_at'].toString()),
              createdByUserName:
                  (versionData['created_by_user_name'] as String?) ?? '',
              createdByUserId:
                  versionData['created_by_user_id']
                      as String?, // Include user ID
              changeDescription:
                  (versionData['change_description'] as String?) ?? '',
              docNumber: (versionData['doc_number'] as String?) ?? '',
              custCode: (versionData['cust_code'] as String?) ?? '',
              date: DateTime.parse(versionData['date'].toString()),
              clientName: (versionData['client_name'] as String?) ?? '',
              clientAddress: (versionData['client_address'] as String?) ?? '',
              deliveryAddress:
                  (versionData['delivery_address'] as String?) ?? '',
              items: items,
              discount: (versionData['discount'] as num?)?.toDouble() ?? 0.0,
              remarks: (versionData['remarks'] as String?) ?? '',
              documentType:
                  (versionData['document_type'] as String?) ?? 'quote',
              clientVatNumber:
                  (versionData['client_vat_number'] as String?) ?? '',
              clientLocation: (versionData['client_location'] as String?) ?? '',
              clientContactFirstName:
                  (versionData['client_contact_first_name'] as String?) ?? '',
              clientContactLastName:
                  (versionData['client_contact_last_name'] as String?) ?? '',
              clientContactPhone:
                  (versionData['client_contact_phone'] as String?) ?? '',
              clientContactEmail:
                  (versionData['client_contact_email'] as String?) ?? '',
              surveyorName: (versionData['surveyor_name'] as String?) ?? '',
              surveyorPhone: (versionData['surveyor_phone'] as String?) ?? '',
              surveyorEmail: (versionData['surveyor_email'] as String?) ?? '',
              preparerName: (versionData['preparer_name'] as String?) ?? '',
              preparerPhone: (versionData['preparer_phone'] as String?) ?? '',
              preparerEmail: (versionData['preparer_email'] as String?) ?? '',
              includeSurveySection:
                  (versionData['include_survey_section'] as bool?) ?? true,
              includeSurveyPhone:
                  (versionData['include_survey_phone'] as bool?) ?? false,
              includePreparerPhone:
                  (versionData['include_preparer_phone'] as bool?) ?? false,
              termsAndConditions:
                  (versionData['terms_and_conditions'] as String?) ?? '',
              sameDeliveryAsInvoice:
                  (versionData['same_delivery_as_invoice'] as bool?) ?? false,
              deliveryContactPerson:
                  (versionData['delivery_contact_person'] as String?) ?? '',
              deliveryContactPhone:
                  (versionData['delivery_contact_phone'] as String?) ?? '',
              surveyCompletedByMe:
                  (versionData['survey_completed_by_me'] as bool?) ?? true,
              surveyCompletedByName:
                  (versionData['survey_completed_by_name'] as String?) ?? '',
              surveyCompletedByEmail:
                  (versionData['survey_completed_by_email'] as String?) ?? '',
              surveyCompletedByPhone:
                  (versionData['survey_completed_by_phone'] as String?) ?? '',
            ),
          );
        }

        _logger.i('Found ${versions.length} versions for quote: $quoteId');
        return versions;
      },
      context: 'Fetching quote versions',
      fallbackValue: [],
    );
  }

  /// Get a specific version by ID
  Future<QuoteVersionModel?> getVersionById(String versionId) async {
    return await ErrorHandler.handleAsync(() async {
      await _initializeProvider();
      _logger.d('Fetching version: $versionId');

      final versionResponse = await _storageProvider.selectSingle(
        SupabaseConfig.quoteVersionsTable,
        equalTo: {'id': versionId},
      );

      if (versionResponse == null) {
        _logger.w('Version not found: $versionId');
        return null;
      }

      // Get items for this version
      final itemsResponse = await _storageProvider.select(
        SupabaseConfig.quoteVersionItemsTable,
        equalTo: {'version_id': versionId},
      );

      final items = itemsResponse.map((itemData) {
        return QuoteItemModel(
          itemCode: (itemData['item_code'] as String?) ?? '',
          description: (itemData['description'] as String?) ?? '',
          quantity: ModelAdapter.parseQuantity(itemData['quantity']),
          unitPrice: (itemData['unit_price'] as num).toDouble(),
          profitMarginPercentage:
              (itemData['profit_margin_percentage'] as num?)?.toDouble() ?? 0.0,
        );
      }).toList();

      return QuoteVersionModel(
        id: versionId,
        quoteId: (versionResponse['quote_id'] as String?) ?? '',
        versionNumber: (versionResponse['version_number'] as int?) ?? 0,
        createdAt: DateTime.parse(versionResponse['created_at'].toString()),
        createdByUserName:
            (versionResponse['created_by_user_name'] as String?) ?? '',
        createdByUserId:
            versionResponse['created_by_user_id'] as String?, // Include user ID
        changeDescription:
            (versionResponse['change_description'] as String?) ?? '',
        docNumber: (versionResponse['doc_number'] as String?) ?? '',
        custCode: (versionResponse['cust_code'] as String?) ?? '',
        date: DateTime.parse(versionResponse['date'].toString()),
        clientName: (versionResponse['client_name'] as String?) ?? '',
        clientAddress: (versionResponse['client_address'] as String?) ?? '',
        deliveryAddress: (versionResponse['delivery_address'] as String?) ?? '',
        items: items,
        discount: (versionResponse['discount'] as num?)?.toDouble() ?? 0.0,
        remarks: (versionResponse['remarks'] as String?) ?? '',
        documentType: (versionResponse['document_type'] as String?) ?? 'quote',
      );
    }, context: 'Fetching version by ID');
  }

  /// Get the latest version number for a quote
  Future<int> _getLatestVersionNumber(String quoteId) async {
    final versionsResponse = await _storageProvider.select(
      SupabaseConfig.quoteVersionsTable,
      equalTo: {'quote_id': quoteId},
    );

    if (versionsResponse.isEmpty) {
      return 0;
    }

    // Find the maximum version number
    int maxVersion = 0;
    for (var version in versionsResponse) {
      final versionNumber = version['version_number'] as int;
      if (versionNumber > maxVersion) {
        maxVersion = versionNumber;
      }
    }

    return maxVersion;
  }

  /// Delete all versions for a quote (used when deleting a quote)
  Future<void> deleteVersionsForQuote(String quoteId) async {
    return await ErrorHandler.handleAsync(() async {
      await _initializeProvider();
      _logger.i('Deleting all versions for quote: $quoteId');

      // Get all versions
      final versions = await getVersionsForQuote(quoteId);

      // Delete items for each version
      for (var version in versions) {
        await _storageProvider.delete(
          SupabaseConfig.quoteVersionItemsTable,
          equalTo: {'version_id': version.id},
        );
      }

      // Delete all versions
      await _storageProvider.delete(
        SupabaseConfig.quoteVersionsTable,
        equalTo: {'quote_id': quoteId},
      );

      _logger.i('Deleted ${versions.length} versions for quote: $quoteId');
    }, context: 'Deleting quote versions');
  }

  /// Compare two versions and return the differences
  Future<QuoteVersionComparison> compareVersions(
    String versionId1,
    String versionId2,
  ) async {
    return await ErrorHandler.handleAsync(() async {
      await _initializeProvider();
      _logger.d('Comparing versions: $versionId1 vs $versionId2');

      // Get both versions
      final version1 = await getVersionById(versionId1);
      final version2 = await getVersionById(versionId2);

      if (version1 == null || version2 == null) {
        throw Exception('One or both versions not found');
      }

      // Ensure versions are from the same quote
      if (version1.quoteId != version2.quoteId) {
        throw Exception('Cannot compare versions from different quotes');
      }

      // Build list of changes
      final changes = <FieldChange>[];

      // Compare basic fields
      _compareField(
        changes,
        'docNumber',
        'Document Number',
        version1.docNumber,
        version2.docNumber,
        FieldChangeType.text,
      );
      _compareField(
        changes,
        'custCode',
        'Customer Code',
        version1.custCode,
        version2.custCode,
        FieldChangeType.text,
      );
      _compareField(
        changes,
        'date',
        'Date',
        DateFormat('dd/MM/yyyy').format(version1.date),
        DateFormat('dd/MM/yyyy').format(version2.date),
        FieldChangeType.date,
      );
      _compareField(
        changes,
        'clientName',
        'Client Name',
        version1.clientName,
        version2.clientName,
        FieldChangeType.text,
      );
      _compareField(
        changes,
        'clientAddress',
        'Client Address',
        version1.clientAddress,
        version2.clientAddress,
        FieldChangeType.text,
      );
      _compareField(
        changes,
        'deliveryAddress',
        'Delivery Address',
        version1.deliveryAddress,
        version2.deliveryAddress,
        FieldChangeType.text,
      );
      _compareField(
        changes,
        'discount',
        'Discount',
        Helpers.formatCurrency(version1.discount),
        Helpers.formatCurrency(version2.discount),
        FieldChangeType.number,
      );
      _compareField(
        changes,
        'remarks',
        'Remarks',
        version1.remarks,
        version2.remarks,
        FieldChangeType.text,
      );
      _compareField(
        changes,
        'documentType',
        'Document Type',
        version1.documentType,
        version2.documentType,
        FieldChangeType.text,
      );

      // Compare client information
      _compareField(
        changes,
        'clientVatNumber',
        'Client VAT Number',
        version1.clientVatNumber,
        version2.clientVatNumber,
        FieldChangeType.text,
      );
      _compareField(
        changes,
        'clientLocation',
        'Client Location',
        version1.clientLocation,
        version2.clientLocation,
        FieldChangeType.text,
      );
      _compareField(
        changes,
        'clientContactFirstName',
        'Client Contact First Name',
        version1.clientContactFirstName,
        version2.clientContactFirstName,
        FieldChangeType.text,
      );
      _compareField(
        changes,
        'clientContactLastName',
        'Client Contact Last Name',
        version1.clientContactLastName,
        version2.clientContactLastName,
        FieldChangeType.text,
      );
      _compareField(
        changes,
        'clientContactPhone',
        'Client Contact Phone',
        version1.clientContactPhone,
        version2.clientContactPhone,
        FieldChangeType.text,
      );
      _compareField(
        changes,
        'clientContactEmail',
        'Client Contact Email',
        version1.clientContactEmail,
        version2.clientContactEmail,
        FieldChangeType.text,
      );

      // Compare surveyor information
      _compareField(
        changes,
        'surveyorName',
        'Surveyor Name',
        version1.surveyorName,
        version2.surveyorName,
        FieldChangeType.text,
      );
      _compareField(
        changes,
        'surveyorPhone',
        'Surveyor Phone',
        version1.surveyorPhone,
        version2.surveyorPhone,
        FieldChangeType.text,
      );
      _compareField(
        changes,
        'surveyorEmail',
        'Surveyor Email',
        version1.surveyorEmail,
        version2.surveyorEmail,
        FieldChangeType.text,
      );

      // Compare preparer information
      _compareField(
        changes,
        'preparerName',
        'Preparer Name',
        version1.preparerName,
        version2.preparerName,
        FieldChangeType.text,
      );
      _compareField(
        changes,
        'preparerPhone',
        'Preparer Phone',
        version1.preparerPhone,
        version2.preparerPhone,
        FieldChangeType.text,
      );
      _compareField(
        changes,
        'preparerEmail',
        'Preparer Email',
        version1.preparerEmail,
        version2.preparerEmail,
        FieldChangeType.text,
      );

      // Compare boolean fields
      _compareField(
        changes,
        'includeSurveySection',
        'Include Survey Section',
        version1.includeSurveySection.toString(),
        version2.includeSurveySection.toString(),
        FieldChangeType.boolean,
      );
      _compareField(
        changes,
        'includeSurveyPhone',
        'Include Survey Phone',
        version1.includeSurveyPhone.toString(),
        version2.includeSurveyPhone.toString(),
        FieldChangeType.boolean,
      );
      _compareField(
        changes,
        'includePreparerPhone',
        'Include Preparer Phone',
        version1.includePreparerPhone.toString(),
        version2.includePreparerPhone.toString(),
        FieldChangeType.boolean,
      );
      _compareField(
        changes,
        'sameDeliveryAsInvoice',
        'Same Delivery as Invoice',
        version1.sameDeliveryAsInvoice.toString(),
        version2.sameDeliveryAsInvoice.toString(),
        FieldChangeType.boolean,
      );
      _compareField(
        changes,
        'surveyCompletedByMe',
        'Survey Completed By Me',
        version1.surveyCompletedByMe.toString(),
        version2.surveyCompletedByMe.toString(),
        FieldChangeType.boolean,
      );

      // Compare terms and conditions
      _compareField(
        changes,
        'termsAndConditions',
        'Terms and Conditions',
        version1.termsAndConditions,
        version2.termsAndConditions,
        FieldChangeType.text,
      );

      // Compare delivery contact information
      _compareField(
        changes,
        'deliveryContactPerson',
        'Delivery Contact Person',
        version1.deliveryContactPerson,
        version2.deliveryContactPerson,
        FieldChangeType.text,
      );
      _compareField(
        changes,
        'deliveryContactPhone',
        'Delivery Contact Phone',
        version1.deliveryContactPhone,
        version2.deliveryContactPhone,
        FieldChangeType.text,
      );

      // Compare survey completed by information
      _compareField(
        changes,
        'surveyCompletedByName',
        'Survey Completed By Name',
        version1.surveyCompletedByName,
        version2.surveyCompletedByName,
        FieldChangeType.text,
      );
      _compareField(
        changes,
        'surveyCompletedByEmail',
        'Survey Completed By Email',
        version1.surveyCompletedByEmail,
        version2.surveyCompletedByEmail,
        FieldChangeType.text,
      );
      _compareField(
        changes,
        'surveyCompletedByPhone',
        'Survey Completed By Phone',
        version1.surveyCompletedByPhone,
        version2.surveyCompletedByPhone,
        FieldChangeType.text,
      );

      // Compare calculated totals
      _compareField(
        changes,
        'subTotal',
        'Subtotal',
        Helpers.formatCurrency(version1.subTotal),
        Helpers.formatCurrency(version2.subTotal),
        FieldChangeType.number,
      );
      _compareField(
        changes,
        'vat',
        'VAT',
        Helpers.formatCurrency(version1.vat),
        Helpers.formatCurrency(version2.vat),
        FieldChangeType.number,
      );
      _compareField(
        changes,
        'total',
        'Total',
        Helpers.formatCurrency(version1.total),
        Helpers.formatCurrency(version2.total),
        FieldChangeType.number,
      );

      // Compare items
      final itemsChange = _compareItems(version1.items, version2.items);
      if (itemsChange.hasChanges) {
        changes.add(
          FieldChange(
            fieldName: 'items',
            displayName: 'Items',
            oldValue: itemsChange,
            newValue: itemsChange,
            type: FieldChangeType.items,
          ),
        );
      }

      _logger.i('Found ${changes.length} changes between versions');
      return QuoteVersionComparison(
        version1: version1,
        version2: version2,
        changes: changes,
      );
    }, context: 'Comparing quote versions');
  }

  /// Helper method to compare a single field
  void _compareField(
    List<FieldChange> changes,
    String fieldName,
    String displayName,
    dynamic oldValue,
    dynamic newValue,
    FieldChangeType type,
  ) {
    if (oldValue != newValue) {
      changes.add(
        FieldChange(
          fieldName: fieldName,
          displayName: displayName,
          oldValue: oldValue,
          newValue: newValue,
          type: type,
        ),
      );
    }
  }

  /// Helper method to compare items between two versions
  ItemsChange _compareItems(
    List<QuoteItemModel> items1,
    List<QuoteItemModel> items2,
  ) {
    final addedItems = <QuoteItemModel>[];
    final removedItems = <QuoteItemModel>[];
    final modifiedItems = <ItemFieldChange>[];

    // Find added and modified items
    for (var item2 in items2) {
      final matchingItem1 = items1.firstWhere(
        (item1) => item1.itemCode == item2.itemCode,
        orElse: () => QuoteItemModel(
          itemCode: '',
          description: '',
          quantity: 0,
          unitPrice: 0,
        ),
      );

      if (matchingItem1.itemCode.isEmpty) {
        // Item was added in version 2
        addedItems.add(item2);
      } else {
        // Check if item was modified
        final changedFields = <String>[];
        if (matchingItem1.description != item2.description) {
          changedFields.add('description');
        }
        if (matchingItem1.quantity != item2.quantity) {
          changedFields.add('quantity');
        }
        if (matchingItem1.unitPrice != item2.unitPrice) {
          changedFields.add('unitPrice');
        }

        if (changedFields.isNotEmpty) {
          modifiedItems.add(
            ItemFieldChange(
              oldItem: matchingItem1,
              newItem: item2,
              changedFields: changedFields,
            ),
          );
        }
      }
    }

    // Find removed items
    for (var item1 in items1) {
      final matchingItem2 = items2.firstWhere(
        (item2) => item2.itemCode == item1.itemCode,
        orElse: () => QuoteItemModel(
          itemCode: '',
          description: '',
          quantity: 0,
          unitPrice: 0,
        ),
      );

      if (matchingItem2.itemCode.isEmpty) {
        // Item was removed in version 2
        removedItems.add(item1);
      }
    }

    return ItemsChange(
      addedItems: addedItems,
      removedItems: removedItems,
      modifiedItems: modifiedItems,
    );
  }
}

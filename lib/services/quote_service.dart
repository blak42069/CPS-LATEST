import '../models/quote_model.dart';
import '../models/permission_model_v2.dart';
import '../utils/supabase_config.dart';
import '../utils/model_adapter.dart';
import '../utils/transaction_helper.dart';
import '../utils/error_handler.dart';
import '../utils/logger.dart';
import 'storage/storage_provider.dart';
import 'storage/storage_provider_factory.dart';
import 'quote_version_service.dart';
import 'permission_service.dart';
import 'client_service.dart';
import 'edge_function_service.dart';
import 'auth_service.dart';
import 'quote_approval_workflow_service.dart';
import 'notification_service.dart';

class QuoteService {
  late StorageProvider _storageProvider;
  final StorageProviderFactory _factory = StorageProviderFactory();
  final QuoteVersionService _versionService = QuoteVersionService();
  final PermissionService _permissionService = PermissionService();
  final QuoteApprovalWorkflowService _workflowService = QuoteApprovalWorkflowService();
  final NotificationService _notificationService = NotificationService();
  static final Logger _logger = Logger.getLogger('QuoteService');
  bool _initialized = false;

  // Initialize the storage provider
  Future<void> _initializeProvider() async {
    if (!_initialized) {
      _storageProvider = await _factory.getCurrentProvider();
      await _storageProvider.initialize();
      _initialized = true;
    }
  }

  // Create a new quote
  Future<QuoteModel> createQuote(QuoteModel quote) async {
    return await ErrorHandler.handleAsync(() async {
      // Check permission
      await _permissionService.requirePermission(Permission.createQuote);

      await _initializeProvider();
      _logger.i('Creating quote for client: ${quote.clientName}');

      // Check quote approval workflow settings
      final workflowEnabled = await _workflowService.isWorkflowEnabled();
      String quoteStatus = quote.status;
      
      if (workflowEnabled && quote.documentType.toLowerCase() == 'quote' && quote.createdByUserId != null) {
        // Check if user is an approver
        final isApprover = await _workflowService.isUserApprover(quote.createdByUserId!);
        if (!isApprover) {
          // User is not an approver, quote needs approval
          quoteStatus = 'pending';
          _logger.i('Quote requires approval - workflow enabled and user is not an approver');
        } else {
          // User is an approver, quote is auto-approved
          quoteStatus = 'approved';
          _logger.i('Quote auto-approved - user is an approver');
        }
      }

      // Update quote with determined status
      final quoteWithStatus = quote.copyWith(status: quoteStatus);

      return await TransactionHelper.execute(
        operation: () async {
          // First, insert the quote
          final quoteData = ModelAdapter.quoteToDb(quoteWithStatus);
          final items = quoteWithStatus.items;

          final quoteResponse = await _storageProvider.insert(
            SupabaseConfig.quotesTable,
            quoteData,
          );

          final quoteId = quoteResponse['id'] as String;
          _logger.d('Quote created with ID: $quoteId');

          // Then, insert all quote items in a single batch operation (much faster)
          if (items.isNotEmpty) {
            final itemsData = items
                .map((item) => ModelAdapter.quoteItemToDb(item, quoteId))
                .toList();

            await _storageProvider.insertBatch(
              SupabaseConfig.quoteItemsTable,
              itemsData,
            );
            _logger.d('Inserted ${items.length} quote items in batch');
          }

          _logger.i('Quote created successfully with ${items.length} items');

          // Return the quote with the new ID immediately
          final quoteWithId = quoteWithStatus.copyWith(id: quoteId);

          // Send notifications if workflow is enabled and quote needs approval
          if (workflowEnabled && quoteStatus == 'pending' && quote.createdByUserId != null) {
            Future.microtask(() async {
              try {
                final approvers = await _workflowService.getApproverUserIds();
                if (approvers.isNotEmpty) {
                  await _notificationService.sendBulkNotifications(
                    userIds: approvers,
                    title: 'New Quote Requires Approval',
                    message: 'Quote ${quote.docNumber} for ${quote.clientName} requires your approval.',
                    type: 'quote_created',
                    relatedId: quoteId,
                  );
                  _logger.i('Sent approval notifications to ${approvers.length} approvers');
                }
              } catch (e) {
                _logger.w('Failed to send approval notifications: $e');
              }
            });
          }

          // Create initial version and notify workflow system in background (non-blocking)
          // This allows quote creation to return immediately while these operations complete
          Future.microtask(() async {
            try {
              // Create initial version for the quote
              await _versionService.createVersion(
                quote: quoteWithId,
                createdByUserName: quote.createdByUserName,
                createdByUserId: quote.createdByUserId,
                changeDescription: 'Initial quote creation',
              );
              _logger.i('Initial version created for quote: ${quote.docNumber}');
            } catch (e) {
              // Log error but don't fail quote creation if version creation fails
              _logger.w(
                'Failed to create initial version for quote ${quote.docNumber}: $e',
              );
            }

            // Notify workflow system
            try {
              final authService = AuthService();
              final currentUser = await authService.getCurrentUser();
              if (currentUser != null) {
                final edgeFunctionService = EdgeFunctionService();
                await edgeFunctionService.callEdgeFunction(
                  functionName: 'workflow-notifier',
                  body: {
                    'actor_user_id': currentUser.id,
                    'quote_id': quoteId,
                    'action': 'QUOTE_CREATED',
                    'extra': {'client_id': quote.custCode},
                  },
                );
              }
            } catch (e) {
              // Log but don't fail quote creation if notification fails
              _logger.w(
                'Failed to send workflow notification for quote creation: $e',
              );
            }
          });

          // Return immediately - background tasks will complete asynchronously
          return quoteWithId;
        },
        description: 'Create quote transaction',
      );
    }, context: 'Creating quote');
  }

  // Helper method to call the optimized database function
  Future<List<QuoteModel>> _getQuotesWithItemsOptimized({
    String? clientName,
    String? createdByUserName,
    String? createdByUserId,
    String? documentType,
    DateTime? startDate,
    DateTime? endDate,
    int? limit,
    int offset = 0,
  }) async {
    await _initializeProvider();

    // Build the function call parameters
    final params = <String, dynamic>{};
    if (clientName != null) params['p_client_name'] = clientName;
    if (createdByUserName != null) {
      params['p_created_by_user_name'] = createdByUserName;
    }
    if (createdByUserId != null) {
      params['p_created_by_user_id'] = createdByUserId;
    }
    if (documentType != null) params['p_document_type'] = documentType;
    if (startDate != null) params['p_start_date'] = startDate.toIso8601String();
    if (endDate != null) params['p_end_date'] = endDate.toIso8601String();
    if (limit != null) params['p_limit'] = limit;
    params['p_offset'] = offset;

    // Call the database function using RPC
    final response = await _storageProvider.rpc(
      'get_quotes_with_items',
      params,
    );

    // Parse the JSONB response
    final List<dynamic> quotesData = response is List ? response : [];

    // Convert to QuoteModel objects
    final quotes = quotesData.map<QuoteModel>((quoteData) {
      // Parse items from the embedded items array
      final List<dynamic> itemsData =
          (quoteData['items'] as List<dynamic>?) ?? [];
      final items = itemsData.map<QuoteItemModel>((itemData) {
        final itemMap = itemData as Map<String, dynamic>;
        return QuoteItemModel(
          id: itemMap['id'] as String?,
          itemCode: (itemMap['item_code'] as String?) ?? '',
          description: (itemMap['description'] as String?) ?? '',
          quantity: ModelAdapter.parseQuantity(itemMap['quantity']),
          unitPrice: itemMap['unit_price'] is double
              ? (itemMap['unit_price'] as double)
              : double.parse(
                  ((itemMap['unit_price'] as num?) ?? 0.0).toString(),
                ),
          profitMarginPercentage: itemMap['profit_margin_percentage'] is double
              ? (itemMap['profit_margin_percentage'] as double)
              : double.parse(
                  ((itemMap['profit_margin_percentage'] as num?) ?? 0.0)
                      .toString(),
                ),
        );
      }).toList();

      // Create the QuoteModel with ALL fields
      final quoteMap = quoteData as Map<String, dynamic>;
      return QuoteModel(
        id: quoteMap['id'] as String,
        docNumber: (quoteMap['doc_number'] as String?) ?? '',
        custCode: (quoteMap['cust_code'] as String?) ?? '',
        date: DateTime.parse(quoteMap['date'] as String),
        clientName: (quoteMap['client_name'] as String?) ?? '',
        clientAddress: (quoteMap['client_address'] as String?) ?? '',
        deliveryAddress: (quoteMap['delivery_address'] as String?) ?? '',
        createdByUserName: (quoteMap['created_by_user_name'] as String?) ?? '',
        createdByUserId: quoteMap['created_by_user_id'] as String?,
        items: items,
        discount: quoteMap['discount'] is double
            ? (quoteMap['discount'] as double)
            : double.parse(((quoteMap['discount'] as num?) ?? 0.0).toString()),
        remarks: (quoteMap['remarks'] as String?) ?? '',
        documentType: (quoteMap['document_type'] as String?) ?? 'quote',
        status: (quoteMap['status'] as String?) ?? 'pending',
        // Quote approval workflow fields
        approvedByUserId: quoteMap['approved_by_user_id'] as String?,
        rejectedByUserId: quoteMap['rejected_by_user_id'] as String?,
        rejectionReason: quoteMap['rejection_reason'] as String?,
        approvedAt: quoteMap['approved_at'] != null
            ? DateTime.parse(quoteMap['approved_at'].toString())
            : null,
        rejectedAt: quoteMap['rejected_at'] != null
            ? DateTime.parse(quoteMap['rejected_at'].toString())
            : null,
        resubmittedAt: quoteMap['resubmitted_at'] != null
            ? DateTime.parse(quoteMap['resubmitted_at'].toString())
            : null,
        resubmissionCount: (quoteMap['resubmission_count'] as int?) ?? 0,
        // Client additional information
        clientVatNumber: (quoteMap['client_vat_number'] as String?) ?? '',
        clientLocation: (quoteMap['client_location'] as String?) ?? '',
        clientContactFirstName:
            (quoteMap['client_contact_first_name'] as String?) ?? '',
        clientContactLastName:
            (quoteMap['client_contact_last_name'] as String?) ?? '',
        clientContactPhone: (quoteMap['client_contact_phone'] as String?) ?? '',
        clientContactEmail: (quoteMap['client_contact_email'] as String?) ?? '',
        // Surveyor information
        surveyorName: (quoteMap['surveyor_name'] as String?) ?? '',
        surveyorPhone: (quoteMap['surveyor_phone'] as String?) ?? '',
        surveyorEmail: (quoteMap['surveyor_email'] as String?) ?? '',
        // Quote preparer information
        preparerName: (quoteMap['preparer_name'] as String?) ?? '',
        preparerPhone: (quoteMap['preparer_phone'] as String?) ?? '',
        preparerEmail: (quoteMap['preparer_email'] as String?) ?? '',
        // Survey and terms options
        includeSurveySection: ModelAdapter.parseBooleanInt(
          quoteMap['include_survey_section'],
        ),
        includeSurveyPhone: ModelAdapter.parseBooleanInt(
          quoteMap['include_survey_phone'],
        ),
        includePreparerPhone: ModelAdapter.parseBooleanInt(
          quoteMap['include_preparer_phone'],
        ),
        termsAndConditions:
            (quoteMap['terms_and_conditions'] as String?) ??
            'Quotes valid for 60 days from quotation date. Our standard T\'s & C\'s apply',
        // Delivery address options
        sameDeliveryAsInvoice: ModelAdapter.parseBooleanInt(
          quoteMap['same_delivery_as_invoice'],
        ),
        deliveryContactPerson:
            (quoteMap['delivery_contact_person'] as String?) ?? '',
        deliveryContactPhone:
            (quoteMap['delivery_contact_phone'] as String?) ?? '',
        deliveryContactEmail:
            (quoteMap['delivery_contact_email'] as String?) ?? '',
        // Site survey completed by options
        surveyCompletedByMe: ModelAdapter.parseBooleanInt(
          quoteMap['survey_completed_by_me'],
        ),
        surveyCompletedByName:
            (quoteMap['survey_completed_by_name'] as String?) ?? '',
        surveyCompletedByEmail:
            (quoteMap['survey_completed_by_email'] as String?) ?? '',
        surveyCompletedByPhone:
            (quoteMap['survey_completed_by_phone'] as String?) ?? '',
        // Document template
        templateId: quoteMap['template_id'] as String?,
        // Document references
        originalQuoteDocNumber:
            (quoteMap['original_quote_doc_number'] as String?),
        parentDepositInvoiceDocNumber:
            (quoteMap['parent_deposit_invoice_doc_number'] as String?),
      );
    }).toList();

    return quotes;
  }

  // Get all quotes (optimized - uses database function to eliminate N+1 queries)
  // For backward compatibility, this returns all quotes without pagination
  Future<List<QuoteModel>> getAllQuotes() async {
    return await ErrorHandler.handleAsync(() async {
      _logger.d('Fetching all quotes (optimized)');
      final quotes = await _getQuotesWithItemsOptimized();
      _logger.i('Fetched ${quotes.length} quotes');
      return quotes;
    }, context: 'Fetching all quotes');
  }

  // Get quotes with pagination (optimized)
  Future<List<QuoteModel>> getQuotesPaginated({
    int limit = 50,
    int offset = 0,
  }) async {
    return await ErrorHandler.handleAsync(() async {
      _logger.d(
        'Fetching quotes with pagination (limit: $limit, offset: $offset)',
      );
      final quotes = await _getQuotesWithItemsOptimized(
        limit: limit,
        offset: offset,
      );
      _logger.i('Fetched ${quotes.length} quotes (paginated)');
      return quotes;
    }, context: 'Fetching quotes (paginated)');
  }

  // Get quote by ID
  Future<QuoteModel?> getQuoteById(String id) async {
    return await ErrorHandler.handleAsync(() async {
      await _initializeProvider();
      _logger.d('Fetching quote by ID: $id');

      // Get the quote
      final quoteResponse = await _storageProvider.selectSingle(
        SupabaseConfig.quotesTable,
        equalTo: {'id': id},
      );

      if (quoteResponse == null) {
        _logger.w('Quote not found: $id');
        return null;
      }

      // Get the items for this quote
      final itemsResponse = await _storageProvider.select(
        SupabaseConfig.quoteItemsTable,
        equalTo: {'quote_id': id},
      );

      // Convert the items to QuoteItemModel objects
      final items = itemsResponse
          .map<QuoteItemModel>(
            (itemData) => QuoteItemModel(
              id: itemData['id']?.toString(),
              itemCode: (itemData['item_code'] as String?) ?? '',
              description: (itemData['description'] as String?) ?? '',
              quantity: ModelAdapter.parseQuantity(itemData['quantity']),
              unitPrice: itemData['unit_price'] is double
                  ? itemData['unit_price'] as double
                  : double.parse((itemData['unit_price'] ?? 0.0).toString()),
              profitMarginPercentage:
                  itemData['profit_margin_percentage'] is double
                  ? itemData['profit_margin_percentage'] as double
                  : double.parse(
                      (itemData['profit_margin_percentage'] ?? 0.0).toString(),
                    ),
            ),
          )
          .toList();

      // Create the QuoteModel with ALL fields
      _logger.i('Quote found: $id with ${items.length} items');
      return QuoteModel(
        id: id,
        docNumber: (quoteResponse['doc_number'] as String?) ?? '',
        custCode: (quoteResponse['cust_code'] as String?) ?? '',
        date: DateTime.parse(quoteResponse['date'].toString()),
        clientName: (quoteResponse['client_name'] as String?) ?? '',
        clientAddress: (quoteResponse['client_address'] as String?) ?? '',
        deliveryAddress: (quoteResponse['delivery_address'] as String?) ?? '',
        createdByUserName:
            (quoteResponse['created_by_user_name'] as String?) ?? '',
        createdByUserId:
            quoteResponse['created_by_user_id'] as String?, // Include user ID
        items: items,
        discount: quoteResponse['discount'] is double
            ? quoteResponse['discount'] as double
            : double.parse((quoteResponse['discount'] ?? 0.0).toString()),
        remarks: (quoteResponse['remarks'] as String?) ?? '',
        documentType: (quoteResponse['document_type'] as String?) ?? 'quote',
        status: (quoteResponse['status'] as String?) ?? 'pending',
        // Quote approval workflow fields
        approvedByUserId: quoteResponse['approved_by_user_id'] as String?,
        rejectedByUserId: quoteResponse['rejected_by_user_id'] as String?,
        rejectionReason: quoteResponse['rejection_reason'] as String?,
        approvedAt: quoteResponse['approved_at'] != null
            ? DateTime.parse(quoteResponse['approved_at'].toString())
            : null,
        rejectedAt: quoteResponse['rejected_at'] != null
            ? DateTime.parse(quoteResponse['rejected_at'].toString())
            : null,
        resubmittedAt: quoteResponse['resubmitted_at'] != null
            ? DateTime.parse(quoteResponse['resubmitted_at'].toString())
            : null,
        resubmissionCount: (quoteResponse['resubmission_count'] as int?) ?? 0,
        // Client additional information
        clientVatNumber: (quoteResponse['client_vat_number'] as String?) ?? '',
        clientLocation: (quoteResponse['client_location'] as String?) ?? '',
        clientContactFirstName:
            (quoteResponse['client_contact_first_name'] as String?) ?? '',
        clientContactLastName:
            (quoteResponse['client_contact_last_name'] as String?) ?? '',
        clientContactPhone:
            (quoteResponse['client_contact_phone'] as String?) ?? '',
        clientContactEmail:
            (quoteResponse['client_contact_email'] as String?) ?? '',
        // Surveyor information
        surveyorName: (quoteResponse['surveyor_name'] as String?) ?? '',
        surveyorPhone: (quoteResponse['surveyor_phone'] as String?) ?? '',
        surveyorEmail: (quoteResponse['surveyor_email'] as String?) ?? '',
        // Quote preparer information
        preparerName: (quoteResponse['preparer_name'] as String?) ?? '',
        preparerPhone: (quoteResponse['preparer_phone'] as String?) ?? '',
        preparerEmail: (quoteResponse['preparer_email'] as String?) ?? '',
        // Survey and terms options
        includeSurveySection: ModelAdapter.parseBooleanInt(
          quoteResponse['include_survey_section'],
        ),
        includeSurveyPhone: ModelAdapter.parseBooleanInt(
          quoteResponse['include_survey_phone'],
        ),
        includePreparerPhone: ModelAdapter.parseBooleanInt(
          quoteResponse['include_preparer_phone'],
        ),
        termsAndConditions:
            (quoteResponse['terms_and_conditions'] as String?) ??
            'Quotes valid for 60 days from quotation date. Our standard T\'s & C\'s apply',
        // Delivery address options
        sameDeliveryAsInvoice: ModelAdapter.parseBooleanInt(
          quoteResponse['same_delivery_as_invoice'],
        ),
        deliveryContactPerson:
            (quoteResponse['delivery_contact_person'] as String?) ?? '',
        deliveryContactPhone:
            (quoteResponse['delivery_contact_phone'] as String?) ?? '',
        deliveryContactEmail:
            (quoteResponse['delivery_contact_email'] as String?) ?? '',
        // Site survey completed by options
        surveyCompletedByMe: ModelAdapter.parseBooleanInt(
          quoteResponse['survey_completed_by_me'],
        ),
        surveyCompletedByName:
            (quoteResponse['survey_completed_by_name'] as String?) ?? '',
        surveyCompletedByEmail:
            (quoteResponse['survey_completed_by_email'] as String?) ?? '',
        surveyCompletedByPhone:
            (quoteResponse['survey_completed_by_phone'] as String?) ?? '',
        // Document template
        templateId: quoteResponse['template_id'] as String?,
        // Document references
        originalQuoteDocNumber:
            (quoteResponse['original_quote_doc_number'] as String?),
        parentDepositInvoiceDocNumber:
            (quoteResponse['parent_deposit_invoice_doc_number'] as String?),
      );
    }, context: 'Fetching quote by ID');
  }

  // Get quote by document number
  Future<QuoteModel?> getQuoteByDocNumber(String docNumber) async {
    return await ErrorHandler.handleAsync(() async {
      await _initializeProvider();
      _logger.d('Fetching quote by doc number: $docNumber');

      // Get the quote by doc number
      final quoteResponse = await _storageProvider.selectSingle(
        SupabaseConfig.quotesTable,
        equalTo: {'doc_number': docNumber},
      );

      if (quoteResponse == null) {
        _logger.w('Quote not found with doc number: $docNumber');
        return null;
      }

      final quoteId = quoteResponse['id'] as String;
      return await getQuoteById(quoteId);
    }, context: 'Fetching quote by doc number');
  }

  // Create a version for an existing quote (backfill for quotes created before versioning)
  Future<void> createVersionForExistingQuote({
    required String quoteId,
    required String createdByUserName,
    String? createdByUserId,
    String? changeDescription,
  }) async {
    return await ErrorHandler.handleAsync(() async {
      await _initializeProvider();
      _logger.i('Creating version for existing quote: $quoteId');

      // Get the quote
      final quote = await getQuoteById(quoteId);
      if (quote == null) {
        throw Exception('Quote not found: $quoteId');
      }

      // Check if versions already exist
      final existingVersions = await _versionService.getVersionsForQuote(
        quoteId,
      );
      if (existingVersions.isNotEmpty) {
        _logger.w(
          'Quote already has ${existingVersions.length} versions. Skipping version creation.',
        );
        return;
      }

      // Create the initial version
      await _versionService.createVersion(
        quote: quote,
        createdByUserName: createdByUserName,
        createdByUserId: createdByUserId ?? quote.createdByUserId,
        changeDescription:
            changeDescription ?? 'Initial quote version (backfilled)',
      );

      _logger.i('Version created successfully for quote: ${quote.docNumber}');
    }, context: 'Creating version for existing quote');
  }

  // Update a quote (without versioning - for backward compatibility)
  Future<void> updateQuote(QuoteModel quote) async {
    return await ErrorHandler.handleAsync(() async {
      // Check permission
      await _permissionService.requirePermission(Permission.editQuote);

      await _initializeProvider();
      _logger.i('Updating quote: ${quote.docNumber}');

      // Check if this is a resubmission after rejection
      final existingQuote = await getQuoteById(quote.id);
      final isResubmission = existingQuote != null &&
          existingQuote.status == 'rejected' &&
          quote.documentType.toLowerCase() == 'quote';

      // Prepare update data
      final updateData = ModelAdapter.quoteToDb(quote);
      
      if (isResubmission) {
        // This is a resubmission - reset status to pending and update resubmission fields
        updateData['status'] = 'pending';
        updateData['resubmitted_at'] = DateTime.now().toIso8601String();
        updateData['resubmission_count'] = (existingQuote.resubmissionCount) + 1;
        // Keep rejected_by_user_id so only that admin can approve/reject
        _logger.i('Quote resubmitted after rejection (count: ${updateData['resubmission_count']})');
      }

      return await TransactionHelper.execute(
        operation: () async {
          // Update the date and timestamp in the document number when quote is edited
          final updatedQuote = quote.documentType.toLowerCase() == 'quote'
              ? quote.updateDocumentNumberDateAndTime()
              : quote;

          // Update the quote data
          final quoteData = ModelAdapter.quoteToDb(updatedQuote);
          
          // Merge resubmission data if applicable
          if (isResubmission) {
            quoteData['status'] = 'pending';
            quoteData['resubmitted_at'] = DateTime.now().toIso8601String();
            quoteData['resubmission_count'] = existingQuote.resubmissionCount + 1;
            // Keep rejected_by_user_id so only that admin can approve/reject
          }

          await _storageProvider.update(
            SupabaseConfig.quotesTable,
            quoteData,
            equalTo: {'id': quote.id},
          );

          // Delete existing items
          await _storageProvider.delete(
            SupabaseConfig.quoteItemsTable,
            equalTo: {'quote_id': quote.id},
          );

          // Insert new items in batch (much faster)
          if (updatedQuote.items.isNotEmpty) {
            final itemsData = updatedQuote.items
                .map(
                  (item) => ModelAdapter.quoteItemToDb(item, updatedQuote.id),
                )
                .toList();

            await _storageProvider.insertBatch(
              SupabaseConfig.quoteItemsTable,
              itemsData,
            );
            _logger.d(
              'Updated ${updatedQuote.items.length} quote items in batch',
            );
          }

          _logger.i('Quote updated successfully: ${updatedQuote.docNumber}');
        },
        description: 'Update quote transaction',
      );
    }, context: 'Updating quote');
  }

  // Update a quote with version tracking
  Future<void> updateQuoteWithVersion({
    required QuoteModel quote,
    required String updatedByUserName,
    String? updatedByUserId, // Add user ID parameter
    required String changeDescription,
  }) async {
    return await ErrorHandler.handleAsync(() async {
      // Check permission
      await _permissionService.requirePermission(Permission.editQuote);

      await _initializeProvider();
      _logger.i('Updating quote with versioning: ${quote.docNumber}');

      return await TransactionHelper.execute(
        operation: () async {
          // Reload the current persisted quote so we capture its state BEFORE applying updates
          final existingQuote = await getQuoteById(quote.id);
          if (existingQuote == null) {
            throw Exception('Quote not found for versioning: ${quote.id}');
          }

          // Check if this is a resubmission after rejection
          final isResubmission = existingQuote.status == 'rejected' &&
              quote.documentType.toLowerCase() == 'quote';

          // Create a version of the current quote before updating (preserve old document number)
          await _versionService.createVersion(
            quote: existingQuote,
            createdByUserName: updatedByUserName,
            createdByUserId: updatedByUserId, // Pass user ID
            changeDescription: isResubmission
                ? 'Quote resubmitted after rejection (resubmission #${existingQuote.resubmissionCount + 1})'
                : changeDescription,
          );

          // Update the date and timestamp in the document number when quote is edited
          final updatedQuote = quote.documentType.toLowerCase() == 'quote'
              ? quote.updateDocumentNumberDateAndTime()
              : quote;

          // Update the quote
          final quoteData = ModelAdapter.quoteToDb(updatedQuote);
          
          // Handle resubmission
          if (isResubmission) {
            quoteData['status'] = 'pending';
            quoteData['resubmitted_at'] = DateTime.now().toIso8601String();
            quoteData['resubmission_count'] = (existingQuote.resubmissionCount) + 1;
            // Keep rejected_by_user_id so only that admin can approve/reject
            _logger.i('Quote resubmitted after rejection (count: ${quoteData['resubmission_count']})');
          }

          await _storageProvider.update(
            SupabaseConfig.quotesTable,
            quoteData,
            equalTo: {'id': quote.id},
          );

          // Delete existing items
          await _storageProvider.delete(
            SupabaseConfig.quoteItemsTable,
            equalTo: {'quote_id': quote.id},
          );

          // Insert new items in batch (much faster)
          if (updatedQuote.items.isNotEmpty) {
            final itemsData = updatedQuote.items
                .map(
                  (item) => ModelAdapter.quoteItemToDb(item, updatedQuote.id),
                )
                .toList();

            await _storageProvider.insertBatch(
              SupabaseConfig.quoteItemsTable,
              itemsData,
            );
            _logger.d(
              'Updated ${updatedQuote.items.length} quote items in batch',
            );
          }

          _logger.i(
            'Quote updated successfully with version: ${updatedQuote.docNumber}',
          );
        },
        description: 'Update quote with version transaction',
      );
    }, context: 'Updating quote with version');
  }

  // Delete a quote
  Future<void> deleteQuote(String id) async {
    return await ErrorHandler.handleAsync(() async {
      // Check permission
      await _permissionService.requirePermission(Permission.deleteQuote);

      await _initializeProvider();
      _logger.i('Deleting quote: $id');

      return await TransactionHelper.execute(
        operation: () async {
          // Delete all versions for this quote first
          await _versionService.deleteVersionsForQuote(id);
          _logger.d('Quote versions deleted for quote: $id');

          // Delete the quote items
          await _storageProvider.delete(
            SupabaseConfig.quoteItemsTable,
            equalTo: {'quote_id': id},
          );
          _logger.d('Quote items deleted for quote: $id');

          // Then delete the quote
          await _storageProvider.delete(
            SupabaseConfig.quotesTable,
            equalTo: {'id': id},
          );

          _logger.i('Quote deleted successfully: $id');
        },
        description: 'Delete quote transaction',
      );
    }, context: 'Deleting quote');
  }

  // Bulk delete quotes
  Future<Map<String, int>> bulkDeleteQuotes(List<String> ids) async {
    return await ErrorHandler.handleAsync(
      () async {
        // Check permission
        await _permissionService.requirePermission(Permission.deleteQuote);

        await _initializeProvider();
        _logger.i('Bulk deleting ${ids.length} quotes');

        int successCount = 0;
        int failCount = 0;

        for (final id in ids) {
          try {
            await TransactionHelper.execute(
              operation: () async {
                // Delete all versions for this quote first
                await _versionService.deleteVersionsForQuote(id);
                _logger.d('Quote versions deleted for quote: $id');

                // Delete the quote items
                await _storageProvider.delete(
                  SupabaseConfig.quoteItemsTable,
                  equalTo: {'quote_id': id},
                );
                _logger.d('Quote items deleted for quote: $id');

                // Then delete the quote
                await _storageProvider.delete(
                  SupabaseConfig.quotesTable,
                  equalTo: {'id': id},
                );

                _logger.d('Quote deleted successfully: $id');
              },
              description: 'Delete quote $id transaction',
            );
            successCount++;
          } catch (e) {
            _logger.e('Failed to delete quote $id', e);
            failCount++;
          }
        }

        _logger.i(
          'Bulk delete completed: $successCount succeeded, $failCount failed',
        );
        return {'success': successCount, 'failed': failCount};
      },
      context: 'Bulk deleting quotes',
      fallbackValue: {'success': 0, 'failed': ids.length},
    );
  }

  // Get quotes by user (optimized - uses database function to eliminate N+1 queries)
  Future<List<QuoteModel>> getQuotesByUser(String userName) async {
    return await ErrorHandler.handleAsync(
      () async {
        _logger.d('Fetching quotes for user: $userName (optimized)');
        final quotes = await _getQuotesWithItemsOptimized(
          createdByUserName: userName,
        );
        _logger.i('Found ${quotes.length} quotes for user: $userName');
        return quotes;
      },
      context: 'Fetching quotes by user',
      fallbackValue: [],
    );
  }

  // Get quotes by client (optimized - uses database function to eliminate N+1 queries)
  Future<List<QuoteModel>> getQuotesByClient(String clientName) async {
    return await ErrorHandler.handleAsync(
      () async {
        _logger.d('Fetching quotes for client: $clientName (optimized)');
        final quotes = await _getQuotesWithItemsOptimized(
          clientName: clientName,
        );
        _logger.i('Found ${quotes.length} quotes for client: $clientName');
        return quotes;
      },
      context: 'Fetching quotes by client',
      fallbackValue: [],
    );
  }

  // Convert quote to proforma invoice
  Future<QuoteModel> convertToProformaInvoice(QuoteModel quote) async {
    return await ErrorHandler.handleAsync(() async {
      _logger.i('Converting quote ${quote.docNumber} to proforma invoice');
      final proformaInvoice = quote.toProformaInvoice();
      final result = await createQuote(proformaInvoice);
      _logger.i('Proforma invoice created: ${result.docNumber}');
      return result;
    }, context: 'Converting quote to proforma invoice');
  }

  // Convert quote to deposit invoice (60% or 40%)
  Future<QuoteModel> convertToDepositInvoice(
    QuoteModel quote,
    int percentage, {
    String? parentDepositInvoiceDocNumber,
  }) async {
    return await ErrorHandler.handleAsync(() async {
      _logger.i(
        'Converting quote ${quote.docNumber} to $percentage% deposit invoice',
      );

      // CRITICAL: Reload the quote from database to ensure we have the latest saved data
      final reloadedQuote = await getQuoteById(quote.id);
      if (reloadedQuote == null) {
        throw Exception('Quote not found in database');
      }

      // CRITICAL: Reload client information from client database to ensure we have the latest client data
      final clientService = ClientService();
      QuoteModel quoteWithLatestClient = reloadedQuote;
      try {
        final allClients = await clientService.getAllClients();
        final matchingClient = allClients.firstWhere(
          (client) =>
              client.clientCode == reloadedQuote.custCode ||
              client.name.toLowerCase() ==
                  reloadedQuote.clientName.toLowerCase(),
          orElse: () => throw Exception('Client not found'),
        );

        // Update quote with latest client information
        quoteWithLatestClient = reloadedQuote.copyWith(
          clientVatNumber: matchingClient.vatNumber.isNotEmpty
              ? matchingClient.vatNumber
              : reloadedQuote.clientVatNumber,
          clientLocation: matchingClient.location.isNotEmpty
              ? matchingClient.location
              : reloadedQuote.clientLocation,
          clientContactFirstName: matchingClient.contactFirstName.isNotEmpty
              ? matchingClient.contactFirstName
              : reloadedQuote.clientContactFirstName,
          clientContactLastName: matchingClient.contactLastName.isNotEmpty
              ? matchingClient.contactLastName
              : reloadedQuote.clientContactLastName,
          clientContactPhone: matchingClient.contactPhone.isNotEmpty
              ? matchingClient.contactPhone
              : reloadedQuote.clientContactPhone,
          clientContactEmail: matchingClient.contactEmail.isNotEmpty
              ? matchingClient.contactEmail
              : reloadedQuote.clientContactEmail,
          // Also update client name and address if they've changed
          clientName: matchingClient.name.isNotEmpty
              ? matchingClient.name
              : reloadedQuote.clientName,
          clientAddress: matchingClient.address.isNotEmpty
              ? matchingClient.address
              : reloadedQuote.clientAddress,
          deliveryAddress: matchingClient.deliveryAddress.isNotEmpty
              ? matchingClient.deliveryAddress
              : reloadedQuote.deliveryAddress,
        );

        _logger.i(
          'Updated quote with latest client information from client database',
        );
      } catch (e) {
        _logger.w('Could not load client information, using quote data: $e');
        // Continue with reloaded quote data if client lookup fails
      }

      // Convert to deposit invoice with the latest data
      final depositInvoice = quoteWithLatestClient.toDepositInvoice(
        percentage,
        quoteWithLatestClient.docNumber,
        parentDepositInvoiceDocNumber: parentDepositInvoiceDocNumber,
      );
      final result = await createQuote(depositInvoice);
      _logger.i('$percentage% Deposit Invoice created: ${result.docNumber}');
      return result;
    }, context: 'Converting quote to deposit invoice');
  }

  // Convert quote to invoice
  Future<QuoteModel> convertToInvoice(QuoteModel quote) async {
    return await ErrorHandler.handleAsync(() async {
      _logger.i('Converting quote ${quote.docNumber} to invoice');

      // CRITICAL: Reload the quote from database to ensure we have the latest saved data
      final reloadedQuote = await getQuoteById(quote.id);
      if (reloadedQuote == null) {
        throw Exception('Quote not found in database');
      }

      // CRITICAL: Reload client information from client database to ensure we have the latest client data
      final clientService = ClientService();
      QuoteModel quoteWithLatestClient = reloadedQuote;
      try {
        final allClients = await clientService.getAllClients();
        final matchingClient = allClients.firstWhere(
          (client) =>
              client.clientCode == reloadedQuote.custCode ||
              client.name.toLowerCase() ==
                  reloadedQuote.clientName.toLowerCase(),
          orElse: () => throw Exception('Client not found'),
        );

        // Update quote with latest client information
        quoteWithLatestClient = reloadedQuote.copyWith(
          clientVatNumber: matchingClient.vatNumber.isNotEmpty
              ? matchingClient.vatNumber
              : reloadedQuote.clientVatNumber,
          clientLocation: matchingClient.location.isNotEmpty
              ? matchingClient.location
              : reloadedQuote.clientLocation,
          clientContactFirstName: matchingClient.contactFirstName.isNotEmpty
              ? matchingClient.contactFirstName
              : reloadedQuote.clientContactFirstName,
          clientContactLastName: matchingClient.contactLastName.isNotEmpty
              ? matchingClient.contactLastName
              : reloadedQuote.clientContactLastName,
          clientContactPhone: matchingClient.contactPhone.isNotEmpty
              ? matchingClient.contactPhone
              : reloadedQuote.clientContactPhone,
          clientContactEmail: matchingClient.contactEmail.isNotEmpty
              ? matchingClient.contactEmail
              : reloadedQuote.clientContactEmail,
          // Also update client name and address if they've changed
          clientName: matchingClient.name.isNotEmpty
              ? matchingClient.name
              : reloadedQuote.clientName,
          clientAddress: matchingClient.address.isNotEmpty
              ? matchingClient.address
              : reloadedQuote.clientAddress,
          deliveryAddress: matchingClient.deliveryAddress.isNotEmpty
              ? matchingClient.deliveryAddress
              : reloadedQuote.deliveryAddress,
        );

        _logger.i(
          'Updated quote with latest client information from client database',
        );
      } catch (e) {
        _logger.w('Could not load client information, using quote data: $e');
        // Continue with reloaded quote data if client lookup fails
      }

      // Convert to invoice with the latest data
      final invoice = quoteWithLatestClient.toInvoice();
      final result = await createQuote(invoice);
      _logger.i('Invoice created: ${result.docNumber}');
      return result;
    }, context: 'Converting quote to invoice');
  }

  // Approve a quote
  Future<QuoteModel> approveQuote(String quoteId, {String? reason}) async {
    return await ErrorHandler.handleAsync(() async {
      // Check permission
      await _permissionService.requirePermission(Permission.approveQuote);

      await _initializeProvider();
      _logger.i('Approving quote: $quoteId');

      // Get current user
      final authService = AuthService();
      final currentUser = await authService.getCurrentUser();
      if (currentUser == null) {
        throw Exception('User not authenticated');
      }

      // Get the quote
      final quote = await getQuoteById(quoteId);
      if (quote == null) {
        throw Exception('Quote not found: $quoteId');
      }

      // Only quotes can be approved/rejected, not invoices
      if (quote.documentType.toLowerCase() != 'quote') {
        throw Exception('Only quotes can be approved. This is a ${quote.documentType}');
      }

      // Check if this is a resubmission - only original rejecter can approve/reject
      if (quote.rejectedByUserId != null && quote.rejectedByUserId != currentUser.id) {
        throw Exception('Only the admin who rejected this quote can approve it after resubmission');
      }

      // Check if user is an approver
      final isApprover = await _workflowService.isUserApprover(currentUser.id);
      if (!isApprover) {
        throw Exception('Only designated approvers can approve quotes');
      }

      final now = DateTime.now();

      // Update quote status to approved
      await _storageProvider.update(
        SupabaseConfig.quotesTable,
        {
          'status': 'approved',
          'approved_by_user_id': currentUser.id,
          'approved_at': now.toIso8601String(),
          'rejected_by_user_id': null, // Clear rejection info
          'rejection_reason': null,
          'rejected_at': null,
          'updated_at': now.toIso8601String(),
        },
        equalTo: {'id': quoteId},
      );

      _logger.i('Quote approved: ${quote.docNumber} by ${currentUser.id}');

      // Send notification to quote creator
      if (quote.createdByUserId != null) {
        Future.microtask(() async {
          try {
            await _notificationService.createNotification(
              userId: quote.createdByUserId!,
              title: 'Quote Approved',
              message: 'Your quote ${quote.docNumber} has been approved. You can now download and send it to the client.',
              type: 'quote_approved',
              relatedId: quoteId,
            );
          } catch (e) {
            _logger.w('Failed to send approval notification: $e');
          }
        });
      }

      // Reload and return updated quote
      final updatedQuote = await getQuoteById(quoteId);
      if (updatedQuote == null) {
        throw Exception('Failed to reload approved quote');
      }

      return updatedQuote;
    }, context: 'Approving quote');
  }

  // Reject a quote
  Future<QuoteModel> rejectQuote(String quoteId, {required String reason}) async {
    return await ErrorHandler.handleAsync(() async {
      // Check permission
      await _permissionService.requirePermission(Permission.rejectQuote);

      if (reason.isEmpty || reason.trim().isEmpty) {
        throw Exception('Rejection reason is required');
      }

      await _initializeProvider();
      _logger.i('Rejecting quote: $quoteId');

      // Get current user
      final authService = AuthService();
      final currentUser = await authService.getCurrentUser();
      if (currentUser == null) {
        throw Exception('User not authenticated');
      }

      // Get the quote
      final quote = await getQuoteById(quoteId);
      if (quote == null) {
        throw Exception('Quote not found: $quoteId');
      }

      // Only quotes can be approved/rejected, not invoices
      if (quote.documentType.toLowerCase() != 'quote') {
        throw Exception('Only quotes can be rejected. This is a ${quote.documentType}');
      }

      // Check if this is a resubmission - only original rejecter can approve/reject
      if (quote.rejectedByUserId != null && quote.rejectedByUserId != currentUser.id) {
        throw Exception('Only the admin who rejected this quote can reject it again after resubmission');
      }

      // Check if user is an approver
      final isApprover = await _workflowService.isUserApprover(currentUser.id);
      if (!isApprover) {
        throw Exception('Only designated approvers can reject quotes');
      }

      final now = DateTime.now();

      // Update quote status to rejected
      await _storageProvider.update(
        SupabaseConfig.quotesTable,
        {
          'status': 'rejected',
          'rejected_by_user_id': currentUser.id,
          'rejection_reason': reason.trim(),
          'rejected_at': now.toIso8601String(),
          'approved_by_user_id': null, // Clear approval info
          'approved_at': null,
          'updated_at': now.toIso8601String(),
        },
        equalTo: {'id': quoteId},
      );

      _logger.i('Quote rejected: ${quote.docNumber} by ${currentUser.id}');

      // Send notification to quote creator with rejection reason
      if (quote.createdByUserId != null) {
        Future.microtask(() async {
          try {
            await _notificationService.createNotification(
              userId: quote.createdByUserId!,
              title: 'Quote Rejected',
              message: 'Your quote ${quote.docNumber} has been rejected. Reason: $reason. Please edit and resubmit.',
              type: 'quote_rejected',
              relatedId: quoteId,
            );
          } catch (e) {
            _logger.w('Failed to send rejection notification: $e');
          }
        });
      }

      // Reload and return updated quote
      final updatedQuote = await getQuoteById(quoteId);
      if (updatedQuote == null) {
        throw Exception('Failed to reload rejected quote');
      }

      return updatedQuote;
    }, context: 'Rejecting quote');
  }

  // Get quote items for a specific quote
  Future<List<dynamic>> getQuoteItems(String quoteId) async {
    return await ErrorHandler.handleAsync(
      () async {
        await _initializeProvider();
        _logger.d('Fetching quote items for quote: $quoteId');

        final response = await _storageProvider.select(
          SupabaseConfig.quoteItemsTable,
          equalTo: {'quote_id': quoteId},
        );

        _logger.i('Found ${response.length} items for quote: $quoteId');
        return response;
      },
      context: 'Fetching quote items',
      fallbackValue: [],
    );
  }
}

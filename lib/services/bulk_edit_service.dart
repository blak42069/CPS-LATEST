import '../utils/error_handler.dart';
import '../utils/logger.dart';
import '../utils/supabase_config.dart';
import '../utils/model_adapter.dart';
import 'storage/storage_provider.dart';
import 'storage/storage_provider_factory.dart';

/// Service for bulk editing items and clients
class BulkEditService {
  static final BulkEditService _instance = BulkEditService._internal();
  factory BulkEditService() => _instance;
  BulkEditService._internal();

  static final Logger _logger = Logger.getLogger('BulkEditService');
  late StorageProvider _storageProvider;
  final StorageProviderFactory _factory = StorageProviderFactory();
  bool _initialized = false;

  Future<void> _initializeProvider() async {
    if (!_initialized) {
      _storageProvider = await _factory.getCurrentProvider();
      await _storageProvider.initialize();
      _initialized = true;
    }
  }

  /// Bulk edit items
  /// Updates specified fields for multiple items at once
  Future<Map<String, int>> bulkEditItems({
    required List<String> itemIds,
    String? categoryName,
    String? subcategoryName,
    String? supplierName,
    double? priceAdjustment, // Add/subtract from current price
    double? priceMultiplier, // Multiply current price by this
    double? newPrice, // Set all to same price
    bool? isActive,
    bool? inStockWithSupplier, // Set in stock with supplier status
  }) async {
    return await ErrorHandler.handleAsync(() async {
      int successCount = 0;
      int failCount = 0;

      await _initializeProvider();

      for (final itemId in itemIds) {
        try {
          // Get current item
          final response = await _storageProvider.selectSingle(
            SupabaseConfig.itemsTable,
            equalTo: {'id': itemId},
          );

          if (response == null) {
            failCount++;
            _logger.w('Item not found: $itemId');
            continue;
          }

          final item = ModelAdapter.dbToItem(response);

          // Build update map
          final Map<String, dynamic> updates = {
            'updated_at': DateTime.now().toIso8601String(),
          };

          if (categoryName != null) {
            updates['category_name'] = categoryName;
          }

          if (subcategoryName != null) {
            updates['subcategory_name'] = subcategoryName;
          }

          if (supplierName != null) {
            updates['supplier_name'] = supplierName;
          }

          // Handle price updates
          if (newPrice != null) {
            updates['unit_price'] = newPrice;
          } else if (priceAdjustment != null) {
            updates['unit_price'] = item.unitPrice + priceAdjustment;
          } else if (priceMultiplier != null) {
            updates['unit_price'] = item.unitPrice * priceMultiplier;
          }

          if (isActive != null) {
            updates['is_active'] = isActive;
          }

          if (inStockWithSupplier != null) {
            updates['in_stock_with_supplier'] = inStockWithSupplier;
          }

          // Update item
          await _storageProvider.update(
            SupabaseConfig.itemsTable,
            updates,
            equalTo: {'id': itemId},
          );

          successCount++;
        } catch (e) {
          failCount++;
          _logger.e('Failed to update item $itemId: $e');
        }
      }

      return {
        'success': successCount,
        'failed': failCount,
        'total': itemIds.length,
      };
    }, context: 'BulkEditService.bulkEditItems');
  }

  /// Bulk edit clients
  /// Updates specified fields for multiple clients at once
  Future<Map<String, int>> bulkEditClients({
    required List<String> clientIds,
    String? contactPerson,
    String? email,
    String? phone,
    String? address,
    String? city,
    String? province,
    String? postalCode,
    bool? isActive,
    double? creditLimit,
    bool? creditLimitEnabled,
  }) async {
    return await ErrorHandler.handleAsync(() async {
      int successCount = 0;
      int failCount = 0;

      await _initializeProvider();

      for (final clientId in clientIds) {
        try {
          // Build update map
          final Map<String, dynamic> updates = {
            'updated_at': DateTime.now().toIso8601String(),
          };

          if (contactPerson != null) {
            updates['contact_person'] = contactPerson;
          }

          if (email != null) {
            updates['email'] = email;
          }

          if (phone != null) {
            updates['phone'] = phone;
          }

          if (address != null) {
            updates['address'] = address;
          }

          if (city != null) {
            updates['city'] = city;
          }

          if (province != null) {
            updates['province'] = province;
          }

          if (postalCode != null) {
            updates['postal_code'] = postalCode;
          }

          if (isActive != null) {
            updates['is_active'] = isActive;
          }

          if (creditLimit != null) {
            updates['credit_limit'] = creditLimit;
          }

          if (creditLimitEnabled != null) {
            updates['credit_limit_enabled'] = creditLimitEnabled;
          }

          // Update client
          await _storageProvider.update(
            SupabaseConfig.clientsTable,
            updates,
            equalTo: {'id': clientId},
          );

          successCount++;
        } catch (e) {
          failCount++;
          _logger.e('Failed to update client $clientId: $e');
        }
      }

      return {
        'success': successCount,
        'failed': failCount,
        'total': clientIds.length,
      };
    }, context: 'BulkEditService.bulkEditClients');
  }

  /// Validate bulk edit before applying
  Future<Map<String, dynamic>> validateBulkEdit({
    required List<String> entityIds,
    required String entityType, // 'item' or 'client'
    required Map<String, dynamic> updates,
  }) async {
    return await ErrorHandler.handleAsync(() async {
      final List<String> warnings = [];
      final List<String> errors = [];

      await _initializeProvider();

      // Check if entities exist
      final table = entityType == 'item'
          ? SupabaseConfig.itemsTable
          : SupabaseConfig.clientsTable;
      for (final id in entityIds) {
        final response = await _storageProvider.selectSingle(
          table,
          equalTo: {'id': id},
        );

        if (response == null) {
          errors.add('$entityType with ID $id not found');
        }
      }

      // Validate price updates for items
      if (entityType == 'item') {
        if (updates.containsKey('unit_price')) {
          final price = (updates['unit_price'] as num?)?.toDouble();
          if (price != null && price < 0) {
            errors.add('Price cannot be negative');
          }
        }

        if (updates.containsKey('priceMultiplier')) {
          final multiplier = (updates['priceMultiplier'] as num?)?.toDouble();
          if (multiplier != null && multiplier <= 0) {
            errors.add('Price multiplier must be greater than 0');
          }
          if (multiplier != null && multiplier > 10) {
            warnings.add(
              'Price multiplier is very high (${multiplier}x). This will significantly increase prices.',
            );
          }
        }
      }

      // Validate credit limit for clients
      if (entityType == 'client') {
        if (updates.containsKey('credit_limit')) {
          final limit = (updates['credit_limit'] as num?)?.toDouble();
          if (limit != null && limit < 0) {
            errors.add('Credit limit cannot be negative');
          }
        }
      }

      return {
        'valid': errors.isEmpty,
        'warnings': warnings,
        'errors': errors,
        'entity_count': entityIds.length,
        'update_count': updates.length,
      };
    }, context: 'BulkEditService.validateBulkEdit');
  }

  /// Preview bulk edit changes
  Future<List<Map<String, dynamic>>> previewBulkEdit({
    required List<String> itemIds,
    double? priceAdjustment,
    double? priceMultiplier,
    double? newPrice,
  }) async {
    return await ErrorHandler.handleAsync(() async {
      final List<Map<String, dynamic>> preview = [];

      await _initializeProvider();

      for (final itemId in itemIds) {
        final response = await _storageProvider.selectSingle(
          SupabaseConfig.itemsTable,
          equalTo: {'id': itemId},
        );

        if (response == null) {
          continue;
        }

        final currentPrice = (response['unit_price'] as num).toDouble();
        double newPriceValue = currentPrice;

        if (newPrice != null) {
          newPriceValue = newPrice;
        } else if (priceAdjustment != null) {
          newPriceValue = currentPrice + priceAdjustment;
        } else if (priceMultiplier != null) {
          newPriceValue = currentPrice * priceMultiplier;
        }

        preview.add({
          'id': itemId,
          'description': response['description'] as String,
          'current_price': currentPrice,
          'new_price': newPriceValue,
          'change': newPriceValue - currentPrice,
          'percentage_change': currentPrice > 0
              ? ((newPriceValue - currentPrice) / currentPrice) * 100
              : 0,
        });
      }

      return preview;
    }, context: 'BulkEditService.previewBulkEdit');
  }
}

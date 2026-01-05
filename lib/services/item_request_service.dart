import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/item_model.dart';
import '../utils/error_handler.dart';
import '../utils/logger.dart';
import 'storage/storage_provider.dart';
import 'storage/storage_provider_factory.dart';
import 'auth_service.dart';
import 'item_service.dart';
import 'package:uuid/uuid.dart';

class ItemRequestService {
  late StorageProvider _storageProvider;
  final StorageProviderFactory _factory = StorageProviderFactory();
  static final Logger _logger = Logger.getLogger('ItemRequestService');
  bool _initialized = false;
  final AuthService _authService = AuthService();
  final ItemService _itemService = ItemService();

  // Initialize the storage provider
  Future<void> _initializeProvider() async {
    if (!_initialized) {
      _storageProvider = await _factory.getCurrentProvider();
      await _storageProvider.initialize();
      _initialized = true;
    }
  }

  /// Get all item requests from notifications
  Future<List<Map<String, dynamic>>> getAllItemRequests() async {
    return await ErrorHandler.handleAsync(() async {
      await _initializeProvider();
      _logger.d('Fetching all item requests');

      final currentUser = await _authService.getCurrentUser();
      if (currentUser == null || !currentUser.isAdmin) {
        throw Exception('Only administrators can view item requests');
      }

      // Get all notifications of type 'item_request'
      final supabase = Supabase.instance.client;
      final response = await supabase
          .from('notifications')
          .select('*')
          .eq('type', 'item_request')
          .order('created_at', ascending: false);

      final requests = <Map<String, dynamic>>[];
      final notificationsList = response as List? ?? [];
      for (final notif in notificationsList) {
        final notifData = notif as Map<String, dynamic>;
        // Parse item data from notification message or related_id
        // For now, we'll extract from message, but ideally this should be in a table
        try {
          final parsedItemData = _parseItemDataFromNotification(notifData);
          if (parsedItemData != null) {
            requests.add({
              'notification_id': notifData['id'],
              'item_data': parsedItemData,
              'requester_name': _extractRequesterName(notifData['message'] as String? ?? ''),
              'created_at': notifData['created_at'],
              'is_read': notifData['is_read'] ?? false,
            });
          }
        } catch (e) {
          _logger.w('Error parsing item request from notification: $e');
        }
      }

      _logger.i('Fetched ${requests.length} item requests');
      return requests;
    }, context: 'Fetching item requests');
  }

  /// Parse item data from notification
  Map<String, dynamic>? _parseItemDataFromNotification(Map<String, dynamic> notification) {
    try {
      final message = notification['message'] as String? ?? '';
      final relatedId = notification['related_id'] as String?;
      
      // Try to extract item data from message
      // Format: "Supplier Code: XXX\nSupplier Name: XXX\n..."
      final lines = message.split('\n');
      
      String? supplierCode;
      String? supplierName;
      String? description;
      double? unitPrice;
      String? modelNumber;
      String? manufacturerUrl;
      bool inStockWithUs = false;
      bool inStockWithSupplier = false;
      
      for (final line in lines) {
        if (line.startsWith('Supplier Code:')) {
          supplierCode = line.replaceFirst('Supplier Code:', '').trim();
        } else if (line.startsWith('Supplier Name:')) {
          supplierName = line.replaceFirst('Supplier Name:', '').trim();
        } else if (line.startsWith('Description:')) {
          description = line.replaceFirst('Description:', '').trim();
        } else if (line.startsWith('Unit Price:')) {
          final priceStr = line.replaceFirst('Unit Price:', '').replaceAll('R', '').trim();
          unitPrice = double.tryParse(priceStr);
        } else if (line.startsWith('Model Number:')) {
          modelNumber = line.replaceFirst('Model Number:', '').trim();
        } else if (line.startsWith('Manufacturer URL:')) {
          manufacturerUrl = line.replaceFirst('Manufacturer URL:', '').trim();
        } else if (line.startsWith('Stock Status:')) {
          final status = line.replaceFirst('Stock Status:', '').trim();
          inStockWithUs = status.contains('In Stock With Us');
          inStockWithSupplier = status.contains('In Stock With Supplier');
        }
      }
      
      if (supplierCode != null && supplierName != null && description != null && unitPrice != null) {
        return {
          'id': relatedId ?? '',
          'supplier_code': supplierCode,
          'supplier_name': supplierName,
          'description': description,
          'unit_price': unitPrice,
          'model_number': modelNumber,
          'manufacturer_url': manufacturerUrl,
          'in_stock_with_us': inStockWithUs,
          'in_stock_with_supplier': inStockWithSupplier,
        };
      }
    } catch (e) {
      _logger.e('Error parsing item data: $e');
    }
    return null;
  }

  String _extractRequesterName(String message) {
    try {
      final match = RegExp(r'^([^ ]+ [^ ]+) has requested').firstMatch(message);
      if (match != null) {
        return match.group(1) ?? 'Unknown';
      }
    } catch (e) {
      // Ignore
    }
    return 'Unknown';
  }

  /// Approve an item request
  Future<ItemModel> approveItemRequest(String notificationId, Map<String, dynamic> itemData) async {
    return await ErrorHandler.handleAsync(() async {
      await _initializeProvider();
      _logger.i('Approving item request: $notificationId');

      final currentUser = await _authService.getCurrentUser();
      if (currentUser == null || !currentUser.isAdmin) {
        throw Exception('Only administrators can approve item requests');
      }

      // Create ItemModel from item data
      final item = ItemModel(
        id: itemData['id'] as String? ?? const Uuid().v4(),
        supplierCode: itemData['supplier_code'] as String,
        supplierName: itemData['supplier_name'] as String,
        description: itemData['description'] as String,
        unitPrice: (itemData['unit_price'] as num).toDouble(),
        addedByUserName: currentUser.fullName,
        addedByUserPin: currentUser.pin,
        modelNumber: itemData['model_number'] as String?,
        manufacturerUrl: itemData['manufacturer_url'] as String?,
        inStockWithUs: itemData['in_stock_with_us'] as bool? ?? false,
        inStockWithSupplier: itemData['in_stock_with_supplier'] as bool? ?? false,
      );

      // Add item to database
      final addedItem = await _itemService.addItem(item);

      // Mark notification as read and delete it
      try {
        final supabase = Supabase.instance.client;
        await supabase
            .from('notifications')
            .update({'is_read': true})
            .eq('id', notificationId);
        
        // Delete the notification
        await supabase
            .from('notifications')
            .delete()
            .eq('id', notificationId);
      } catch (e) {
        _logger.w('Warning: Failed to update notification: $e');
        // Don't rethrow - notification update failure shouldn't block approval
      }

      _logger.i('Item request approved successfully: ${item.description}');
      return addedItem;
    }, context: 'Approving item request');
  }

  /// Reject an item request
  Future<void> rejectItemRequest(String notificationId) async {
    return await ErrorHandler.handleAsync(() async {
      await _initializeProvider();
      _logger.i('Rejecting item request: $notificationId');

      final currentUser = await _authService.getCurrentUser();
      if (currentUser == null || !currentUser.isAdmin) {
        throw Exception('Only administrators can reject item requests');
      }

      // Mark notification as read and delete it
      try {
        final supabase = Supabase.instance.client;
        await supabase
            .from('notifications')
            .update({'is_read': true})
            .eq('id', notificationId);
        
        // Delete the notification
        await supabase
            .from('notifications')
            .delete()
            .eq('id', notificationId);
      } catch (e) {
        _logger.w('Warning: Failed to update notification: $e');
        // Don't rethrow - notification update failure shouldn't block rejection
      }

      _logger.i('Item request rejected: $notificationId');
    }, context: 'Rejecting item request');
  }
}


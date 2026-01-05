import '../models/item_model.dart';
import '../models/permission_model_v2.dart';
import '../utils/supabase_config.dart';
import '../utils/model_adapter.dart';
import '../utils/error_handler.dart';
import '../utils/logger.dart';
import '../utils/db_setup.dart';
import 'storage/storage_provider.dart';
import 'storage/storage_provider_factory.dart';
import 'permission_service.dart';
import 'cache_service.dart';

class ItemService {
  late StorageProvider _storageProvider;
  final StorageProviderFactory _factory = StorageProviderFactory();
  final PermissionService _permissionService = PermissionService();
  final CacheService _cache = CacheService();
  static final Logger _logger = Logger.getLogger('ItemService');
  bool _initialized = false;

  // Initialize the storage provider
  Future<void> _initializeProvider() async {
    if (!_initialized) {
      _storageProvider = await _factory.getCurrentProvider();
      await _storageProvider.initialize();
      _initialized = true;
    }
  }

  // Add a new item
  Future<ItemModel> addItem(ItemModel item) async {
    return await ErrorHandler.handleAsync(() async {
      // Check permission
      await _permissionService.requirePermission(Permission.createItem);

      await _initializeProvider();
      _logger.i('Adding new item: ${item.description}');

      // Check if supplier code already exists
      final existingItem = await getItemBySupplierCode(item.supplierCode);
      if (existingItem != null) {
        throw Exception(
          'A product with supplier code "${item.supplierCode}" already exists. '
          'Supplier codes must be unique.',
        );
      }

      final response = await _storageProvider.insert(
        SupabaseConfig.itemsTable,
        ModelAdapter.itemToDb(item),
      );

      final newItem = ModelAdapter.dbToItem(response);

      // Invalidate cache
      _cache.invalidateAllItems();

      _logger.i('Item added successfully: ${item.description}');
      return newItem;
    }, context: 'Adding item');
  }

  // Get all items (with caching)
  // For backward compatibility, this returns all items without pagination
  Future<List<ItemModel>> getAllItems() async {
    return await ErrorHandler.handleAsync(() async {
      // Check cache first
      final cached = _cache.get<List<ItemModel>>(CacheService.allItemsKey);
      if (cached != null) {
        _logger.d('Returning ${cached.length} items from cache');
        return cached;
      }

      await _initializeProvider();
      _logger.d('Fetching all items from database');

      final response = await _storageProvider.select(SupabaseConfig.itemsTable);

      final items = response
          .map<ItemModel>((data) => ModelAdapter.dbToItem(data))
          .toList();

      // Cache the result for 1 hour
      _cache.set(CacheService.allItemsKey, items, ttl: CacheService.defaultTTL);

      _logger.i('Fetched ${items.length} items from database');
      return items;
    }, context: 'Fetching items');
  }

  // Get items with pagination (with caching per page)
  Future<List<ItemModel>> getItemsPaginated({
    int limit = 50,
    int offset = 0,
  }) async {
    return await ErrorHandler.handleAsync(() async {
      // Create cache key for this page
      final cacheKey = '${CacheService.allItemsKey}_page_${offset}_$limit';
      final cached = _cache.get<List<ItemModel>>(cacheKey);
      if (cached != null) {
        _logger.d('Returning ${cached.length} items from cache (page)');
        return cached;
      }

      await _initializeProvider();
      _logger.d(
        'Fetching items with pagination (limit: $limit, offset: $offset)',
      );

      final response = await _storageProvider.select(
        SupabaseConfig.itemsTable,
        limit: limit,
        offset: offset,
      );

      final items = response
          .map<ItemModel>((data) => ModelAdapter.dbToItem(data))
          .toList();

      // Cache the result for 5 minutes (shorter TTL for paginated data)
      _cache.set(cacheKey, items, ttl: CacheService.shortTTL);

      _logger.i('Fetched ${items.length} items (paginated)');
      return items;
    }, context: 'Fetching items (paginated)');
  }

  // Get item by ID (with caching)
  Future<ItemModel?> getItemById(String id) async {
    return await ErrorHandler.handleAsync(() async {
      // Check cache first
      final cacheKey = CacheService.getItemKey(id);
      final cached = _cache.get<ItemModel>(cacheKey);
      if (cached != null) {
        _logger.d('Returning item from cache: $id');
        return cached;
      }

      await _initializeProvider();
      _logger.d('Fetching item by ID from database: $id');

      final response = await _storageProvider.selectSingle(
        SupabaseConfig.itemsTable,
        equalTo: {'id': id},
      );

      if (response == null) {
        _logger.w('Item not found: $id');
        return null;
      }

      final item = ModelAdapter.dbToItem(response);

      // Cache the result for 1 hour
      _cache.set(cacheKey, item, ttl: CacheService.defaultTTL);

      _logger.d('Item found: $id');
      return item;
    }, context: 'Fetching item by ID');
  }

  // Update an item
  Future<void> updateItem(ItemModel item) async {
    return await ErrorHandler.handleAsync(() async {
      // Check permission
      await _permissionService.requirePermission(Permission.editItem);

      await _initializeProvider();
      _logger.i('Updating item: ${item.description}');

      // Check if supplier code already exists for a different item
      final existingItem = await getItemBySupplierCode(item.supplierCode);
      if (existingItem != null && existingItem.id != item.id) {
        throw Exception(
          'A product with supplier code "${item.supplierCode}" already exists. '
          'Supplier codes must be unique.',
        );
      }

      // Convert the item to a database map
      final dbMap = ModelAdapter.itemToDb(item);

      // Update the item in the database
      await _storageProvider.update(
        SupabaseConfig.itemsTable,
        dbMap,
        equalTo: {'id': item.id},
      );

      // Invalidate cache
      _cache.invalidateItem(item.id);

      _logger.i('Item updated successfully: ${item.description}');
    }, context: 'Updating item');
  }

  // Delete an item (admin only)
  Future<void> deleteItem(String id) async {
    return await ErrorHandler.handleAsync(() async {
      // Check permission
      await _permissionService.requirePermission(Permission.deleteItem);

      await _initializeProvider();
      _logger.i('Deleting item: $id');

      await _storageProvider.delete(
        SupabaseConfig.itemsTable,
        equalTo: {'id': id},
      );

      // Invalidate cache
      _cache.invalidateItem(id);

      _logger.i('Item deleted successfully: $id');
    }, context: 'Deleting item');
  }

  // Check if a supplier code already exists (exact match, case-insensitive)
  Future<ItemModel?> getItemBySupplierCode(String supplierCode) async {
    return await ErrorHandler.handleAsync(() async {
      await _initializeProvider();
      _logger.d('Checking if supplier code exists: $supplierCode');

      final response = await _storageProvider.select(
        SupabaseConfig.itemsTable,
      );

      final items = response
          .map<ItemModel>((data) => ModelAdapter.dbToItem(data))
          .toList();

      try {
        final existingItem = items.firstWhere(
          (item) => item.supplierCode.toLowerCase().trim() ==
              supplierCode.toLowerCase().trim(),
        );
        _logger.d('Supplier code found: $supplierCode');
        return existingItem;
      } catch (e) {
        // firstWhere throws if no element found
        _logger.d('Supplier code not found: $supplierCode');
        return null;
      }
    }, context: 'Checking supplier code');
  }

  // Search items by supplier code
  Future<List<ItemModel>> searchItemsBySupplierCode(String code) async {
    return await ErrorHandler.handleAsync(() async {
      await _initializeProvider();
      _logger.d('Searching items by supplier code: $code');

      // Note: Local storage doesn't support ilike, so we'll implement a more basic search
      final allItems = await getAllItems();

      final results = allItems
          .where(
            (item) =>
                item.supplierCode.toLowerCase().contains(code.toLowerCase()),
          )
          .toList();

      _logger.i('Found ${results.length} items matching supplier code: $code');
      return results;
    }, context: 'Searching items by supplier code');
  }

  // Search items by description
  Future<List<ItemModel>> searchItemsByDescription(String description) async {
    return await ErrorHandler.handleAsync(() async {
      await _initializeProvider();
      _logger.d('Searching items by description: $description');

      // Note: Local storage doesn't support ilike, so we'll implement a more basic search
      final allItems = await getAllItems();

      final results = allItems
          .where(
            (item) => item.description.toLowerCase().contains(
              description.toLowerCase(),
            ),
          )
          .toList();

      _logger.i(
        'Found ${results.length} items matching description: $description',
      );
      return results;
    }, context: 'Searching items by description');
  }

  // Archive an image from an item
  Future<void> archiveItemImage(ItemModel item, int imageIndex) async {
    return await ErrorHandler.handleAsync(() async {
      await _initializeProvider();
      _logger.i('Archiving image for item: ${item.description}');

      // Get the image URL to archive
      final imageUrl = item.images![imageIndex];

      // Create a new list without the selected image
      List<String> updatedImages = List.from(item.images!);
      updatedImages.removeAt(imageIndex);

      // Check if the archived_images column exists in the database
      if (DbSetup.hasArchivedImagesColumn()) {
        // Create a new list with archived images
        List<String> updatedArchivedImages = [];
        if (item.archivedImages != null) {
          updatedArchivedImages = List.from(item.archivedImages!);
        }
        updatedArchivedImages.add(imageUrl);

        // Create the updated item with archived images
        final updatedItem = item.copyWith(
          images: updatedImages,
          archivedImages: updatedArchivedImages,
        );

        // Update the item in the database
        await updateItem(updatedItem);
        _logger.i('Image archived successfully for item: ${item.description}');
      } else {
        // If the archived_images column doesn't exist, just remove the image
        // without archiving it (since we can't store it)
        final updatedItem = item.copyWith(images: updatedImages);

        // Update the item in the database
        await updateItem(updatedItem);
        _logger.w(
          'Archived images column not available, image removed without archiving',
        );
      }
    }, context: 'Archiving item image');
  }

  // Delete an image from an item
  Future<void> deleteItemImage(ItemModel item, int imageIndex) async {
    return await ErrorHandler.handleAsync(() async {
      await _initializeProvider();
      _logger.i('Deleting image for item: ${item.description}');

      // Create a new list without the selected image
      List<String> updatedImages = List.from(item.images!);
      updatedImages.removeAt(imageIndex);

      // Create the updated item
      final updatedItem = item.copyWith(images: updatedImages);

      // Update the item in the database
      await updateItem(updatedItem);
      _logger.i('Image deleted successfully for item: ${item.description}');
    }, context: 'Deleting item image');
  }
}

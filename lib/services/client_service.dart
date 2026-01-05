import '../models/client_model.dart';
import '../models/permission_model_v2.dart';
import '../utils/supabase_config.dart';
import '../utils/model_adapter.dart';
import '../utils/error_handler.dart';
import '../utils/logger.dart';
import 'storage/storage_provider.dart';
import 'storage/storage_provider_factory.dart';
import 'permission_service.dart';
import 'cache_service.dart';
import 'edge_function_service.dart';
import 'auth_service.dart';

class ClientService {
  late StorageProvider _storageProvider;
  final StorageProviderFactory _factory = StorageProviderFactory();
  final PermissionService _permissionService = PermissionService();
  final CacheService _cache = CacheService();
  static final Logger _logger = Logger.getLogger('ClientService');
  bool _initialized = false;

  // Initialize the storage provider
  Future<void> _initializeProvider() async {
    if (!_initialized) {
      _storageProvider = await _factory.getCurrentProvider();
      await _storageProvider.initialize();
      _initialized = true;
    }
  }

  // Add a new client
  Future<ClientModel> addClient(ClientModel client) async {
    return await ErrorHandler.handleAsync(() async {
      // Check permission
      await _permissionService.requirePermission(Permission.createClient);

      await _initializeProvider();
      _logger.i('Adding new client: ${client.name}');

      // Generate client code if not already set
      String clientCode = client.clientCode;
      if (clientCode.isEmpty) {
        clientCode = await _generateClientCode();
        _logger.d('Generated client code: $clientCode');
      }

      // Create client with generated code
      final clientWithCode = client.copyWith(clientCode: clientCode);

      final response = await _storageProvider.insert(
        SupabaseConfig.clientsTable,
        ModelAdapter.clientToDb(clientWithCode),
      );

      final newClient = ModelAdapter.dbToClient(response);

      // Invalidate cache
      _cache.invalidateAllClients();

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
              'target_client_id': newClient.id,
              'action': 'CLIENT_CREATED',
            },
          );
        }
      } catch (e) {
        // Log but don't fail client creation if notification fails
        _logger.w(
          'Failed to send workflow notification for client creation: $e',
        );
      }

      _logger.i(
        'Client added successfully: ${client.name} with code: $clientCode',
      );
      return newClient;
    }, context: 'Adding client');
  }

  // Generate a new client code using PostgreSQL function
  Future<String> _generateClientCode() async {
    return await ErrorHandler.handleAsync(() async {
      await _initializeProvider();

      _logger.d('Generating new client code');

      // Call the PostgreSQL function to get the next client code atomically
      final response = await _storageProvider.rpc(
        SupabaseConfig.getNextClientCodeFunction,
        {},
      );

      final clientCode = response as String;

      _logger.i('Generated client code: $clientCode');

      return clientCode;
    }, context: 'Generating client code');
  }

  // Get all clients (with caching)
  // For backward compatibility, this returns all clients without pagination
  Future<List<ClientModel>> getAllClients() async {
    return await ErrorHandler.handleAsync(() async {
      // Check cache first
      final cached = _cache.get<List<ClientModel>>(CacheService.allClientsKey);
      if (cached != null) {
        _logger.d('Returning ${cached.length} clients from cache');
        return cached;
      }

      await _initializeProvider();
      _logger.d('Fetching all clients from database');

      final response = await _storageProvider.select(
        SupabaseConfig.clientsTable,
        orderBy: 'client_code',
        descending: false,
      );

      final clients = response
          .map<ClientModel>((data) => ModelAdapter.dbToClient(data))
          .toList();

      // Cache the result for 1 hour
      _cache.set(
        CacheService.allClientsKey,
        clients,
        ttl: CacheService.defaultTTL,
      );

      _logger.i('Fetched ${clients.length} clients from database');
      return clients;
    }, context: 'Fetching clients');
  }

  // Get clients with pagination (with caching per page)
  Future<List<ClientModel>> getClientsPaginated({
    int limit = 50,
    int offset = 0,
  }) async {
    return await ErrorHandler.handleAsync(() async {
      // Create cache key for this page
      final cacheKey = '${CacheService.allClientsKey}_page_${offset}_$limit';
      final cached = _cache.get<List<ClientModel>>(cacheKey);
      if (cached != null) {
        _logger.d('Returning ${cached.length} clients from cache (page)');
        return cached;
      }

      await _initializeProvider();
      _logger.d(
        'Fetching clients with pagination (limit: $limit, offset: $offset)',
      );

      final response = await _storageProvider.select(
        SupabaseConfig.clientsTable,
        orderBy: 'client_code',
        descending: false,
        limit: limit,
        offset: offset,
      );

      final clients = response
          .map<ClientModel>((data) => ModelAdapter.dbToClient(data))
          .toList();

      // Cache the result for 5 minutes (shorter TTL for paginated data)
      _cache.set(cacheKey, clients, ttl: CacheService.shortTTL);

      _logger.i('Fetched ${clients.length} clients (paginated)');
      return clients;
    }, context: 'Fetching clients (paginated)');
  }

  /// Check if a string is a valid UUID format
  bool _isUuid(String value) {
    final uuidRegex = RegExp(
      r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
      caseSensitive: false,
    );
    return uuidRegex.hasMatch(value);
  }

  // Get client by ID or client code (with caching)
  Future<ClientModel?> getClientById(String id) async {
    return await ErrorHandler.handleAsync(() async {
      // Check cache first
      final cacheKey = CacheService.getClientKey(id);
      final cached = _cache.get<ClientModel>(cacheKey);
      if (cached != null) {
        _logger.d('Returning client from cache: $id');
        return cached;
      }

      await _initializeProvider();
      
      // Determine if id is a UUID or a client code (like CC0003)
      final isUuid = _isUuid(id);
      final queryField = isUuid ? 'id' : 'client_code';
      
      _logger.d('Fetching client by ${isUuid ? 'ID' : 'client code'} from database: $id');

      final response = await _storageProvider.selectSingle(
        SupabaseConfig.clientsTable,
        equalTo: {queryField: id},
      );

      if (response == null) {
        _logger.w('Client not found: $id (searched by $queryField)');
        return null;
      }

      final client = ModelAdapter.dbToClient(response);

      // Cache the result for 1 hour
      _cache.set(cacheKey, client, ttl: CacheService.defaultTTL);

      _logger.d('Client found: $id');
      return client;
    }, context: 'Fetching client by ID');
  }

  // Update a client
  // Update an existing client
  Future<void> updateClient(ClientModel client) async {
    return await ErrorHandler.handleAsync(() async {
      // Check permission
      await _permissionService.requirePermission(Permission.editClient);

      await _initializeProvider();
      _logger.i('Updating client: ${client.name}');

      await _storageProvider.update(
        SupabaseConfig.clientsTable,
        ModelAdapter.clientToDb(client),
        equalTo: {'id': client.id},
      );

      // Invalidate cache
      _cache.invalidateClient(client.id);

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
              'target_client_id': client.id,
              'action': 'CLIENT_UPDATED',
            },
          );
        }
      } catch (e) {
        // Log but don't fail client update if notification fails
        _logger.w('Failed to send workflow notification for client update: $e');
      }

      _logger.i('Client updated successfully: ${client.name}');
    }, context: 'Updating client');
  }

  // Delete a client
  Future<void> deleteClient(String id) async {
    return await ErrorHandler.handleAsync(() async {
      // Check permission
      await _permissionService.requirePermission(Permission.deleteClient);

      await _initializeProvider();
      _logger.i('Deleting client: $id');

      await _storageProvider.delete(
        SupabaseConfig.clientsTable,
        equalTo: {'id': id},
      );

      // Invalidate cache
      _cache.invalidateClient(id);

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
              'target_client_id': id,
              'action': 'CLIENT_DELETED',
            },
          );
        }
      } catch (e) {
        // Log but don't fail client deletion if notification fails
        _logger.w(
          'Failed to send workflow notification for client deletion: $e',
        );
      }

      _logger.i('Client deleted successfully: $id');
    }, context: 'Deleting client');
  }

  // Bulk delete clients
  Future<Map<String, int>> bulkDeleteClients(List<String> clientIds) async {
    return await ErrorHandler.handleAsync(() async {
      // Check permission
      await _permissionService.requirePermission(Permission.deleteClient);

      await _initializeProvider();
      _logger.i('Bulk deleting ${clientIds.length} clients');

      int successCount = 0;
      int failCount = 0;
      final List<String> failedIds = [];

      for (final clientId in clientIds) {
        try {
          await _storageProvider.delete(
            SupabaseConfig.clientsTable,
            equalTo: {'id': clientId},
          );
          successCount++;
        } catch (e) {
          _logger.e('Failed to delete client $clientId: $e');
          failCount++;
          failedIds.add(clientId);
        }
      }

      // Invalidate all client cache after bulk delete
      _cache.invalidateAllClients();

      _logger.i(
        'Bulk delete completed: $successCount succeeded, $failCount failed',
      );

      return {'success': successCount, 'failed': failCount};
    }, context: 'Bulk deleting clients');
  }
}

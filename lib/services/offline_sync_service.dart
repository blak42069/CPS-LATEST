import 'dart:async';
import 'package:flutter/foundation.dart' show kIsWeb;
import '../utils/logger.dart';
import '../utils/supabase_config.dart';
import 'connectivity_service.dart';
import 'storage/storage_provider.dart';
import 'storage/storage_provider_factory.dart';
import 'storage/local_storage_provider.dart';

/// Service to handle offline data synchronization with Supabase
class OfflineSyncService {
  static final OfflineSyncService _instance = OfflineSyncService._internal();
  factory OfflineSyncService() => _instance;
  OfflineSyncService._internal();

  final Logger _logger = Logger.getLogger('OfflineSyncService');
  final ConnectivityService _connectivityService = ConnectivityService();
  StreamSubscription<bool>? _connectivitySubscription;
  bool _isSyncing = false;
  Timer? _syncTimer;

  /// Initialize the sync service
  Future<void> initialize() async {
    // Skip initialization on web platform as local storage is not available
    if (kIsWeb) {
      _logger.i('Offline sync service skipped on web platform (local storage not available)');
      return;
    }

    await _connectivityService.initialize();
    
    // Check initial connectivity and sync if online
    if (_connectivityService.isOnline) {
      _logger.i('Initial connectivity check: online, checking for pending sync...');
      // Small delay to ensure app is fully initialized
      Future.delayed(const Duration(seconds: 2), () {
        syncPendingData();
      });
    }
    
    // Listen for connectivity changes
    _connectivitySubscription = _connectivityService.connectivityStream.listen(
      (isOnline) {
        if (isOnline) {
          _logger.i('Connection restored, starting sync in 2 seconds...');
          // Add a small delay to ensure connection is stable
          Future.delayed(const Duration(seconds: 2), () {
            syncPendingData();
          });
        } else {
          _logger.i('Connection lost, will sync when restored');
        }
      },
    );

    // Periodic sync check (every 2 minutes when online) - more frequent for better responsiveness
    _syncTimer = Timer.periodic(const Duration(minutes: 2), (_) {
      if (_connectivityService.isOnline && !_isSyncing) {
        _logger.d('Periodic sync check: online, syncing pending data...');
        syncPendingData();
      }
    });

    _logger.i('Offline sync service initialized');
  }

  /// Sync all pending data to Supabase
  /// This method is called automatically when connectivity is restored
  Future<void> syncPendingData() async {
    // Skip sync on web platform
    if (kIsWeb) {
      return;
    }

    if (_isSyncing) {
      _logger.d('Sync already in progress, skipping...');
      return;
    }

    // Double-check connectivity before starting
    final isOnline = await _connectivityService.checkConnectivity();
    if (!isOnline) {
      _logger.d('No internet connection, skipping sync');
      return;
    }

    _isSyncing = true;
    _logger.i('Starting automatic data synchronization...');

    try {
      final localProvider = LocalStorageProvider();
      await localProvider.initialize();
      
      // Check if local storage is available after initialization
      if (!await localProvider.isAvailable()) {
        _logger.w('Local storage not available, skipping sync');
        _isSyncing = false;
        return;
      }

      // Check if there's any pending data before attempting sync
      final pendingCount = await getPendingSyncCount();
      if (pendingCount == 0) {
        _logger.d('No pending data to sync');
        _isSyncing = false;
        return;
      }

      _logger.i('Found $pendingCount pending item(s) to sync');

      final supabaseProvider = await StorageProviderFactory().getCurrentProvider();
      await supabaseProvider.initialize();

      // Verify Supabase is available
      final isAvailable = await supabaseProvider.isAvailable();
      if (!isAvailable) {
        _logger.w('Supabase provider not available, will retry later');
        _isSyncing = false;
        return;
      }

      // Sync quotes
      await _syncQuotes(localProvider, supabaseProvider);

      // Sync quote items
      await _syncQuoteItems(localProvider, supabaseProvider);

      // Sync items
      await _syncItems(localProvider, supabaseProvider);

      // Verify all data is synced
      final remainingCount = await getPendingSyncCount();
      if (remainingCount == 0) {
        _logger.i('Data synchronization completed successfully - all data synced');
      } else {
        _logger.w('Data synchronization completed with $remainingCount item(s) remaining (will retry)');
      }
    } catch (e, stackTrace) {
      _logger.e('Error during data synchronization: $e');
      _logger.e('Stack trace: $stackTrace');
      // Don't throw - allow retry on next connectivity check
    } finally {
      _isSyncing = false;
    }
  }

  /// Sync quotes
  Future<void> _syncQuotes(
    LocalStorageProvider localProvider,
    StorageProvider supabaseProvider,
  ) async {
    try {
      final unsyncedQuotes = await localProvider.getUnsyncedRecords(
        SupabaseConfig.quotesTable,
      );

      if (unsyncedQuotes.isEmpty) {
        _logger.d('No unsynced quotes to sync');
        return;
      }

      _logger.i('Syncing ${unsyncedQuotes.length} quote(s)...');

      final syncedIds = <String>[];

      for (final quoteData in unsyncedQuotes) {
        try {
          // Check if quote already exists in Supabase
          final existingQuote = await supabaseProvider.selectSingle(
            SupabaseConfig.quotesTable,
            equalTo: {'id': quoteData['id']},
          );

          if (existingQuote != null) {
            // Update existing quote
            await supabaseProvider.update(
              SupabaseConfig.quotesTable,
              quoteData,
              equalTo: {'id': quoteData['id']},
            );
            _logger.d('Updated quote ${quoteData['doc_number']} in Supabase');
          } else {
            // Insert new quote
            await supabaseProvider.insert(
              SupabaseConfig.quotesTable,
              quoteData,
            );
            _logger.d('Inserted quote ${quoteData['doc_number']} into Supabase');
          }

          syncedIds.add(quoteData['id'] as String);
        } catch (e) {
          _logger.e('Error syncing quote ${quoteData['doc_number']}: $e');
          // Continue with next quote
        }
      }

      // Mark as synced
      if (syncedIds.isNotEmpty) {
        await localProvider.markAsSynced(
          SupabaseConfig.quotesTable,
          syncedIds,
        );
        _logger.i('Marked ${syncedIds.length} quote(s) as synced');
      }
    } catch (e, stackTrace) {
      _logger.e('Error syncing quotes: $e');
      _logger.e('Stack trace: $stackTrace');
    }
  }

  /// Sync quote items
  Future<void> _syncQuoteItems(
    LocalStorageProvider localProvider,
    StorageProvider supabaseProvider,
  ) async {
    try {
      final unsyncedItems = await localProvider.getUnsyncedRecords(
        SupabaseConfig.quoteItemsTable,
      );

      if (unsyncedItems.isEmpty) {
        _logger.d('No unsynced quote items to sync');
        return;
      }

      _logger.i('Syncing ${unsyncedItems.length} quote item(s)...');

      final syncedIds = <String>[];

      for (final itemData in unsyncedItems) {
        try {
          // Check if item already exists
          final existingItem = await supabaseProvider.selectSingle(
            SupabaseConfig.quoteItemsTable,
            equalTo: {'id': itemData['id']},
          );

          if (existingItem != null) {
            await supabaseProvider.update(
              SupabaseConfig.quoteItemsTable,
              itemData,
              equalTo: {'id': itemData['id']},
            );
          } else {
            await supabaseProvider.insert(
              SupabaseConfig.quoteItemsTable,
              itemData,
            );
          }

          syncedIds.add(itemData['id'] as String);
        } catch (e) {
          _logger.e('Error syncing quote item ${itemData['id']}: $e');
        }
      }

      if (syncedIds.isNotEmpty) {
        await localProvider.markAsSynced(
          SupabaseConfig.quoteItemsTable,
          syncedIds,
        );
        _logger.i('Marked ${syncedIds.length} quote item(s) as synced');
      }
    } catch (e, stackTrace) {
      _logger.e('Error syncing quote items: $e');
      _logger.e('Stack trace: $stackTrace');
    }
  }

  /// Sync items
  Future<void> _syncItems(
    LocalStorageProvider localProvider,
    StorageProvider supabaseProvider,
  ) async {
    try {
      final unsyncedItems = await localProvider.getUnsyncedRecords(
        SupabaseConfig.itemsTable,
      );

      if (unsyncedItems.isEmpty) {
        _logger.d('No unsynced items to sync');
        return;
      }

      _logger.i('Syncing ${unsyncedItems.length} item(s)...');

      final syncedIds = <String>[];

      for (final itemData in unsyncedItems) {
        try {
          // Check if item already exists by supplier_code
          final existingItem = await supabaseProvider.selectSingle(
            SupabaseConfig.itemsTable,
            equalTo: {'supplier_code': itemData['supplier_code']},
          );

          if (existingItem != null) {
            await supabaseProvider.update(
              SupabaseConfig.itemsTable,
              itemData,
              equalTo: {'id': existingItem['id']},
            );
            _logger.d('Updated item ${itemData['supplier_code']} in Supabase');
          } else {
            await supabaseProvider.insert(
              SupabaseConfig.itemsTable,
              itemData,
            );
            _logger.d('Inserted item ${itemData['supplier_code']} into Supabase');
          }

          syncedIds.add(itemData['id'] as String);
        } catch (e) {
          _logger.e('Error syncing item ${itemData['supplier_code']}: $e');
        }
      }

      if (syncedIds.isNotEmpty) {
        await localProvider.markAsSynced(
          SupabaseConfig.itemsTable,
          syncedIds,
        );
        _logger.i('Marked ${syncedIds.length} item(s) as synced');
      }
    } catch (e, stackTrace) {
      _logger.e('Error syncing items: $e');
      _logger.e('Stack trace: $stackTrace');
    }
  }

  /// Get count of pending sync operations
  Future<int> getPendingSyncCount() async {
    // Return 0 on web platform
    if (kIsWeb) {
      return 0;
    }

    try {
      final localProvider = LocalStorageProvider();
      await localProvider.initialize();
      
      // Check if local storage is available
      if (!await localProvider.isAvailable()) {
        return 0;
      }

      final unsyncedQuotes = await localProvider.getUnsyncedRecords(
        SupabaseConfig.quotesTable,
      );
      final unsyncedQuoteItems = await localProvider.getUnsyncedRecords(
        SupabaseConfig.quoteItemsTable,
      );
      final unsyncedItems = await localProvider.getUnsyncedRecords(
        SupabaseConfig.itemsTable,
      );

      return unsyncedQuotes.length +
          unsyncedQuoteItems.length +
          unsyncedItems.length;
    } catch (e) {
      _logger.e('Error getting pending sync count: $e');
      return 0;
    }
  }

  /// Dispose resources
  void dispose() {
    _syncTimer?.cancel();
    _syncTimer = null;
    _connectivitySubscription?.cancel();
    _connectivitySubscription = null;
  }
}


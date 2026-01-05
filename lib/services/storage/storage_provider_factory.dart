import 'package:flutter/foundation.dart' show kIsWeb;
import 'storage_provider.dart';
import 'supabase_storage_provider.dart';
import 'local_storage_provider.dart';
import '../connectivity_service.dart';

/// Factory class to create the storage provider
/// Automatically switches between local and Supabase storage based on connectivity
class StorageProviderFactory {
  static final StorageProviderFactory _instance =
      StorageProviderFactory._internal();

  factory StorageProviderFactory() {
    return _instance;
  }

  StorageProviderFactory._internal();

  // Cached instances
  final SupabaseStorageProvider _supabaseProvider = SupabaseStorageProvider();
  final LocalStorageProvider _localProvider = LocalStorageProvider();
  final ConnectivityService _connectivityService = ConnectivityService();
  bool _connectivityInitialized = false;

  /// Initialize connectivity monitoring
  Future<void> _ensureConnectivityInitialized() async {
    if (!_connectivityInitialized) {
      await _connectivityService.initialize();
      _connectivityInitialized = true;
    }
  }

  /// Get the storage provider based on storage type
  /// Returns appropriate provider based on connectivity
  Future<StorageProvider> getProvider(String storageType) async {
    await _ensureConnectivityInitialized();
    return await getCurrentProvider();
  }

  /// Get the current storage provider
  /// Returns local provider when offline, Supabase provider when online
  /// On web, always returns Supabase provider (local storage not available)
  Future<StorageProvider> getCurrentProvider() async {
    // On web, always use Supabase (local SQLite storage not available)
    if (kIsWeb) {
      await _supabaseProvider.initialize();
      return _supabaseProvider;
    }
    
    await _ensureConnectivityInitialized();
    
    if (_connectivityService.isOnline) {
      // Online: use Supabase
      await _supabaseProvider.initialize();
      return _supabaseProvider;
    } else {
      // Offline: use local storage (only on non-web platforms)
      await _localProvider.initialize();
      return _localProvider;
    }
  }

  /// Initialize the current storage provider
  Future<void> initializeCurrentProvider() async {
    // Always initialize Supabase provider
    await _supabaseProvider.initialize();
    
    // Only initialize local provider on non-web platforms
    if (!kIsWeb) {
      await _ensureConnectivityInitialized();
      await _localProvider.initialize();
    }
  }

  /// Get local storage provider (for sync operations)
  LocalStorageProvider getLocalProvider() => _localProvider;

  /// Get Supabase storage provider (for sync operations)
  SupabaseStorageProvider getSupabaseProvider() => _supabaseProvider;

  /// Check if currently online
  bool get isOnline => _connectivityService.isOnline;
}

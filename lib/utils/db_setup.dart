import 'package:flutter/foundation.dart';
import 'logger.dart';
import '../services/storage/storage_provider_factory.dart';

/// Utility class for database setup operations
class DbSetup {
  /// Logger instance for database operations
  static final Logger _logger = Logger.getLogger('DbSetup');
  static bool _isInitialized = false;

  /// Initialize Supabase and create required tables
  static Future<void> initialize() async {
    if (_isInitialized) {
      _logger.i('Supabase is already initialized, skipping initialization');
      return;
    }
    try {
      _logger.i('Starting Supabase initialization...');

      // Initialize Supabase storage provider
      final factory = StorageProviderFactory();
      final provider = await factory.getCurrentProvider();
      await provider.initialize();

      // Verify connection
      final isAvailable = await provider.isAvailable();
      if (!isAvailable) {
        throw Exception(
          'Supabase connection verification failed. Please check your network connection and Supabase configuration.',
        );
      }

      _isInitialized = true;
      _logger.i('Supabase initialization completed successfully');
    } catch (e, stackTrace) {
      _logger.e('Error initializing Supabase: $e');
      _logger.e('Stack trace: $stackTrace');
      if (kDebugMode) {
        debugPrint('Error initializing Supabase: $e');
        debugPrint('Stack trace: $stackTrace');
      }
      // Rethrow to allow calling code to handle the error
      rethrow;
    }
  }

  /// Get the current table status
  static String getTableStatus() {
    return _isInitialized ? 'initialized' : 'not initialized';
  }

  /// Check if all required tables exist
  static bool allTablesExist() {
    // If Supabase initialization was successful, all tables exist
    return _isInitialized;
  }

  /// Check if the archived_images column exists in the items table
  static bool hasArchivedImagesColumn() {
    // Supabase tables always have the archived_images column
    return true;
  }

  /// Check if category columns exist in the items table
  static bool hasCategoryColumns() {
    // Supabase tables always have category columns
    return true;
  }

  /// Create the clients table (legacy method for compatibility)
  static Future<void> createClientsTable() async {
    _logger.w(
      'createClientsTable called, but this is handled by Supabase migrations',
    );
    await initialize();
  }

  /// Create the items table (legacy method for compatibility)
  static Future<void> createItemsTable() async {
    _logger.w(
      'createItemsTable called, but this is handled by Supabase migrations',
    );
    await initialize();
  }
}

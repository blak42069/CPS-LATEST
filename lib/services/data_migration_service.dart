import 'storage_config_service.dart';

/// Service to migrate data between storage providers
/// Note: This service is simplified since only Supabase storage is supported
class DataMigrationService {
  /// Migrate data from one storage provider to another
  /// Returns a map with the number of records migrated for each table
  Future<Map<String, int>> migrateData(
    String fromStorageType,
    String toStorageType,
  ) async {
    // Only Supabase storage is supported now
    if (fromStorageType != StorageConfigService.supabaseStorage ||
        toStorageType != StorageConfigService.supabaseStorage) {
      throw ArgumentError('Only Supabase storage is supported');
    }

    // Since we only support one storage type, migration is not needed
    throw UnimplementedError(
      'Migration is not needed as only Supabase storage is supported',
    );
  }

  /// Check if migration is possible between the current storage type and the target type
  /// Always returns false since only Supabase storage is supported
  Future<bool> canMigrate(String targetStorageType) async {
    return false;
  }
}

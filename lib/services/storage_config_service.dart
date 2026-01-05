import 'package:shared_preferences/shared_preferences.dart';

/// Service to manage storage configuration preferences
class StorageConfigService {
  // Keys for SharedPreferences
  static const String _storageTypeKey = 'storage_type';

  // Storage type options
  static const String supabaseStorage = 'supabase';
  static const String localStorage = 'local';

  // Default storage type
  static const String defaultStorageType = supabaseStorage;

  /// Get the current storage type preference
  /// Always returns 'supabase'
  Future<String> getStorageType() async {
    return supabaseStorage;
  }

  /// Set the storage type preference
  /// Only accepts 'supabase' as a valid storage type
  Future<void> setStorageType(String storageType) async {
    if (storageType != supabaseStorage) {
      throw ArgumentError('Only Supabase storage is supported');
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_storageTypeKey, storageType);
  }

  /// Check if this is the first launch of the app
  Future<bool> isFirstLaunch() async {
    final prefs = await SharedPreferences.getInstance();
    return !prefs.containsKey(_storageTypeKey);
  }
}

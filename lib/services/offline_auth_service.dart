import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../utils/logger.dart';
import '../models/user_model.dart';
import '../utils/model_adapter.dart';
import '../utils/security_utils.dart';
import '../utils/supabase_config.dart';
import 'storage/storage_provider_factory.dart';
import 'storage/local_storage_provider.dart';
import 'connectivity_service.dart';

/// Service for handling offline authentication
/// Caches user data locally and allows login when offline
class OfflineAuthService {
  static final OfflineAuthService _instance = OfflineAuthService._internal();
  factory OfflineAuthService() => _instance;
  OfflineAuthService._internal();

  static final Logger _logger = Logger.getLogger('OfflineAuthService');
  static const String _cachedUsersKey = 'offline_cached_users';
  static const String _lastSyncKey = 'offline_users_last_sync';

  /// Cache all users locally for offline authentication
  Future<void> cacheUsersLocally(List<UserModel> users) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final usersJson = users.map((user) => user.toMap()).toList();
      await prefs.setString(_cachedUsersKey, jsonEncode(usersJson));
      await prefs.setString(_lastSyncKey, DateTime.now().toIso8601String());
      _logger.i('Cached ${users.length} users locally for offline authentication');
    } catch (e) {
      _logger.e('Error caching users locally: $e');
    }
  }

  /// Get cached users from local storage
  Future<List<UserModel>> getCachedUsers() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final usersJsonString = prefs.getString(_cachedUsersKey);
      if (usersJsonString == null) {
        return [];
      }

      final usersJson = jsonDecode(usersJsonString) as List<dynamic>;
      return usersJson.map((json) {
        final map = json as Map<String, dynamic>;
        final id = map['id'] as String? ?? '';
        return UserModel.fromMap(map, id);
      }).toList();
    } catch (e) {
      _logger.e('Error getting cached users: $e');
      return [];
    }
  }

  /// Authenticate user offline using cached data
  Future<UserModel?> authenticateOffline(String email, String password) async {
    try {
      final cachedUsers = await getCachedUsers();
      if (cachedUsers.isEmpty) {
        _logger.w('No cached users available for offline authentication');
        return null;
      }

      // Find user by email
      final user = cachedUsers.firstWhere(
        (u) => (u.email ?? '').toLowerCase() == email.toLowerCase(),
        orElse: () => throw Exception('User not found'),
      );

      // Verify PIN
      final bool pinMatches;
      if (user.pin.length == 64 && RegExp(r'^[a-f0-9]{64}$').hasMatch(user.pin)) {
        pinMatches = SecurityUtils.verifyPin(password, user.pin);
      } else {
        pinMatches = password == user.pin;
      }

      if (!pinMatches) {
        _logger.w('Invalid PIN for offline authentication');
        throw Exception('Invalid credentials');
      }

      // Check if user is locked
      if (user.isLocked ||
          (user.lockedUntil != null && user.lockedUntil!.isAfter(DateTime.now()))) {
        throw Exception('Account is locked. Please contact an administrator.');
      }

      // Save current user ID for session
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('currentUserId', user.id);

      _logger.i('Offline authentication successful for user: ${user.email}');
      return user;
    } catch (e) {
      _logger.e('Offline authentication failed: $e');
      rethrow;
    }
  }

  /// Sync users to local SQLite database for offline access
  Future<void> syncUsersToLocalDb() async {
    try {
      final connectivityService = ConnectivityService();
      await connectivityService.initialize();

      // Only sync if online
      if (!connectivityService.isOnline) {
        _logger.d('Skipping user sync - offline');
        return;
      }

      final factory = StorageProviderFactory();
      final supabaseProvider = await factory.getCurrentProvider();
      await supabaseProvider.initialize();

      // Get all users from Supabase
      final usersData = await supabaseProvider.select(SupabaseConfig.usersTable);
      final users = usersData.map((data) => ModelAdapter.dbToUser(data)).toList();

      // Cache in SharedPreferences
      await cacheUsersLocally(users);

      // Also store in local SQLite for offline queries
      final localProvider = LocalStorageProvider();
      await localProvider.initialize();

      // Clear existing users in local DB
      await localProvider.delete(SupabaseConfig.usersTable, equalTo: {});

      // Insert all users
      for (final user in users) {
        final userData = ModelAdapter.userToDb(user);
        userData['synced'] = 1; // Mark as synced since we just fetched from server
        await localProvider.insert(SupabaseConfig.usersTable, userData);
      }

      _logger.i('Synced ${users.length} users to local database');
    } catch (e) {
      _logger.e('Error syncing users to local database: $e');
    }
  }

  /// Check if offline authentication is available
  Future<bool> isOfflineAuthAvailable() async {
    final cachedUsers = await getCachedUsers();
    return cachedUsers.isNotEmpty;
  }
}


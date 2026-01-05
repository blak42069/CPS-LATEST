import 'dart:async';
import '../utils/logger.dart';

/// Cache entry with expiration time
class _CacheEntry<T> {
  final T value;
  final DateTime expiresAt;

  _CacheEntry(this.value, this.expiresAt);

  bool get isExpired => DateTime.now().isAfter(expiresAt);
}

/// In-memory cache service with TTL (Time To Live) support
/// Provides caching for frequently accessed data to reduce database queries
class CacheService {
  static final Logger _logger = Logger.getLogger('CacheService');
  static final CacheService _instance = CacheService._internal();

  factory CacheService() => _instance;

  CacheService._internal();

  // Cache storage
  final Map<String, _CacheEntry<dynamic>> _cache = {};

  // Cache statistics
  int _hits = 0;
  int _misses = 0;
  int _evictions = 0;

  // Cleanup timer
  Timer? _cleanupTimer;

  /// Cache key prefixes for different data types
  static const String userPrefix = 'user:';
  static const String quotePrefix = 'quote:';
  static const String clientPrefix = 'client:';
  static const String itemPrefix = 'item:';
  static const String allUsersKey = 'all_users';
  static const String allClientsKey = 'all_clients';
  static const String allItemsKey = 'all_items';
  static const String allQuotesKey = 'all_quotes';

  /// Default cache expiration times
  static const Duration defaultTTL = Duration(hours: 1);
  static const Duration shortTTL = Duration(minutes: 5);
  static const Duration longTTL = Duration(hours: 24);

  /// Initialize the cache service
  void initialize() {
    _logger.i('Initializing cache service');

    // Start periodic cleanup every 5 minutes
    _cleanupTimer = Timer.periodic(const Duration(minutes: 5), (_) {
      _cleanupExpiredEntries();
    });

    _logger.i('Cache service initialized');
  }

  /// Dispose the cache service
  void dispose() {
    _cleanupTimer?.cancel();
    _cache.clear();
    _logger.i('Cache service disposed');
  }

  /// Get a value from cache
  /// Returns null if key doesn't exist or entry is expired
  /// CACHING DISABLED - Always returns null to force realtime database queries
  T? get<T>(String key) {
    _misses++;
    _logger.d('Cache disabled - forcing database query for: $key');
    return null;
  }

  /// Set a value in cache with TTL
  /// CACHING DISABLED - Does nothing to ensure realtime data
  void set<T>(String key, T value, {Duration ttl = defaultTTL}) {
    _logger.d('Cache disabled - not storing: $key');
    // Do nothing - caching is disabled for realtime data
  }

  /// Remove a value from cache
  void remove(String key) {
    _cache.remove(key);
    _logger.d('Cache removed: $key');
  }

  /// Remove all entries with a specific prefix
  void removeByPrefix(String prefix) {
    final keysToRemove = _cache.keys
        .where((key) => key.startsWith(prefix))
        .toList();
    for (final key in keysToRemove) {
      _cache.remove(key);
    }
    _logger.d(
      'Cache removed by prefix: $prefix (${keysToRemove.length} entries)',
    );
  }

  /// Clear all cache entries
  void clear() {
    final count = _cache.length;
    _cache.clear();
    _logger.i('Cache cleared ($count entries)');
  }

  /// Cleanup expired entries
  void _cleanupExpiredEntries() {
    final keysToRemove = <String>[];

    for (final entry in _cache.entries) {
      if (entry.value.isExpired) {
        keysToRemove.add(entry.key);
      }
    }

    for (final key in keysToRemove) {
      _cache.remove(key);
      _evictions++;
    }

    if (keysToRemove.isNotEmpty) {
      _logger.d('Cleaned up ${keysToRemove.length} expired cache entries');
    }
  }

  /// Get cache statistics
  Map<String, dynamic> getStats() {
    final total = _hits + _misses;
    final hitRate = total > 0
        ? (_hits / total * 100).toStringAsFixed(2)
        : '0.00';

    return {
      'size': _cache.length,
      'hits': _hits,
      'misses': _misses,
      'evictions': _evictions,
      'hit_rate': '$hitRate%',
    };
  }

  /// Reset cache statistics
  void resetStats() {
    _hits = 0;
    _misses = 0;
    _evictions = 0;
    _logger.i('Cache statistics reset');
  }

  // Helper methods for generating cache keys

  /// Get cache key for a user by ID
  static String getUserKey(String userId) => '$userPrefix$userId';

  /// Get cache key for a quote by ID
  static String getQuoteKey(String quoteId) => '$quotePrefix$quoteId';

  /// Get cache key for a client by ID
  static String getClientKey(String clientId) => '$clientPrefix$clientId';

  /// Get cache key for an item by ID
  static String getItemKey(String itemId) => '$itemPrefix$itemId';

  /// Invalidate user cache (call when user data changes)
  void invalidateUser(String userId) {
    remove(getUserKey(userId));
    remove(allUsersKey);
  }

  /// Invalidate quote cache (call when quote data changes)
  void invalidateQuote(String quoteId) {
    remove(getQuoteKey(quoteId));
    remove(allQuotesKey);
  }

  /// Invalidate client cache (call when client data changes)
  void invalidateClient(String clientId) {
    remove(getClientKey(clientId));
    remove(allClientsKey);
  }

  /// Invalidate item cache (call when item data changes)
  void invalidateItem(String itemId) {
    remove(getItemKey(itemId));
    remove(allItemsKey);
  }

  /// Invalidate all user-related cache
  void invalidateAllUsers() {
    removeByPrefix(userPrefix);
    remove(allUsersKey);
  }

  /// Invalidate all quote-related cache
  void invalidateAllQuotes() {
    removeByPrefix(quotePrefix);
    remove(allQuotesKey);
  }

  /// Invalidate all client-related cache
  void invalidateAllClients() {
    removeByPrefix(clientPrefix);
    remove(allClientsKey);
  }

  /// Invalidate all item-related cache
  void invalidateAllItems() {
    removeByPrefix(itemPrefix);
    remove(allItemsKey);
  }

  // ========== USER-SPECIFIC CACHE CLEARING ==========

  /// Clear cache for a specific user
  /// This clears user preferences, search history, and user-specific cached data
  /// Does NOT clear shared data (items, clients, quotes)
  void clearUserCache(String userId) {
    final keysToRemove = <String>[];

    // Remove user-specific cache entries
    keysToRemove.addAll(
      _cache.keys.where(
        (key) =>
            key.startsWith('user_pref:$userId:') ||
            key.startsWith('user_search:$userId:') ||
            key.startsWith('user_session:$userId:') ||
            key.startsWith('user_settings:$userId:') ||
            key == getUserKey(userId),
      ),
    );

    for (final key in keysToRemove) {
      _cache.remove(key);
    }

    _logger.i(
      'Cleared cache for user $userId (${keysToRemove.length} entries)',
    );
  }

  /// Get count of cache entries for a specific user
  int getUserCacheCount(String userId) {
    return _cache.keys
        .where(
          (key) =>
              key.startsWith('user_pref:$userId:') ||
              key.startsWith('user_search:$userId:') ||
              key.startsWith('user_session:$userId:') ||
              key.startsWith('user_settings:$userId:') ||
              key == getUserKey(userId),
        )
        .length;
  }

  // ========== SYSTEM-WIDE CACHE CLEARING ==========

  /// Clear ALL cache (system-wide)
  /// This clears cache for all users and all shared data
  /// Should only be called by super admins
  /// Returns the number of entries cleared
  int clearAllCache() {
    final count = _cache.length;
    _cache.clear();
    resetStats();
    _logger.w('SYSTEM-WIDE CACHE CLEARED by admin ($count entries removed)');
    return count;
  }

  /// Get detailed cache breakdown by type
  Map<String, int> getCacheBreakdown() {
    final breakdown = <String, int>{
      'users': 0,
      'quotes': 0,
      'clients': 0,
      'items': 0,
      'preferences': 0,
      'search': 0,
      'session': 0,
      'other': 0,
    };

    for (final key in _cache.keys) {
      if (key.startsWith(userPrefix)) {
        breakdown['users'] = breakdown['users']! + 1;
      } else if (key.startsWith(quotePrefix)) {
        breakdown['quotes'] = breakdown['quotes']! + 1;
      } else if (key.startsWith(clientPrefix)) {
        breakdown['clients'] = breakdown['clients']! + 1;
      } else if (key.startsWith(itemPrefix)) {
        breakdown['items'] = breakdown['items']! + 1;
      } else if (key.contains('_pref:')) {
        breakdown['preferences'] = breakdown['preferences']! + 1;
      } else if (key.contains('_search:')) {
        breakdown['search'] = breakdown['search']! + 1;
      } else if (key.contains('_session:')) {
        breakdown['session'] = breakdown['session']! + 1;
      } else {
        breakdown['other'] = breakdown['other']! + 1;
      }
    }

    return breakdown;
  }
}

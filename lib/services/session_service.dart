import 'package:shared_preferences/shared_preferences.dart';
import '../utils/logger.dart';

/// Service to manage user session persistence and restoration
class SessionService {
  static final Logger _logger = Logger.getLogger('SessionService');
  static const String _lastActiveKey = 'last_active_timestamp';
  static const String _currentUserIdKey = 'currentUserId';

  /// Initialize the session service
  Future<void> initialize() async {
    try {
      // No-op for local DB: nothing to initialize
      _logger.i('Session service initialized (local DB mode)');
    } catch (e) {
      _logger.e('Error initializing session service: $e');
    }
  }

  /// Update the last active timestamp
  Future<void> _updateLastActive() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_lastActiveKey, DateTime.now().millisecondsSinceEpoch);
    } catch (e) {
      _logger.e('Error updating last active timestamp: $e');
    }
  }

  /// Get the current user ID from shared preferences
  Future<String?> getCurrentUserId() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_currentUserIdKey);
    } catch (e) {
      _logger.e('Error getting current user ID: $e');
      return null;
    }
  }

  /// Update the user's activity timestamp
  /// Call this method periodically to keep track of user activity
  Future<void> updateActivity() async {
    await _updateLastActive();
  }

  /// Check if the user has been inactive for a certain period
  /// Returns true if the user has been inactive for longer than the specified duration
  Future<bool> hasBeenInactiveSince(Duration duration) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final lastActive = prefs.getInt(_lastActiveKey);

      if (lastActive == null) {
        return false;
      }

      final now = DateTime.now().millisecondsSinceEpoch;
      final diff = now - lastActive;

      return diff > duration.inMilliseconds;
    } catch (e) {
      _logger.e('Error checking inactivity: $e');
      return false;
    }
  }
}

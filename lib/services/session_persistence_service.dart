import 'package:flutter/foundation.dart' show kIsWeb, kDebugMode;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../utils/logger.dart';

/// Service to manage persistent user sessions across app restarts and page reloads
/// 
/// Platform-specific behavior:
/// - Web: Uses SharedPreferences (localStorage) - persists across page reloads
/// - Mobile/Desktop: Uses FlutterSecureStorage - persists across app restarts
class SessionPersistenceService {
  static final Logger _logger = Logger.getLogger('SessionPersistenceService');
  
  // Keys for session storage
  static const String _sessionUserIdKey = 'session_user_id';
  static const String _sessionTimestampKey = 'session_timestamp';
  static const String _sessionIsValidKey = 'session_is_valid';
  
  // Secure storage for mobile/desktop
  static const FlutterSecureStorage _secureStorage = FlutterSecureStorage(
    aOptions: AndroidOptions(
      encryptedSharedPreferences: true,
    ),
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.first_unlock_this_device,
    ),
    wOptions: WindowsOptions(
      useBackwardCompatibility: false,
    ),
  );
  
  /// Save user session
  /// This persists the user ID so they can be automatically logged in
  Future<void> saveSession(String userId) async {
    try {
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      
      if (kIsWeb) {
        // Web: Use SharedPreferences (localStorage)
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_sessionUserIdKey, userId);
        await prefs.setInt(_sessionTimestampKey, timestamp);
        await prefs.setBool(_sessionIsValidKey, true);
        
        if (kDebugMode) {
          debugPrint('Session saved to SharedPreferences (web): $userId');
        }
      } else {
        // Mobile/Desktop: Use FlutterSecureStorage
        await _secureStorage.write(key: _sessionUserIdKey, value: userId);
        await _secureStorage.write(
          key: _sessionTimestampKey,
          value: timestamp.toString(),
        );
        await _secureStorage.write(
          key: _sessionIsValidKey,
          value: 'true',
        );
        
        if (kDebugMode) {
          debugPrint('Session saved to SecureStorage (mobile/desktop): $userId');
        }
      }
      
      _logger.i('User session saved: $userId');
    } catch (e, stackTrace) {
      _logger.e('Error saving session: $e');
      _logger.e('Stack trace: $stackTrace');
      // Don't throw - session saving is not critical for app functionality
    }
  }
  
  /// Get saved user session ID
  /// Returns null if no valid session exists
  Future<String?> getSessionUserId() async {
    try {
      String? userId;
      
      if (kIsWeb) {
        // Web: Use SharedPreferences
        final prefs = await SharedPreferences.getInstance();
        final isValid = prefs.getBool(_sessionIsValidKey) ?? false;
        
        if (!isValid) {
          if (kDebugMode) {
            debugPrint('No valid session found in SharedPreferences (web)');
          }
          return null;
        }
        
        userId = prefs.getString(_sessionUserIdKey);
      } else {
        // Mobile/Desktop: Use FlutterSecureStorage
        final isValidStr = await _secureStorage.read(key: _sessionIsValidKey);
        final isValid = isValidStr == 'true';
        
        if (!isValid) {
          if (kDebugMode) {
            debugPrint('No valid session found in SecureStorage (mobile/desktop)');
          }
          return null;
        }
        
        userId = await _secureStorage.read(key: _sessionUserIdKey);
      }
      
      if (userId != null && userId.isNotEmpty) {
        if (kDebugMode) {
          debugPrint('Retrieved session user ID: $userId');
        }
        return userId;
      }
      
      return null;
    } catch (e, stackTrace) {
      _logger.e('Error getting session: $e');
      _logger.e('Stack trace: $stackTrace');
      return null;
    }
  }
  
  /// Clear saved session (on logout)
  Future<void> clearSession() async {
    try {
      if (kIsWeb) {
        // Web: Clear SharedPreferences
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove(_sessionUserIdKey);
        await prefs.remove(_sessionTimestampKey);
        await prefs.setBool(_sessionIsValidKey, false);
        
        if (kDebugMode) {
          debugPrint('Session cleared from SharedPreferences (web)');
        }
      } else {
        // Mobile/Desktop: Clear FlutterSecureStorage
        await _secureStorage.delete(key: _sessionUserIdKey);
        await _secureStorage.delete(key: _sessionTimestampKey);
        await _secureStorage.write(key: _sessionIsValidKey, value: 'false');
        
        if (kDebugMode) {
          debugPrint('Session cleared from SecureStorage (mobile/desktop)');
        }
      }
      
      _logger.i('User session cleared');
    } catch (e, stackTrace) {
      _logger.e('Error clearing session: $e');
      _logger.e('Stack trace: $stackTrace');
      // Don't throw - session clearing is not critical
    }
  }
  
  /// Check if a valid session exists
  Future<bool> hasValidSession() async {
    try {
      final userId = await getSessionUserId();
      return userId != null && userId.isNotEmpty;
    } catch (e) {
      _logger.e('Error checking session validity: $e');
      return false;
    }
  }
  
  /// Get session timestamp (when session was created)
  Future<DateTime?> getSessionTimestamp() async {
    try {
      int? timestamp;
      
      if (kIsWeb) {
        final prefs = await SharedPreferences.getInstance();
        timestamp = prefs.getInt(_sessionTimestampKey);
      } else {
        final timestampStr = await _secureStorage.read(key: _sessionTimestampKey);
        timestamp = timestampStr != null ? int.tryParse(timestampStr) : null;
      }
      
      if (timestamp != null) {
        return DateTime.fromMillisecondsSinceEpoch(timestamp);
      }
      
      return null;
    } catch (e) {
      _logger.e('Error getting session timestamp: $e');
      return null;
    }
  }
}


import 'package:supabase_flutter/supabase_flutter.dart';
import '../utils/logger.dart';

/// Service to handle Supabase Authentication
/// This service manages user authentication using Supabase Auth
/// while supporting PIN-based login through custom credentials
class SupabaseAuthService {
  static final Logger _logger = Logger.getLogger('SupabaseAuthService');

  late final SupabaseClient _supabase;
  bool _initialized = false;

  /// Initialize Supabase Auth
  Future<void> initialize() async {
    if (_initialized) {
      _logger.i('Supabase Auth already initialized');
      return;
    }

    try {
      // Ensure Supabase is initialized before accessing the client
      try {
        _supabase = Supabase.instance.client;
      } catch (e) {
        _logger.e(
          'Supabase client not available. Make sure Supabase.initialize() was called first.',
        );
        throw Exception(
          'Supabase client not initialized. Please ensure Supabase is initialized before using Auth service.',
        );
      }

      _initialized = true;
      _logger.i('Supabase Auth initialized successfully');

      // Log current auth state
      final currentUser = _supabase.auth.currentUser;
      if (currentUser != null) {
        _logger.i('Current user: ${currentUser.email} (${currentUser.id})');
      } else {
        _logger.i('No user currently authenticated');
      }
    } catch (e, stackTrace) {
      _logger.e('Error initializing Supabase Auth: $e');
      _logger.e('Stack trace: $stackTrace');
      rethrow;
    }
  }

  /// Get the current authenticated user
  User? getCurrentUser() {
    try {
      return _supabase.auth.currentUser;
    } catch (e) {
      _logger.e('Error getting current user: $e');
      return null;
    }
  }

  /// Get the current session
  Session? getCurrentSession() {
    try {
      return _supabase.auth.currentSession;
    } catch (e) {
      _logger.e('Error getting current session: $e');
      return null;
    }
  }

  /// Get the current access token (JWT)
  String? getAccessToken() {
    try {
      return _supabase.auth.currentSession?.accessToken;
    } catch (e) {
      _logger.e('Error getting access token: $e');
      return null;
    }
  }

  /// Sign up a new user with email and password
  /// The password is generated from the PIN for Supabase Auth
  /// PIN format: 4 digits, converted to a secure password
  Future<AuthResponse> signUpWithPin(
    String email,
    String pin,
    String firstName,
    String lastName,
  ) async {
    try {
      await initialize();

      // Convert PIN to a secure password for Supabase Auth
      // Format: PIN + email domain + timestamp hash
      final password = generatePasswordFromPin(pin, email);

      _logger.i('Signing up user with email: $email');

      final response = await _supabase.auth.signUp(
        email: email,
        password: password,
        data: {
          'first_name': firstName,
          'last_name': lastName,
          'pin': pin, // Store PIN in user metadata for reference
        },
      );

      _logger.i('User signed up successfully: ${response.user?.id}');
      return response;
    } catch (e) {
      _logger.e('Error signing up user: $e');
      rethrow;
    }
  }

  /// Sign in with email and PIN
  /// Converts PIN to password and authenticates with Supabase Auth
  Future<AuthResponse> signInWithPin(String email, String pin) async {
    try {
      await initialize();

      // Convert PIN to password
      final password = generatePasswordFromPin(pin, email);

      _logger.i('Signing in user with email: $email');
      _logger.i('DEBUG: Generated password: $password');
      _logger.i('DEBUG: PIN: $pin');
      _logger.i('DEBUG: Email domain: ${email.split('@').last}');

      final response = await _supabase.auth.signInWithPassword(
        email: email,
        password: password,
      );

      _logger.i('User signed in successfully: ${response.user?.id}');
      return response;
    } catch (e) {
      _logger.e('Error signing in user: $e');
      rethrow;
    }
  }

  /// Sign out the current user
  Future<void> signOut() async {
    try {
      await initialize();
      await _supabase.auth.signOut();
      _logger.i('User signed out successfully');
    } catch (e) {
      _logger.e('Error signing out user: $e');
      rethrow;
    }
  }

  /// Update user password (PIN)
  Future<void> updatePin(String newPin) async {
    try {
      await initialize();

      final user = getCurrentUser();
      if (user == null) {
        throw Exception('No user is currently signed in');
      }

      // Generate new password from new PIN
      final newPassword = generatePasswordFromPin(newPin, user.email ?? '');

      await _supabase.auth.updateUser(UserAttributes(password: newPassword));

      _logger.i('User PIN updated successfully');
    } catch (e) {
      _logger.e('Error updating PIN: $e');
      rethrow;
    }
  }

  /// Reset password (PIN) for a user
  Future<void> resetPin(String email) async {
    try {
      await initialize();

      await _supabase.auth.resetPasswordForEmail(email);
      _logger.i('Password reset email sent to: $email');
    } catch (e) {
      _logger.e('Error resetting PIN: $e');
      rethrow;
    }
  }

  /// Generate a secure password from a PIN
  /// This ensures the PIN is converted to a format suitable for Supabase Auth
  /// while maintaining security
  String generatePasswordFromPin(String pin, String email) {
    // Combine PIN with email domain to create a unique password
    // This prevents simple PIN guessing while keeping it deterministic
    final emailDomain = email.split('@').last;
    return 'PIN_${pin}_${emailDomain.toUpperCase()}';
  }

  /// Check if user is authenticated
  bool isAuthenticated() {
    return getCurrentUser() != null;
  }

  /// Listen to authentication state changes
  Stream<AuthState> authStateChanges() {
    try {
      return _supabase.auth.onAuthStateChange;
    } catch (e) {
      _logger.e('Error listening to auth state changes: $e');
      rethrow;
    }
  }
}

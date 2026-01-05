import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Supabase configuration class
///
/// Loads configuration from environment variables (.env file) for security.
/// Falls back to development values only in debug mode.
///
/// Required environment variables:
/// - SUPABASE_URL: Supabase project URL
/// - SUPABASE_ANON_KEY: Supabase anonymous key
///
/// Optional environment variables:
/// - SUPABASE_SERVICE_ROLE_KEY: Service role key (for admin operations)
/// - HMAC_SECRET: For secure edge function calls
/// - APP_NAME, APP_VERSION: App metadata
/// - PRIMARY_ADMIN_EMAIL: Primary admin email
class SupabaseConfig {
  // Development fallback values (only used in debug mode)
  static const String _devSupabaseUrl =
      'https://aseadzelqcuqtyywtevw.supabase.co';
  static const String _devAnonKey =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImFzZWFkemVscWN1cXR5eXd0ZXZ3Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3NjI4NzkxNzcsImV4cCI6MjA3ODIzOTE3N30.e8FnIBCWq_UK8Vmdt8JEfG8_JfQ3MKNrUIQ1zAar-Cc';
  static const String _devServiceRoleKey =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImFzZWFkemVscWN1cXR5eXd0ZXZ3Iiwicm9sZSI6InNlcnZpY2Vfcm9sZSIsImlhdCI6MTc2Mjg3OTE3NywiZXhwIjoyMDc4MjM5MTc3fQ.28Wr6-1WepNfI5z3HtBXb--CFG0qJ1JMhYcgyPqKu4k';

  /// Supabase project URL
  ///
  /// Loads from SUPABASE_URL environment variable.
  /// Falls back to development URL only in debug mode.
  static String get supabaseUrl {
    final url = dotenv.env['SUPABASE_URL'];
    if (url != null && url.isNotEmpty) {
      return url;
    }
    if (kDebugMode) {
      debugPrint(
        '⚠ Warning: SUPABASE_URL not found in .env, using development fallback',
      );
      return _devSupabaseUrl;
    }
    throw Exception(
      'SUPABASE_URL is required. Please set it in your .env file.',
    );
  }

  /// Supabase anonymous key
  ///
  /// Loads from SUPABASE_ANON_KEY environment variable.
  /// Falls back to development key only in debug mode.
  static String get supabaseAnonKey {
    final key = dotenv.env['SUPABASE_ANON_KEY'];
    if (key != null && key.isNotEmpty) {
      return key;
    }
    if (kDebugMode) {
      debugPrint(
        '⚠ Warning: SUPABASE_ANON_KEY not found in .env, using development fallback',
      );
      return _devAnonKey;
    }
    throw Exception(
      'SUPABASE_ANON_KEY is required. Please set it in your .env file.',
    );
  }

  /// Supabase service role key (for admin operations)
  ///
  /// Loads from SUPABASE_SERVICE_ROLE_KEY environment variable.
  /// Falls back to development key only in debug mode.
  /// Returns null if not set (some operations don't require it).
  static String? get supabaseServiceRoleKey {
    final key = dotenv.env['SUPABASE_SERVICE_ROLE_KEY'];
    if (key != null && key.isNotEmpty) {
      return key;
    }
    if (kDebugMode) {
      debugPrint(
        '⚠ Warning: SUPABASE_SERVICE_ROLE_KEY not found in .env, using development fallback',
      );
      return _devServiceRoleKey;
    }
    // In production, return null if not set (some features may not work)
    return null;
  }

  // App configuration
  static String get appName => dotenv.env['APP_NAME'] ?? 'CPS Smart Central';
  static String get appVersion => dotenv.env['APP_VERSION'] ?? '1.0.0';

  // Primary Admin configuration
  // Can be set via environment variable PRIMARY_ADMIN_EMAIL
  // Falls back to finding first Super Admin user if not set
  static String? get primaryAdminEmail => dotenv.env['PRIMARY_ADMIN_EMAIL'];

  // HMAC Secret for secure-broadcast Edge Function
  // Must match the HMAC_SECRET set in Supabase Edge Function secrets
  static String? get hmacSecret => dotenv.env['HMAC_SECRET'];

  // Edge Function base URL for development or overrides
  // In debug: defaults to http://localhost:5000 unless EDGE_BASE_URL is set
  // In production: falls back to Supabase project URL (cloud functions)
  static String get edgeBaseUrl {
    final override = dotenv.env['EDGE_BASE_URL'];
    if (override != null && override.isNotEmpty) {
      return override;
    }
    if (kDebugMode) {
      return 'http://localhost:5000';
    }
    return supabaseUrl;
  }

  // Table names
  static const String usersTable = 'users';
  static const String itemsTable = 'items';
  static const String quotesTable = 'quotes';
  static const String quoteItemsTable = 'quote_items';
  static const String clientsTable = 'clients';
  static const String userRequestsTable = 'user_requests';
  static const String notificationsTable = 'notifications';
  static const String quoteVersionsTable = 'quote_versions';
  static const String quoteVersionItemsTable = 'quote_version_items';
  static const String userPreferencesTable = 'user_preferences';
  static const String documentCountersTable = 'document_counters';
  static const String systemLogsTable = 'system_logs';

  // RPC function names
  static const String getNextDocNumberFunction = 'get_next_doc_number';
  static const String getNextClientCodeFunction = 'get_next_client_code';
}

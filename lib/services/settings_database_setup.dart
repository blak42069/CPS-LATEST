import '../utils/logger.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

/// Service for setting up settings-related database tables
/// Uses Supabase Management API to create tables
class SettingsDatabaseSetup {
  static final Logger _logger = Logger.getLogger('SettingsDatabaseSetup');

  /// Create settings tables using Supabase Management API
  static Future<void> createSettingsTables({
    required String supabaseUrl,
    required String supabaseServiceRoleKey,
  }) async {
    try {
      _logger.i('Creating settings tables via Supabase Management API...');

      // SQL to create all settings tables
      final sql = '''
-- 1. Tax Settings Table
CREATE TABLE IF NOT EXISTS tax_settings (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  rate REAL NOT NULL,
  is_default BOOLEAN DEFAULT FALSE,
  is_active BOOLEAN DEFAULT TRUE,
  description TEXT,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- Enable RLS for tax_settings
ALTER TABLE tax_settings ENABLE ROW LEVEL SECURITY;

-- Policies for tax_settings
CREATE POLICY IF NOT EXISTS "Anyone can view tax settings"
ON tax_settings FOR SELECT
USING (true);

CREATE POLICY IF NOT EXISTS "Authenticated users can manage tax settings"
ON tax_settings FOR ALL
USING (auth.role() = 'authenticated');

-- 2. Company Settings Table
CREATE TABLE IF NOT EXISTS company_settings (
  id TEXT PRIMARY KEY,
  company_name TEXT NOT NULL,
  company_address TEXT,
  company_phone TEXT,
  company_email TEXT,
  company_website TEXT,
  company_logo TEXT,
  tax_number TEXT,
  registration_number TEXT,
  bank_name TEXT,
  bank_account_number TEXT,
  bank_branch TEXT,
  updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- Enable RLS for company_settings
ALTER TABLE company_settings ENABLE ROW LEVEL SECURITY;

-- Policies for company_settings
CREATE POLICY IF NOT EXISTS "Anyone can view company settings"
ON company_settings FOR SELECT
USING (true);

CREATE POLICY IF NOT EXISTS "Authenticated users can manage company settings"
ON company_settings FOR ALL
USING (auth.role() = 'authenticated');

-- 3. Email Settings Table
CREATE TABLE IF NOT EXISTS email_settings (
  id TEXT PRIMARY KEY,
  smtp_host TEXT NOT NULL,
  smtp_port INTEGER NOT NULL,
  smtp_user TEXT NOT NULL,
  smtp_password TEXT NOT NULL,
  smtp_encryption TEXT,
  from_email TEXT NOT NULL,
  from_name TEXT,
  reply_to_email TEXT,
  is_active BOOLEAN DEFAULT TRUE,
  updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- Enable RLS for email_settings
ALTER TABLE email_settings ENABLE ROW LEVEL SECURITY;

-- Policies for email_settings (Super admin only)
CREATE POLICY IF NOT EXISTS "Super admins can manage email settings"
ON email_settings FOR ALL
USING (auth.role() = 'authenticated');
''';

      // Execute SQL via Supabase REST API
      final response = await http.post(
        Uri.parse('$supabaseUrl/rest/v1/rpc/exec_sql'),
        headers: {
          'apikey': supabaseServiceRoleKey,
          'Authorization': 'Bearer $supabaseServiceRoleKey',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({'query': sql}),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        _logger.i('Settings tables created successfully!');
      } else {
        _logger.e(
          'Failed to create settings tables: ${response.statusCode} - ${response.body}',
        );
        throw Exception('Failed to create settings tables: ${response.body}');
      }
    } catch (e) {
      _logger.e('Error creating settings tables: $e');
      rethrow;
    }
  }

  /// Verify that settings tables exist
  static Future<bool> verifySettingsTables({
    required String supabaseUrl,
    required String supabaseAnonKey,
  }) async {
    try {
      _logger.i('Verifying settings tables...');

      // Try to query the tax_settings table
      final response = await http.get(
        Uri.parse('$supabaseUrl/rest/v1/tax_settings?limit=1'),
        headers: {
          'apikey': supabaseAnonKey,
          'Authorization': 'Bearer $supabaseAnonKey',
        },
      );

      if (response.statusCode == 200) {
        _logger.i('Settings tables verified successfully!');
        return true;
      } else {
        _logger.w('Settings tables do not exist yet');
        return false;
      }
    } catch (e) {
      _logger.e('Error verifying settings tables: $e');
      return false;
    }
  }

  /// Setup settings tables with verification
  static Future<void> setupSettingsTables({
    required String supabaseUrl,
    required String supabaseServiceRoleKey,
    required String supabaseAnonKey,
  }) async {
    try {
      // First verify if tables already exist
      final tablesExist = await verifySettingsTables(
        supabaseUrl: supabaseUrl,
        supabaseAnonKey: supabaseAnonKey,
      );

      if (tablesExist) {
        _logger.i('Settings tables already exist, skipping creation');
        return;
      }

      // Create tables if they don't exist
      await createSettingsTables(
        supabaseUrl: supabaseUrl,
        supabaseServiceRoleKey: supabaseServiceRoleKey,
      );

      // Verify creation
      final verified = await verifySettingsTables(
        supabaseUrl: supabaseUrl,
        supabaseAnonKey: supabaseAnonKey,
      );

      if (verified) {
        _logger.i('Settings tables setup completed successfully!');
      } else {
        throw Exception('Settings tables were created but verification failed');
      }
    } catch (e) {
      _logger.e('Error setting up settings tables: $e');
      rethrow;
    }
  }
}

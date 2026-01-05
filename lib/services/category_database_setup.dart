import '../utils/logger.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

/// Service for setting up category-related database tables
/// Uses Supabase Management API to create tables
class CategoryDatabaseSetup {
  static final Logger _logger = Logger.getLogger('CategoryDatabaseSetup');

  /// Create categories and subcategories tables using Supabase Management API
  static Future<void> createCategoryTables({
    required String supabaseUrl,
    required String supabaseServiceRoleKey,
  }) async {
    try {
      _logger.i('Creating category tables via Supabase Management API...');

      // SQL to create both tables
      final sql = '''
-- Create categories table
CREATE TABLE IF NOT EXISTS categories (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL UNIQUE,
  description TEXT,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- Create subcategories table
CREATE TABLE IF NOT EXISTS subcategories (
  id TEXT PRIMARY KEY,
  category_id TEXT NOT NULL,
  name TEXT NOT NULL,
  description TEXT,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (category_id) REFERENCES categories(id) ON DELETE CASCADE
);

-- Create index for faster lookups
CREATE INDEX IF NOT EXISTS idx_subcategories_category_id 
ON subcategories(category_id);

-- Create unique constraint for subcategory names within a category
CREATE UNIQUE INDEX IF NOT EXISTS idx_subcategories_unique_name_per_category 
ON subcategories(category_id, name);

-- Enable Row Level Security
ALTER TABLE categories ENABLE ROW LEVEL SECURITY;
ALTER TABLE subcategories ENABLE ROW LEVEL SECURITY;

-- Create policies for categories (authenticated users can read, admins can modify)
CREATE POLICY IF NOT EXISTS "Anyone can view categories"
ON categories FOR SELECT
USING (true);

CREATE POLICY IF NOT EXISTS "Authenticated users can insert categories"
ON categories FOR INSERT
WITH CHECK (auth.role() = 'authenticated');

CREATE POLICY IF NOT EXISTS "Authenticated users can update categories"
ON categories FOR UPDATE
USING (auth.role() = 'authenticated');

CREATE POLICY IF NOT EXISTS "Authenticated users can delete categories"
ON categories FOR DELETE
USING (auth.role() = 'authenticated');

-- Create policies for subcategories
CREATE POLICY IF NOT EXISTS "Anyone can view subcategories"
ON subcategories FOR SELECT
USING (true);

CREATE POLICY IF NOT EXISTS "Authenticated users can insert subcategories"
ON subcategories FOR INSERT
WITH CHECK (auth.role() = 'authenticated');

CREATE POLICY IF NOT EXISTS "Authenticated users can update subcategories"
ON subcategories FOR UPDATE
USING (auth.role() = 'authenticated');

CREATE POLICY IF NOT EXISTS "Authenticated users can delete subcategories"
ON subcategories FOR DELETE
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
        _logger.i('Category tables created successfully!');
      } else {
        _logger.e(
          'Failed to create category tables: ${response.statusCode} - ${response.body}',
        );
        throw Exception('Failed to create category tables: ${response.body}');
      }
    } catch (e) {
      _logger.e('Error creating category tables: $e');
      rethrow;
    }
  }

  /// Verify that category tables exist
  static Future<bool> verifyCategoryTables({
    required String supabaseUrl,
    required String supabaseAnonKey,
  }) async {
    try {
      _logger.i('Verifying category tables...');

      // Try to query the categories table
      final response = await http.get(
        Uri.parse('$supabaseUrl/rest/v1/categories?limit=1'),
        headers: {
          'apikey': supabaseAnonKey,
          'Authorization': 'Bearer $supabaseAnonKey',
        },
      );

      if (response.statusCode == 200) {
        _logger.i('Category tables verified successfully!');
        return true;
      } else {
        _logger.w('Category tables do not exist yet');
        return false;
      }
    } catch (e) {
      _logger.e('Error verifying category tables: $e');
      return false;
    }
  }

  /// Setup category tables with verification
  static Future<void> setupCategoryTables({
    required String supabaseUrl,
    required String supabaseServiceRoleKey,
    required String supabaseAnonKey,
  }) async {
    try {
      // First verify if tables already exist
      final tablesExist = await verifyCategoryTables(
        supabaseUrl: supabaseUrl,
        supabaseAnonKey: supabaseAnonKey,
      );

      if (tablesExist) {
        _logger.i('Category tables already exist, skipping creation');
        return;
      }

      // Create tables if they don't exist
      await createCategoryTables(
        supabaseUrl: supabaseUrl,
        supabaseServiceRoleKey: supabaseServiceRoleKey,
      );

      // Verify creation
      final verified = await verifyCategoryTables(
        supabaseUrl: supabaseUrl,
        supabaseAnonKey: supabaseAnonKey,
      );

      if (verified) {
        _logger.i('Category tables setup completed successfully!');
      } else {
        throw Exception('Category tables were created but verification failed');
      }
    } catch (e) {
      _logger.e('Error setting up category tables: $e');
      rethrow;
    }
  }
}

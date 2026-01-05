import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/appearance_settings_model.dart';
import '../utils/logger.dart';

/// Service for managing user appearance settings
class AppearanceSettingsService {
  final SupabaseClient _supabase = Supabase.instance.client;
  static const String _tableName = 'appearance_settings';
  static final Logger _logger = Logger.getLogger('AppearanceSettingsService');

  /// Ensure the appearance_settings table exists
  Future<void> ensureTableExists() async {
    try {
      // Try to query the table to verify it exists
      await _supabase.from(_tableName).select('id').limit(1);
      // Table exists, check if schema needs migration
      await _migrateTableIfNeeded();
    } catch (e) {
      // Table doesn't exist, try to create it using exec function
      // If exec function doesn't exist, log a helpful error message
      try {
        await _createTable();
      } catch (createError) {
        _logger.e(
          'Failed to create appearance_settings table. '
          'Please run the migration: supabase/migrations/20251119000001_create_appearance_settings_table.sql '
          'in the Supabase SQL Editor. Error: $createError',
        );
        // Re-throw so calling code knows the table doesn't exist
        rethrow;
      }
    }
  }

  /// Migrate table schema if needed (fix color column types)
  /// This is a lightweight check - actual migration should be done via SQL editor
  Future<void> _migrateTableIfNeeded() async {
    // This method is a placeholder for future schema validation
    // If schema issues are detected, they'll be caught in saveSettings
    // and a helpful error message will be logged
  }

  /// Create the appearance_settings table
  Future<void> _createTable() async {
    const sql = '''
      -- Create appearance_settings table
      CREATE TABLE IF NOT EXISTS appearance_settings (
        id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
        user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
        theme_mode TEXT NOT NULL DEFAULT 'dark',
        primary_color TEXT NOT NULL DEFAULT '#FF9800',
        accent_color TEXT NOT NULL DEFAULT '#2196F3',
        font_size NUMERIC NOT NULL DEFAULT 14.0 CHECK (font_size >= 8.0 AND font_size <= 24.0),
        layout_density TEXT NOT NULL DEFAULT 'standard',
        created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
        updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
        UNIQUE(user_id)
      );
      
      -- Add check constraint if it doesn't exist (for existing tables)
      DO \$\$
      BEGIN
        IF NOT EXISTS (
          SELECT 1 FROM pg_constraint 
          WHERE conname = 'appearance_settings_font_size_check'
        ) THEN
          ALTER TABLE appearance_settings 
          ADD CONSTRAINT appearance_settings_font_size_check 
          CHECK (font_size >= 8.0 AND font_size <= 24.0);
        END IF;
      END \$\$;

      -- Create index on user_id
      CREATE INDEX IF NOT EXISTS idx_appearance_settings_user_id 
        ON appearance_settings(user_id);

      -- Enable RLS
      ALTER TABLE appearance_settings ENABLE ROW LEVEL SECURITY;

      -- Drop existing policies if they exist
      DROP POLICY IF EXISTS "Users can view their own appearance settings" ON appearance_settings;
      DROP POLICY IF EXISTS "Users can insert their own appearance settings" ON appearance_settings;
      DROP POLICY IF EXISTS "Users can update their own appearance settings" ON appearance_settings;
      DROP POLICY IF EXISTS "Users can delete their own appearance settings" ON appearance_settings;

      -- Create RLS policies
      CREATE POLICY "Users can view their own appearance settings"
        ON appearance_settings FOR SELECT
        USING (auth.uid() = user_id);

      CREATE POLICY "Users can insert their own appearance settings"
        ON appearance_settings FOR INSERT
        WITH CHECK (auth.uid() = user_id);

      CREATE POLICY "Users can update their own appearance settings"
        ON appearance_settings FOR UPDATE
        USING (auth.uid() = user_id);

      CREATE POLICY "Users can delete their own appearance settings"
        ON appearance_settings FOR DELETE
        USING (auth.uid() = user_id);

      -- Create updated_at trigger
      CREATE OR REPLACE FUNCTION update_appearance_settings_updated_at()
      RETURNS TRIGGER AS \$\$
      BEGIN
        NEW.updated_at = NOW();
        RETURN NEW;
      END;
      \$\$ LANGUAGE plpgsql;

      DROP TRIGGER IF EXISTS update_appearance_settings_updated_at_trigger ON appearance_settings;
      
      CREATE TRIGGER update_appearance_settings_updated_at_trigger
        BEFORE UPDATE ON appearance_settings
        FOR EACH ROW
        EXECUTE FUNCTION update_appearance_settings_updated_at();
    ''';

    // Try to use exec function if available
    try {
      await _supabase.rpc<Map<String, dynamic>>('exec', params: {'sql': sql});
    } catch (e) {
      // If exec function doesn't exist, provide helpful error message
      _logger.e(
        'exec RPC function not found. Please run the migration: '
        'supabase/migrations/20251119000002_create_exec_function.sql '
        'in the Supabase SQL Editor. Alternatively, run the appearance_settings table migration manually. '
        'Error: $e',
      );
      rethrow;
    }
  }

  /// Get appearance settings for a user
  Future<AppearanceSettings?> getSettings(String userId) async {
    try {
      await ensureTableExists();

      final response = await _supabase
          .from(_tableName)
          .select()
          .eq('user_id', userId)
          .maybeSingle();

      if (response == null) {
        return null;
      }

      return AppearanceSettings.fromJson(response);
    } catch (e) {
      _logger.e('Error getting appearance settings', e);
      return null;
    }
  }

  /// Get or create default settings for a user
  Future<AppearanceSettings> getOrCreateSettings(String userId) async {
    try {
      final existing = await getSettings(userId);
      if (existing != null) {
        return existing;
      }

      // Create default settings
      final defaultSettings = AppearanceSettings.defaultSettings(userId);
      await saveSettings(defaultSettings);

      // Fetch the created settings
      final created = await getSettings(userId);
      return created ?? defaultSettings;
    } catch (e) {
      _logger.e('Error getting or creating appearance settings', e);
      return AppearanceSettings.defaultSettings(userId);
    }
  }

  /// Save appearance settings
  Future<bool> saveSettings(AppearanceSettings settings) async {
    try {
      await ensureTableExists();

      final data = settings.toJson();

      // Validate and clamp font_size to valid range (8.0 - 24.0)
      final fontSize = data['font_size'] as double? ?? 14.0;
      data['font_size'] = fontSize.clamp(8.0, 24.0);

      // Ensure color values are strings (not integers)
      if (data['primary_color'] is! String) {
        data['primary_color'] = data['primary_color'].toString();
      }
      if (data['accent_color'] is! String) {
        data['accent_color'] = data['accent_color'].toString();
      }

      // Use upsert to handle both insert and update in one operation
      // This is more reliable and handles race conditions better
      // .single() will throw if no rows are affected, so we don't need to check
      await _supabase
          .from(_tableName)
          .upsert(data, onConflict: 'user_id')
          .select()
          .single();

      _logger.i(
        'Successfully saved appearance settings for user ${settings.userId}',
      );

      return true;
    } catch (e) {
      _logger.e('Error saving appearance settings', e);
      final errorString = e.toString();

      // If error is due to schema mismatch, provide helpful error message
      if (errorString.contains('integer') || errorString.contains('22P02')) {
        _logger.e(
          'Schema mismatch detected: color columns are INTEGER but should be TEXT. '
          'Please run this SQL in Supabase SQL Editor to fix:\n'
          'ALTER TABLE appearance_settings ALTER COLUMN primary_color TYPE TEXT USING primary_color::text; '
          'ALTER TABLE appearance_settings ALTER COLUMN accent_color TYPE TEXT USING accent_color::text;',
        );
      }

      // If error is due to layout_density constraint violation
      if (errorString.contains('layout_density_check')) {
        _logger.e(
          'Layout density constraint violation: layout_density must be one of: compact, standard, comfortable. '
          'Fixing value to match database constraint.',
        );
        // Try again with valid layout_density value
        try {
          final fixedData = settings.toJson();

          // Ensure layout_density is valid
          final layoutDensity =
              fixedData['layout_density'] as String? ?? 'standard';
          if (layoutDensity != 'compact' &&
              layoutDensity != 'standard' &&
              layoutDensity != 'comfortable') {
            fixedData['layout_density'] = 'standard';
          }

          // Also ensure font_size is valid
          final fontSize = (fixedData['font_size'] as num?)?.toDouble() ?? 14.0;
          fixedData['font_size'] = fontSize.clamp(8.0, 24.0);

          // Ensure color values are strings
          if (fixedData['primary_color'] is! String) {
            fixedData['primary_color'] = fixedData['primary_color'].toString();
          }
          if (fixedData['accent_color'] is! String) {
            fixedData['accent_color'] = fixedData['accent_color'].toString();
          }

          // .single() will throw if no rows are affected, so we don't need to check
          await _supabase
              .from(_tableName)
              .upsert(fixedData, onConflict: 'user_id')
              .select()
              .single();

          _logger.i(
            'Successfully saved appearance settings on retry for user ${settings.userId}',
          );
          return true;
        } catch (retryError) {
          _logger.e('Error retrying with fixed layout_density', retryError);
        }
      }

      // If error is due to font_size constraint violation
      if (errorString.contains('font_size_check')) {
        _logger.e(
          'Font size constraint violation: font_size must be between 8.0 and 24.0. '
          'The value has been clamped to valid range. If this persists, please check the database constraint.',
        );
        // Try again with clamped value using upsert
        try {
          final clampedData = settings.toJson();
          final fontSize =
              (clampedData['font_size'] as num?)?.toDouble() ?? 14.0;
          clampedData['font_size'] = fontSize.clamp(8.0, 24.0);

          // Ensure color values are strings
          if (clampedData['primary_color'] is! String) {
            clampedData['primary_color'] = clampedData['primary_color']
                .toString();
          }
          if (clampedData['accent_color'] is! String) {
            clampedData['accent_color'] = clampedData['accent_color']
                .toString();
          }

          // .single() will throw if no rows are affected, so we don't need to check
          await _supabase
              .from(_tableName)
              .upsert(clampedData, onConflict: 'user_id')
              .select()
              .single();

          _logger.i(
            'Successfully saved appearance settings on retry for user ${settings.userId}',
          );
          return true;
        } catch (retryError) {
          _logger.e('Error retrying with clamped font_size', retryError);
        }
      }

      return false;
    }
  }

  /// Reset settings to default
  Future<bool> resetToDefault(String userId) async {
    try {
      await ensureTableExists();

      final defaultSettings = AppearanceSettings.defaultSettings(userId);
      return await saveSettings(defaultSettings);
    } catch (e) {
      _logger.e('Error resetting appearance settings', e);
      return false;
    }
  }

  /// Delete appearance settings
  Future<bool> deleteSettings(String userId) async {
    try {
      await ensureTableExists();

      await _supabase.from(_tableName).delete().eq('user_id', userId);

      return true;
    } catch (e) {
      _logger.e('Error deleting appearance settings', e);
      return false;
    }
  }

  /// Get all appearance settings (Super Admin only)
  Future<List<AppearanceSettings>> getAllSettings() async {
    try {
      await ensureTableExists();

      final response = await _supabase
          .from(_tableName)
          .select()
          .order('created_at', ascending: false);

      return (response as List<dynamic>)
          .map(
            (json) => AppearanceSettings.fromJson(json as Map<String, dynamic>),
          )
          .toList();
    } catch (e) {
      _logger.e('Error getting all appearance settings', e);
      return [];
    }
  }
}

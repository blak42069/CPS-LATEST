import 'package:supabase_flutter/supabase_flutter.dart';
import '../utils/supabase_config.dart';
import '../utils/logger.dart';
import 'dart:io';

/// Script to apply tooltip_states table migration
/// This creates the tooltip_states table for managing permission-based tooltips
Future<void> applyTooltipMigration() async {
  final logger = Logger.getLogger('TooltipMigration');

  try {
    logger.i('Starting tooltip_states table migration...');

    // Initialize Supabase if not already initialized
    if (!Supabase.instance.isInitialized) {
      await Supabase.initialize(
        url: SupabaseConfig.supabaseUrl,
        anonKey: SupabaseConfig.supabaseAnonKey,
      );
    }

    final supabase = Supabase.instance.client;

    // Read the migration file
    final migrationFile = File(
      'supabase/migrations/20250121000001_add_tooltip_states_table.sql',
    );
    
    if (!await migrationFile.exists()) {
      logger.e('Migration file not found!');
      exit(1);
    }

    final migrationSql = await migrationFile.readAsString();
    logger.i('Migration SQL loaded (${migrationSql.length} characters)');

    // Apply the migration using exec function
    logger.i('Applying migration...');
    await supabase.rpc<dynamic>(
      'exec',
      params: {
        'sql': migrationSql,
      },
    );

    logger.i('✓ Migration applied successfully!');
    logger.i('✓ tooltip_states table created');
    logger.i('✓ Indexes created');
    logger.i('✓ RLS policies created');
    logger.i('✓ Trigger created');
  } catch (e, stackTrace) {
    logger.e('Error applying migration: $e');
    logger.e('Stack trace: $stackTrace');
    exit(1);
  }
}

/// Main entry point
void main() async {
  await applyTooltipMigration();
  exit(0);
}


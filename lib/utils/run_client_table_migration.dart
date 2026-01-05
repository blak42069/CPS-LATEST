import 'package:flutter/foundation.dart';
import 'db_setup.dart';
import 'logger.dart';

/// Utility class to run client table migration
/// This is a legacy class for compatibility with older code
/// In local DB mode, migrations are handled automatically by DbSetupLocal
class RunClientTableMigration {
  static final Logger _logger = Logger.getLogger('RunClientTableMigration');

  /// Run the client table migration
  /// Returns true if successful, false otherwise
  static Future<bool> run() async {
    try {
      _logger.i('Running client table migration (local DB mode)');

      // In local DB mode, ensure the database is initialized
      await DbSetup.initialize();

      _logger.i('Client table migration completed successfully');
      return true;
    } catch (e) {
      _logger.e('Error running client table migration: $e');
      if (kDebugMode) {
        print('Error running client table migration: $e');
      }
      return false;
    }
  }
}

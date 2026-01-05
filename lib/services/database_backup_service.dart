import 'dart:convert';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../utils/logger.dart';

/// Service for database backup and restore operations
class DatabaseBackupService {
  static final Logger _logger = Logger.getLogger('DatabaseBackupService');
  late final SupabaseClient _supabase;

  void _initializeClient() {
    _supabase = Supabase.instance.client;
  }

  // Tables to backup
  static const List<String> _tables = [
    'users',
    'clients',
    'items',
    'quotes',
    'quote_items',
    'categories',
    'subcategories',
    'tax_settings',
    'company_settings',
    'email_settings',
    'notifications',
    'user_requests',
  ];

  /// Export database to JSON file
  Future<void> exportDatabase() async {
    try {
      _logger.i('Starting database export...');
      _initializeClient();

      final Map<String, dynamic> backup = {
        'version': '1.0',
        'timestamp': DateTime.now().toIso8601String(),
        'tables': <String, dynamic>{},
      };

      // Export each table
      for (final table in _tables) {
        try {
          final data = await _supabase.from(table).select();
          backup['tables'][table] = data;
          _logger.i('Exported $table: ${(data as List).length} records');
        } catch (e) {
          _logger.w('Could not export table $table: $e');
          backup['tables'][table] = <dynamic>[];
        }
      }

      // Convert to JSON
      final jsonString = const JsonEncoder.withIndent('  ').convert(backup);
      final bytes = utf8.encode(jsonString);

      // Save file
      final fileName =
          'cps_backup_${DateTime.now().millisecondsSinceEpoch}.json';

      final savePath = await getSaveLocation(
        suggestedName: fileName,
        acceptedTypeGroups: [
          const XTypeGroup(label: 'JSON Files', extensions: ['json']),
        ],
      );

      if (savePath != null) {
        final xFile = XFile.fromData(
          Uint8List.fromList(bytes),
          name: fileName,
          mimeType: 'application/json',
        );
        await xFile.saveTo(savePath.path);
        _logger.i('Database exported successfully: ${savePath.path}');
      }
    } catch (e) {
      _logger.e('Error exporting database: $e');
      rethrow;
    }
  }

  /// Import database from JSON file
  Future<Map<String, int>> importDatabase() async {
    try {
      _logger.i('Starting database import...');

      // Pick file
      final XTypeGroup typeGroup = XTypeGroup(
        label: 'JSON Files',
        extensions: ['json'],
      );

      final XFile? file = await openFile(acceptedTypeGroups: [typeGroup]);

      if (file == null) {
        throw Exception('No file selected');
      }

      // Read file
      final bytes = await file.readAsBytes();
      final jsonString = utf8.decode(bytes);
      final Map<String, dynamic> backup =
          jsonDecode(jsonString) as Map<String, dynamic>;

      // Validate backup
      if (!backup.containsKey('version') || !backup.containsKey('tables')) {
        throw Exception('Invalid backup file format');
      }

      _initializeClient();
      final Map<String, int> results = {};

      // Import each table
      final tables = backup['tables'] as Map<String, dynamic>;
      for (final entry in tables.entries) {
        final tableName = entry.key;
        final records = entry.value as List<dynamic>;

        try {
          int imported = 0;
          for (final record in records) {
            try {
              // Check if record exists
              final id = record['id'];
              final existing = await _supabase
                  .from(tableName)
                  .select()
                  .eq('id', id.toString())
                  .maybeSingle();

              if (existing == null) {
                // Insert new record
                await _supabase
                    .from(tableName)
                    .insert(record as Map<String, dynamic>);
                imported++;
              } else {
                // Update existing record
                await _supabase
                    .from(tableName)
                    .update(record as Map<String, dynamic>)
                    .eq('id', id.toString());
                imported++;
              }
            } catch (e) {
              _logger.w('Error importing record in $tableName: $e');
            }
          }
          results[tableName] = imported;
          _logger.i('Imported $tableName: $imported records');
        } catch (e) {
          _logger.e('Error importing table $tableName: $e');
          results[tableName] = 0;
        }
      }

      _logger.i('Database import completed');
      return results;
    } catch (e) {
      _logger.e('Error importing database: $e');
      rethrow;
    }
  }

  /// Get database statistics
  Future<Map<String, int>> getDatabaseStats() async {
    try {
      _initializeClient();
      final Map<String, int> stats = {};

      for (final table in _tables) {
        try {
          final data = await _supabase.from(table).select();
          stats[table] = (data as List).length;
        } catch (e) {
          stats[table] = 0;
        }
      }

      return stats;
    } catch (e) {
      _logger.e('Error getting database stats: $e');
      rethrow;
    }
  }
}

import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'storage_provider.dart';
import '../../utils/supabase_config.dart';
import '../../utils/logger.dart';

/// Local SQLite storage provider for offline operations
class LocalStorageProvider implements StorageProvider {
  static final Logger _logger = Logger.getLogger('LocalStorageProvider');
  static Database? _database;
  static const String _databaseName = 'cps_offline.db';
  static const int _databaseVersion = 1;

  bool _initialized = false;

  @override
  Future<void> initialize() async {
    // Skip initialization on web platform as path_provider doesn't work there
    if (kIsWeb) {
      _logger.w('Local storage provider not available on web platform');
      _initialized = false;
      return;
    }

    if (_initialized && _database != null) {
      _logger.i('Local storage provider already initialized');
      return;
    }

    try {
      final dbPath = await _getDatabasePath();
      _database = await openDatabase(
        dbPath,
        version: _databaseVersion,
        onCreate: _onCreate,
        onUpgrade: _onUpgrade,
      );
      _initialized = true;
      _logger.i('Local storage provider initialized successfully');
    } catch (e, stackTrace) {
      _logger.e('Error initializing local storage: $e');
      _logger.e('Stack trace: $stackTrace');
      // Don't rethrow on web - just mark as not initialized
      if (kIsWeb) {
        _initialized = false;
        return;
      }
      rethrow;
    }
  }

  /// Get database file path
  Future<String> _getDatabasePath() async {
    if (kIsWeb) {
      throw UnsupportedError('Local storage not supported on web platform');
    }
    final directory = await getApplicationDocumentsDirectory();
    return join(directory.path, _databaseName);
  }

  /// Create database tables
  Future<void> _onCreate(Database db, int version) async {
    _logger.i('Creating local database tables...');
    
    // Create quotes table
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ${SupabaseConfig.quotesTable} (
        id TEXT PRIMARY KEY,
        doc_number TEXT NOT NULL,
        cust_code TEXT,
        date TEXT NOT NULL,
        client_name TEXT,
        client_address TEXT,
        delivery_address TEXT,
        created_by_user_name TEXT,
        created_by_user_id TEXT,
        discount REAL DEFAULT 0,
        remarks TEXT,
        document_type TEXT NOT NULL,
        client_vat_number TEXT,
        client_location TEXT,
        client_contact_first_name TEXT,
        client_contact_last_name TEXT,
        client_contact_phone TEXT,
        client_contact_email TEXT,
        surveyor_name TEXT,
        surveyor_email TEXT,
        preparer_name TEXT,
        preparer_phone TEXT,
        preparer_email TEXT,
        include_survey_section INTEGER DEFAULT 0,
        include_survey_phone INTEGER DEFAULT 0,
        include_preparer_phone INTEGER DEFAULT 0,
        terms_and_conditions TEXT,
        same_delivery_as_invoice INTEGER DEFAULT 1,
        delivery_contact_person TEXT,
        delivery_contact_phone TEXT,
        delivery_contact_email TEXT,
        survey_completed_by_me INTEGER DEFAULT 0,
        survey_completed_by_name TEXT,
        survey_completed_by_email TEXT,
        survey_completed_by_phone TEXT,
        template_id TEXT,
        status TEXT DEFAULT 'pending',
        synced INTEGER DEFAULT 0,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    // Create quote_items table
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ${SupabaseConfig.quoteItemsTable} (
        id TEXT PRIMARY KEY,
        quote_id TEXT NOT NULL,
        item_code TEXT NOT NULL,
        description TEXT NOT NULL,
        quantity INTEGER NOT NULL,
        unit_price REAL NOT NULL,
        profit_margin_percentage REAL DEFAULT 0,
        total REAL NOT NULL,
        synced INTEGER DEFAULT 0,
        created_at TEXT NOT NULL,
        FOREIGN KEY (quote_id) REFERENCES ${SupabaseConfig.quotesTable}(id) ON DELETE CASCADE
      )
    ''');

    // Create users table for offline authentication
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ${SupabaseConfig.usersTable} (
        id TEXT PRIMARY KEY,
        email TEXT NOT NULL,
        first_name TEXT NOT NULL,
        last_name TEXT NOT NULL,
        pin TEXT NOT NULL,
        is_admin INTEGER DEFAULT 0,
        is_active INTEGER DEFAULT 1,
        is_locked INTEGER DEFAULT 0,
        locked_until TEXT,
        failed_attempts INTEGER DEFAULT 0,
        auth_id TEXT,
        contact_number TEXT,
        profile_picture TEXT,
        synced INTEGER DEFAULT 0,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    // Create items table
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ${SupabaseConfig.itemsTable} (
        id TEXT PRIMARY KEY,
        supplier_code TEXT NOT NULL,
        supplier_name TEXT,
        description TEXT NOT NULL,
        unit_price REAL NOT NULL,
        added_by_user_name TEXT,
        added_by_user_pin TEXT,
        images TEXT,
        model_number TEXT,
        no_model_number INTEGER DEFAULT 0,
        manufacturer_url TEXT,
        in_stock_with_us INTEGER DEFAULT 0,
        in_stock_with_supplier INTEGER DEFAULT 0,
        synced INTEGER DEFAULT 0,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    // Create sync_queue table for pending operations
    await db.execute('''
      CREATE TABLE IF NOT EXISTS sync_queue (
        id TEXT PRIMARY KEY,
        operation_type TEXT NOT NULL,
        table_name TEXT NOT NULL,
        data TEXT NOT NULL,
        created_at TEXT NOT NULL,
        retry_count INTEGER DEFAULT 0,
        last_error TEXT
      )
    ''');

    // Create indexes
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_quotes_synced 
      ON ${SupabaseConfig.quotesTable}(synced)
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_quote_items_quote_id 
      ON ${SupabaseConfig.quoteItemsTable}(quote_id)
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_items_synced 
      ON ${SupabaseConfig.itemsTable}(synced)
    ''');

    _logger.i('Local database tables created successfully');
  }

  /// Handle database upgrades
  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    _logger.i('Upgrading local database from version $oldVersion to $newVersion');
    // Add upgrade logic here if needed
  }

  @override
  Future<Map<String, dynamic>> insert(String table, Map<String, dynamic> data) async {
    if (!_initialized || _database == null) {
      await initialize();
    }

    try {
      // Add timestamps if not present
      final now = DateTime.now().toIso8601String();
      data['created_at'] = data['created_at'] ?? now;
      data['updated_at'] = data['updated_at'] ?? now;
      
      // Mark as not synced for offline operations
      data['synced'] = 0;

      // Convert nested objects to JSON strings
      final processedData = _processDataForStorage(data);

      // If ID is not provided, generate one
      if (!processedData.containsKey('id') || processedData['id'] == null) {
        processedData['id'] = const Uuid().v4();
      }

      await _database!.insert(table, processedData);
      
      // Return the inserted data with the ID
      final result = Map<String, dynamic>.from(processedData);
      
      _logger.d('Inserted record into $table with ID: ${result['id']}');
      return result;
    } catch (e, stackTrace) {
      _logger.e('Error inserting into $table: $e');
      _logger.e('Stack trace: $stackTrace');
      rethrow;
    }
  }

  @override
  Future<List<Map<String, dynamic>>> select(
    String table, {
    Map<String, dynamic>? equalTo,
    String? orderBy,
    bool descending = false,
    int? limit,
    int? offset,
  }) async {
    if (!_initialized || _database == null) {
      await initialize();
    }

    try {
      var query = 'SELECT * FROM $table';
      final whereArgs = <dynamic>[];
      final whereClauses = <String>[];

      if (equalTo != null && equalTo.isNotEmpty) {
        for (final entry in equalTo.entries) {
          whereClauses.add('${entry.key} = ?');
          whereArgs.add(entry.value);
        }
      }

      if (whereClauses.isNotEmpty) {
        query += ' WHERE ${whereClauses.join(' AND ')}';
      }

      if (orderBy != null) {
        query += ' ORDER BY $orderBy ${descending ? 'DESC' : 'ASC'}';
      }

      if (limit != null) {
        query += ' LIMIT $limit';
        if (offset != null) {
          query += ' OFFSET $offset';
        }
      }

      final results = await _database!.rawQuery(query, whereArgs);
      
      // Convert JSON strings back to objects
      return results.map((row) => _processDataFromStorage(row)).toList();
    } catch (e, stackTrace) {
      _logger.e('Error selecting from $table: $e');
      _logger.e('Stack trace: $stackTrace');
      rethrow;
    }
  }

  @override
  Future<Map<String, dynamic>?> selectSingle(
    String table, {
    required Map<String, dynamic> equalTo,
  }) async {
    final results = await select(table, equalTo: equalTo, limit: 1);
    return results.isNotEmpty ? results.first : null;
  }

  @override
  Future<int> update(
    String table,
    Map<String, dynamic> data, {
    required Map<String, dynamic> equalTo,
  }) async {
    if (!_initialized || _database == null) {
      await initialize();
    }

    try {
      // Update timestamp
      data['updated_at'] = DateTime.now().toIso8601String();
      
      // Mark as not synced if updating
      data['synced'] = 0;

      // Convert nested objects to JSON strings
      final processedData = _processDataForStorage(data);

      final whereClauses = <String>[];
      final whereArgs = <dynamic>[];

      for (final entry in equalTo.entries) {
        whereClauses.add('${entry.key} = ?');
        whereArgs.add(entry.value);
      }

      final where = whereClauses.join(' AND ');
      final count = await _database!.update(
        table,
        processedData,
        where: where,
        whereArgs: whereArgs,
      );

      _logger.d('Updated $count record(s) in $table');
      return count;
    } catch (e, stackTrace) {
      _logger.e('Error updating $table: $e');
      _logger.e('Stack trace: $stackTrace');
      rethrow;
    }
  }

  @override
  Future<int> delete(String table, {required Map<String, dynamic> equalTo}) async {
    if (!_initialized || _database == null) {
      await initialize();
    }

    try {
      final whereClauses = <String>[];
      final whereArgs = <dynamic>[];

      for (final entry in equalTo.entries) {
        whereClauses.add('${entry.key} = ?');
        whereArgs.add(entry.value);
      }

      final where = whereClauses.join(' AND ');
      final count = await _database!.delete(
        table,
        where: where,
        whereArgs: whereArgs,
      );

      _logger.d('Deleted $count record(s) from $table');
      return count;
    } catch (e, stackTrace) {
      _logger.e('Error deleting from $table: $e');
      _logger.e('Stack trace: $stackTrace');
      rethrow;
    }
  }

  @override
  Future<dynamic> rpc(String functionName, Map<String, dynamic> params) async {
    // RPC calls are not supported in local storage
    // These will need to be queued for sync
    _logger.w('RPC calls not supported in local storage. Function: $functionName');
    throw UnimplementedError('RPC calls are not supported in local storage');
  }

  @override
  Future<bool> isAvailable() async {
    return _initialized && _database != null;
  }

  @override
  Future<List<Map<String, dynamic>>> insertBatch(
    String table,
    List<Map<String, dynamic>> dataList,
  ) async {
    if (!_initialized || _database == null) {
      await initialize();
    }

    try {
      final batch = _database!.batch();
      final now = DateTime.now().toIso8601String();
      final results = <Map<String, dynamic>>[];

      for (final data in dataList) {
        data['created_at'] = data['created_at'] ?? now;
        data['updated_at'] = data['updated_at'] ?? now;
        data['synced'] = 0;

        final processedData = _processDataForStorage(data);
        batch.insert(table, processedData);
        results.add(Map<String, dynamic>.from(processedData));
      }

      await batch.commit(noResult: false);
      _logger.d('Batch inserted ${dataList.length} records into $table');
      return results;
    } catch (e, stackTrace) {
      _logger.e('Error batch inserting into $table: $e');
      _logger.e('Stack trace: $stackTrace');
      rethrow;
    }
  }

  /// Process data for storage (convert complex types to JSON strings)
  Map<String, dynamic> _processDataForStorage(Map<String, dynamic> data) {
    final processed = <String, dynamic>{};
    
    for (final entry in data.entries) {
      final value = entry.value;
      if (value == null) {
        processed[entry.key] = null;
      } else if (value is List) {
        // Convert lists to JSON strings
        processed[entry.key] = value.map((e) => e.toString()).join(',');
      } else if (value is Map) {
        // Convert maps to JSON strings
        processed[entry.key] = value.toString();
      } else {
        processed[entry.key] = value;
      }
    }
    
    return processed;
  }

  /// Process data from storage (convert JSON strings back to objects)
  Map<String, dynamic> _processDataFromStorage(Map<String, dynamic> data) {
    final processed = <String, dynamic>{};
    
    for (final entry in data.entries) {
      final value = entry.value;
      if (value is String && value.startsWith('[') && value.endsWith(']')) {
        // Try to parse as list
        try {
          processed[entry.key] = value.split(',').map((e) => e.trim()).toList();
        } catch (e) {
          processed[entry.key] = value;
        }
      } else {
        processed[entry.key] = value;
      }
    }
    
    return processed;
  }

  /// Get all unsynced records from a table
  Future<List<Map<String, dynamic>>> getUnsyncedRecords(String table) async {
    return await select(table, equalTo: {'synced': 0});
  }

  /// Mark records as synced
  Future<void> markAsSynced(String table, List<String> ids) async {
    if (!_initialized || _database == null) {
      await initialize();
    }

    try {
      final batch = _database!.batch();
      for (final id in ids) {
        batch.update(
          table,
          {'synced': 1, 'updated_at': DateTime.now().toIso8601String()},
          where: 'id = ?',
          whereArgs: [id],
        );
      }
      await batch.commit();
      _logger.d('Marked ${ids.length} record(s) as synced in $table');
    } catch (e, stackTrace) {
      _logger.e('Error marking records as synced: $e');
      _logger.e('Stack trace: $stackTrace');
      rethrow;
    }
  }

  /// Close database connection
  Future<void> close() async {
    if (_database != null) {
      await _database!.close();
      _database = null;
      _initialized = false;
      _logger.i('Local storage database closed');
    }
  }
}


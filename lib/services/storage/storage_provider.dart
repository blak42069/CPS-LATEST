/// Abstract interface for storage operations
/// This interface defines the common operations that all storage providers must implement
abstract class StorageProvider {
  /// Initialize the storage provider
  Future<void> initialize();

  /// Insert a record into a table
  /// Returns the inserted record with any generated IDs
  Future<Map<String, dynamic>> insert(String table, Map<String, dynamic> data);

  /// Select records from a table
  /// Returns a list of records that match the query
  Future<List<Map<String, dynamic>>> select(
    String table, {
    Map<String, dynamic>? equalTo,
    String? orderBy,
    bool descending = false,
    int? limit,
    int? offset,
  });

  /// Select a single record from a table
  /// Returns the record or null if not found
  Future<Map<String, dynamic>?> selectSingle(
    String table, {
    required Map<String, dynamic> equalTo,
  });

  /// Update records in a table
  /// Returns the number of records updated
  Future<int> update(
    String table,
    Map<String, dynamic> data, {
    required Map<String, dynamic> equalTo,
  });

  /// Delete records from a table
  /// Returns the number of records deleted
  Future<int> delete(String table, {required Map<String, dynamic> equalTo});

  /// Call a remote procedure (database function)
  /// Returns the result of the function call
  Future<dynamic> rpc(String functionName, Map<String, dynamic> params);

  /// Check if the storage provider is available
  Future<bool> isAvailable();

  /// Batch insert multiple records at once (optional - more efficient than individual inserts)
  /// Returns list of inserted records with generated IDs
  /// If not implemented, falls back to individual inserts
  Future<List<Map<String, dynamic>>> insertBatch(
    String table,
    List<Map<String, dynamic>> dataList,
  ) async {
    // Default implementation: fall back to individual inserts
    final results = <Map<String, dynamic>>[];
    for (final data in dataList) {
      final result = await insert(table, data);
      results.add(result);
    }
    return results;
  }
}

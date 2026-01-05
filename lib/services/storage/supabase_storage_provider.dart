import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:async';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'storage_provider.dart';
import '../../utils/supabase_config.dart';
import '../../utils/logger.dart';

/// Supabase storage provider implementation using REST API
class SupabaseStorageProvider implements StorageProvider {
  static final Logger _logger = Logger.getLogger('SupabaseStorageProvider');

  // Static flag to track global Supabase initialization
  static bool _supabaseGloballyInitialized = false;

  late String _supabaseUrl;
  late String _anonKey;
  late SupabaseClient _supabase;
  bool _initialized = false;

  // Retry configuration
  static const int _maxRetries = 3;
  static const Duration _baseRetryDelay = Duration(milliseconds: 500);

  @override
  Future<void> initialize() async {
    if (_initialized) {
      _logger.i('Supabase provider already initialized');
      return;
    }

    try {
      _supabaseUrl = SupabaseConfig.supabaseUrl;
      _anonKey = SupabaseConfig.supabaseAnonKey;

      // Validate configuration
      if (_supabaseUrl.isEmpty || _anonKey.isEmpty) {
        throw Exception(
          'Supabase URL or Anon Key is empty. Please check your configuration.',
        );
      }

      // Initialize Supabase only once globally
      if (!_supabaseGloballyInitialized) {
        _logger.i('Initializing Supabase with URL: $_supabaseUrl');
        await Supabase.initialize(url: _supabaseUrl, anonKey: _anonKey);
        _supabaseGloballyInitialized = true;
        _logger.i('Supabase initialized via Supabase.initialize()');
      } else {
        _logger.i('Supabase already initialized globally, reusing instance');
      }

      _supabase = Supabase.instance.client;
      _initialized = true;
      _logger.i('Supabase provider initialized successfully');

      // Verify connection by checking auth state
      try {
        final session = _supabase.auth.currentSession;
        _logger.i(
          'Supabase client ready. Current session: ${session != null ? "authenticated" : "not authenticated"}',
        );
      } catch (e) {
        _logger.w('Could not check auth state during initialization: $e');
        // This is not critical, continue initialization
      }
    } catch (e, stackTrace) {
      _logger.e('Error initializing Supabase: $e');
      _logger.e('Stack trace: $stackTrace');
      rethrow;
    }
  }

  /// Build the REST API URL for a table
  String _buildUrl(String table, {Map<String, dynamic>? query}) {
    String url = '$_supabaseUrl/rest/v1/$table';
    if (query != null && query.isNotEmpty) {
      final params = query.entries
          .map((e) => '${e.key}=eq.${Uri.encodeComponent(e.value.toString())}')
          .join('&');
      url += '?$params';
    }
    return url;
  }

  /// Get common headers for API requests
  /// Includes JWT token if user is authenticated, otherwise uses anon key
  /// Automatically refreshes token if expired
  Future<Map<String, String>> _getHeaders({bool refreshToken = false}) async {
    final headers = {'Content-Type': 'application/json', 'apikey': _anonKey};

    try {
      // Refresh token if requested or if session is close to expiring
      if (refreshToken) {
        await _refreshTokenIfNeeded();
      }

      // Try to get JWT token from authenticated session
      final session = _supabase.auth.currentSession;
      if (session != null && !session.isExpired) {
        headers['Authorization'] = 'Bearer ${session.accessToken}';
        _logger.d('Using JWT token for authenticated request');
      } else {
        // Fall back to anon key if no valid JWT token available
        headers['Authorization'] = 'Bearer $_anonKey';
        _logger.d('Using anon key for unauthenticated request');
      }
    } catch (e) {
      _logger.w('Error getting auth token, using anon key: $e');
      headers['Authorization'] = 'Bearer $_anonKey';
    }

    return headers;
  }

  /// Refresh token if it's expired or close to expiring
  Future<void> _refreshTokenIfNeeded() async {
    try {
      final session = _supabase.auth.currentSession;
      if (session != null && session.isExpired) {
        _logger.i('Token expired, refreshing...');
        await _supabase.auth.refreshSession();
        _logger.i('Token refreshed successfully');
      } else if (session != null) {
        // Check if token expires in less than 5 minutes
        final expiresAt = session.expiresAt;
        if (expiresAt != null) {
          final timeUntilExpiry = DateTime.fromMillisecondsSinceEpoch(
            expiresAt * 1000,
          ).difference(DateTime.now());
          if (timeUntilExpiry.inMinutes < 5) {
            _logger.i('Token expiring soon, refreshing proactively...');
            await _supabase.auth.refreshSession();
            _logger.i('Token refreshed proactively');
          }
        }
      }
    } catch (e) {
      _logger.w('Failed to refresh token: $e');
      // Don't throw - continue with current token or anon key
    }
  }

  /// Execute HTTP request with retry logic and automatic token refresh
  Future<http.Response> _executeWithRetry(
    Future<http.Response> Function() request, {
    int retryCount = 0,
  }) async {
    try {
      final response = await request();

      // If unauthorized, try refreshing token once
      if (response.statusCode == 401 && retryCount == 0) {
        _logger.w('Received 401, attempting token refresh...');
        await _refreshTokenIfNeeded();
        return _executeWithRetry(request, retryCount: retryCount + 1);
      }

      return response;
    } catch (e) {
      // Retry on network errors with exponential backoff
      if (retryCount < _maxRetries && _isRetryableError(e)) {
        final delay = Duration(
          milliseconds: (_baseRetryDelay.inMilliseconds * (1 << retryCount))
              .toInt(),
        );
        _logger.w(
          'Retrying request after ${delay.inMilliseconds}ms (attempt ${retryCount + 1}/$_maxRetries)',
        );
        await Future<void>.delayed(delay);
        return _executeWithRetry(request, retryCount: retryCount + 1);
      }
      rethrow;
    }
  }

  /// Check if error is retryable
  bool _isRetryableError(dynamic error) {
    final errorString = error.toString().toLowerCase();
    return errorString.contains('socketexception') ||
        errorString.contains('timeoutexception') ||
        errorString.contains('network') ||
        errorString.contains('connection');
  }

  /// Parse Supabase error response and return user-friendly message
  String _parseSupabaseError(http.Response response) {
    try {
      final body = jsonDecode(response.body);
      if (body is Map<String, dynamic>) {
        // Check for common Supabase error formats
        final message =
            body['message'] as String? ??
            body['error'] as String? ??
            body['error_description'] as String?;
        if (message != null) {
          // Handle RLS policy violations
          if (message.contains('row-level security') ||
              message.contains('RLS')) {
            return 'Access denied. You do not have permission to perform this operation.';
          }
          // Handle constraint violations
          if (message.contains('unique constraint') ||
              message.contains('duplicate key')) {
            return 'This record already exists. Please use a different value.';
          }
          if (message.contains('foreign key constraint')) {
            return 'Cannot perform this operation because related records exist.';
          }
          // Handle JWT errors
          if (message.contains('JWT') || message.contains('token')) {
            return 'Your session has expired. Please log in again.';
          }
          return message;
        }
      }
    } catch (e) {
      _logger.w('Failed to parse error response: $e');
    }

    // Fallback to status code based message
    switch (response.statusCode) {
      case 400:
        return 'Invalid request. Please check your input.';
      case 401:
        return 'Authentication required. Please log in again.';
      case 403:
        return 'Access denied. You do not have permission to perform this operation.';
      case 404:
        return 'The requested resource was not found.';
      case 409:
        return 'A conflict occurred. The record may have been modified by another user.';
      case 422:
        return 'Validation error. Please check your input.';
      case 500:
        return 'Server error. Please try again later.';
      case 503:
        return 'Service temporarily unavailable. Please try again later.';
      default:
        return 'An error occurred: ${response.statusCode}';
    }
  }

  @override
  Future<Map<String, dynamic>> insert(
    String table,
    Map<String, dynamic> data,
  ) async {
    try {
      await initialize();

      // Clean the data to ensure all values are JSON-serializable
      final cleanedData = _cleanDataForJson(data);
      _logger.d('Inserting into $table');

      final url = Uri.parse(_buildUrl(table));
      final jsonBody = jsonEncode([cleanedData]);

      // Add Prefer header to get the inserted data back
      final headers = await _getHeaders();
      headers['Prefer'] = 'return=representation';

      final response = await _executeWithRetry(() async {
        return await http.post(url, headers: headers, body: jsonBody);
      });

      if (response.statusCode == 201) {
        // Check if response body is empty
        if (response.body.isEmpty) {
          // If empty, return the data we sent
          return cleanedData;
        }
        final List<dynamic> result = jsonDecode(response.body) as List<dynamic>;
        _logger.d('Insert successful into $table');
        return result.first as Map<String, dynamic>;
      } else {
        final errorMessage = _parseSupabaseError(response);
        _logger.e('Insert failed: ${response.statusCode} - $errorMessage');
        throw Exception(errorMessage);
      }
    } catch (e) {
      _logger.e('Error inserting into $table: $e');
      rethrow;
    }
  }

  /// Batch insert multiple records at once (more efficient than individual inserts)
  @override
  Future<List<Map<String, dynamic>>> insertBatch(
    String table,
    List<Map<String, dynamic>> dataList,
  ) async {
    try {
      await initialize();

      if (dataList.isEmpty) {
        return [];
      }

      // Clean all data
      final cleanedDataList = dataList
          .map((data) => _cleanDataForJson(data))
          .toList();
      _logger.d(
        'Batch inserting ${cleanedDataList.length} records into $table',
      );

      final url = Uri.parse(_buildUrl(table));
      final jsonBody = jsonEncode(cleanedDataList);

      // Add Prefer header to get the inserted data back
      final headers = await _getHeaders();
      headers['Prefer'] = 'return=representation';

      final response = await _executeWithRetry(() async {
        return await http.post(url, headers: headers, body: jsonBody);
      });

      if (response.statusCode == 201) {
        if (response.body.isEmpty) {
          return cleanedDataList;
        }
        final List<dynamic> result = jsonDecode(response.body) as List<dynamic>;
        _logger.d(
          'Batch insert successful: ${result.length} records inserted into $table',
        );
        return result.cast<Map<String, dynamic>>();
      } else {
        final errorMessage = _parseSupabaseError(response);
        _logger.e(
          'Batch insert failed: ${response.statusCode} - $errorMessage',
        );
        throw Exception(errorMessage);
      }
    } catch (e) {
      _logger.e('Error batch inserting into $table: $e');
      rethrow;
    }
  }

  /// Clean data to ensure all values are JSON-serializable
  Map<String, dynamic> _cleanDataForJson(Map<String, dynamic> data) {
    final cleaned = <String, dynamic>{};

    for (final entry in data.entries) {
      final value = entry.value;

      if (value == null) {
        // Skip null values - Supabase will use defaults
        continue;
      } else if (value is List) {
        // Ensure list items are serializable
        cleaned[entry.key] = value.map((item) {
          if (item == null) return null;
          if (item is String || item is num || item is bool) return item;
          return item.toString();
        }).toList();
      } else if (value is Map) {
        // Recursively clean nested maps
        cleaned[entry.key] = _cleanDataForJson(value as Map<String, dynamic>);
      } else if (value is String || value is num || value is bool) {
        cleaned[entry.key] = value;
      } else {
        // Convert other types to string
        cleaned[entry.key] = value.toString();
      }
    }

    return cleaned;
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
    try {
      await initialize();

      String url = '$_supabaseUrl/rest/v1/$table';
      final queryParams = <String>[];

      if (equalTo != null && equalTo.isNotEmpty) {
        for (final entry in equalTo.entries) {
          queryParams.add(
            '${entry.key}=eq.${Uri.encodeComponent(entry.value.toString())}',
          );
        }
      }

      if (orderBy != null) {
        final order = descending ? 'desc' : 'asc';
        queryParams.add('order=$orderBy.$order');
      }

      if (limit != null && limit > 0) {
        queryParams.add('limit=$limit');
      }

      if (offset != null && offset > 0) {
        queryParams.add('offset=$offset');
      }

      if (queryParams.isNotEmpty) {
        url += '?${queryParams.join('&')}';
      }

      _logger.d('SELECT query: $url');
      final headers = await _getHeaders();
      final response = await _executeWithRetry(() async {
        return await http.get(Uri.parse(url), headers: headers);
      });

      _logger.d('SELECT response status: ${response.statusCode}');
      if (response.statusCode == 200) {
        final List<dynamic> result = jsonDecode(response.body) as List<dynamic>;
        _logger.d('SELECT result count: ${result.length}');
        return result.cast<Map<String, dynamic>>();
      } else {
        final errorMessage = _parseSupabaseError(response);
        _logger.e('SELECT failed: ${response.statusCode} - $errorMessage');
        throw Exception(errorMessage);
      }
    } catch (e) {
      _logger.e('Error selecting from $table: $e');
      rethrow;
    }
  }

  @override
  Future<Map<String, dynamic>?> selectSingle(
    String table, {
    required Map<String, dynamic> equalTo,
  }) async {
    try {
      final results = await select(table, equalTo: equalTo, limit: 1);
      return results.isNotEmpty ? results.first : null;
    } catch (e) {
      _logger.e('Error selecting single from $table: $e');
      rethrow;
    }
  }

  @override
  Future<int> update(
    String table,
    Map<String, dynamic> data, {
    required Map<String, dynamic> equalTo,
  }) async {
    try {
      await initialize();

      String url = '$_supabaseUrl/rest/v1/$table';
      final queryParams = <String>[];

      for (final entry in equalTo.entries) {
        queryParams.add(
          '${entry.key}=eq.${Uri.encodeComponent(entry.value.toString())}',
        );
      }

      if (queryParams.isNotEmpty) {
        url += '?${queryParams.join('&')}';
      }

      final cleanedData = _cleanDataForJson(data);
      final headers = await _getHeaders();
      headers['Prefer'] = 'return=representation';

      final response = await _executeWithRetry(() async {
        return await http.patch(
          Uri.parse(url),
          headers: headers,
          body: jsonEncode(cleanedData),
        );
      });

      if (response.statusCode == 200 || response.statusCode == 204) {
        _logger.d('Update successful in $table');
        return 1; // Supabase returns 204 for successful updates, assume 1 if successful
      } else {
        final errorMessage = _parseSupabaseError(response);
        _logger.e('Update failed: ${response.statusCode} - $errorMessage');
        throw Exception(errorMessage);
      }
    } catch (e) {
      _logger.e('Error updating $table: $e');
      rethrow;
    }
  }

  @override
  Future<int> delete(
    String table, {
    required Map<String, dynamic> equalTo,
  }) async {
    try {
      await initialize();

      String url = '$_supabaseUrl/rest/v1/$table';
      final queryParams = <String>[];

      for (final entry in equalTo.entries) {
        queryParams.add(
          '${entry.key}=eq.${Uri.encodeComponent(entry.value.toString())}',
        );
      }

      if (queryParams.isNotEmpty) {
        url += '?${queryParams.join('&')}';
      }

      final headers = await _getHeaders();
      final response = await _executeWithRetry(() async {
        return await http.delete(Uri.parse(url), headers: headers);
      });

      if (response.statusCode == 204) {
        _logger.d('Delete successful from $table');
        return 1; // Supabase returns 204 No Content on success
      } else {
        final errorMessage = _parseSupabaseError(response);
        _logger.e('Delete failed: ${response.statusCode} - $errorMessage');
        throw Exception(errorMessage);
      }
    } catch (e) {
      _logger.e('Error deleting from $table: $e');
      rethrow;
    }
  }

  @override
  Future<dynamic> rpc(String functionName, Map<String, dynamic> params) async {
    try {
      await initialize();
      _logger.d('Calling RPC function: $functionName with params: $params');

      final url = Uri.parse('$_supabaseUrl/rest/v1/rpc/$functionName');
      final headers = await _getHeaders();
      final response = await _executeWithRetry(() async {
        return await http.post(url, headers: headers, body: jsonEncode(params));
      });

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        _logger.d('RPC function $functionName returned successfully');
        return data;
      } else {
        final errorMessage = _parseSupabaseError(response);
        _logger.e(
          'RPC function $functionName failed: ${response.statusCode} - $errorMessage',
        );
        throw Exception('RPC function failed: $errorMessage');
      }
    } catch (e) {
      _logger.e('Error calling RPC function $functionName: $e');
      rethrow;
    }
  }

  @override
  Future<bool> isAvailable() async {
    try {
      await initialize();
      final headers = await _getHeaders();
      final response = await http
          .get(Uri.parse('$_supabaseUrl/rest/v1/'), headers: headers)
          .timeout(const Duration(seconds: 5));
      return response.statusCode == 200;
    } catch (e) {
      _logger.e('Supabase not available: $e');
      return false;
    }
  }
}

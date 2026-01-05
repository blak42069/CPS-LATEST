import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import '../utils/supabase_config.dart';
import '../utils/logger.dart';

/// Service for calling Supabase Edge Functions
/// Supports HMAC-signed requests for secure-broadcast function
class EdgeFunctionService {
  static final EdgeFunctionService _instance = EdgeFunctionService._internal();
  factory EdgeFunctionService() => _instance;
  EdgeFunctionService._internal();

  final Logger _logger = Logger.getLogger('EdgeFunctionService');

  /// HMAC secret for signing requests (should be set from environment or secure storage)
  String? _hmacSecret;

  /// Set the HMAC secret for signing requests
  void setHmacSecret(String secret) {
    _hmacSecret = secret;
  }

  /// Compute HMAC-SHA256 signature for a message
  /// Returns hex-encoded signature (lowercase) to match edge function expectations
  String _computeHmac(String message) {
    if (_hmacSecret == null) {
      throw Exception('HMAC secret not set. Call setHmacSecret() first.');
    }
    final key = utf8.encode(_hmacSecret!);
    final bytes = utf8.encode(message);
    final hmac = Hmac(sha256, key);
    final digest = hmac.convert(bytes);
    // Return hex string in lowercase to match edge function format
    return digest.toString().toLowerCase();
  }

  /// Call the secure-broadcast Edge Function to send server-originated broadcasts
  ///
  /// This function requires HMAC authentication. Make sure to set the HMAC secret
  /// using setHmacSecret() before calling this method.
  ///
  /// Parameters:
  /// - topic: The realtime channel topic (e.g., 'user:123:notifications')
  /// - event: The event name (e.g., 'system_alert')
  /// - payload: The event payload (any JSON-serializable data)
  /// - privateChannel: Whether the channel is private (default: true)
  ///
  /// Returns: The response from the Edge Function
  Future<Map<String, dynamic>> sendSecureBroadcast({
    required String topic,
    required String event,
    required Map<String, dynamic> payload,
    bool privateChannel = true,
  }) async {
    try {
      _logger.i('Sending secure broadcast to topic: $topic, event: $event');

      final requestBody = jsonEncode({
        'topic': topic,
        'event': event,
        'payload': payload,
        'privateChannel': privateChannel,
      });

      // Compute HMAC signature
      final signature = _computeHmac(requestBody);

      // Add Authorization header with anon key (required by Supabase edge function routing)
      // The edge function will verify HMAC signature, but routing requires auth header
      final anonKey = SupabaseConfig.supabaseAnonKey;

      final response = await http
          .post(
            Uri.parse(
              '${SupabaseConfig.supabaseUrl}/functions/v1/secure-broadcast',
            ),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $anonKey',
              'x-signature': signature,
            },
            body: requestBody,
          )
          .timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        final result = jsonDecode(response.body) as Map<String, dynamic>;
        _logger.i('Secure broadcast sent successfully');
        return result;
      } else {
        final errorBody = response.body;
        _logger.e(
          'Secure broadcast failed: ${response.statusCode} - $errorBody',
        );
        throw Exception(
          'Secure broadcast failed: ${response.statusCode} - $errorBody',
        );
      }
    } catch (e) {
      _logger.e('Error sending secure broadcast: $e');
      rethrow;
    }
  }

  /// Call a generic Edge Function (without HMAC)
  ///
  /// Parameters:
  /// - functionName: The name of the Edge Function
  /// - body: The request body (will be JSON encoded)
  /// - useServiceRole: Whether to use service role key (default: false, uses anon key)
  ///
  /// Returns: The response from the Edge Function
  Future<Map<String, dynamic>> callEdgeFunction({
    required String functionName,
    Map<String, dynamic>? body,
    bool useServiceRole = false,
    String? baseUrl,
  }) async {
    try {
      _logger.i('Calling Edge Function: $functionName');

      String? apiKey;
      if (useServiceRole) {
        apiKey = SupabaseConfig.supabaseServiceRoleKey;
      } else {
        try {
          // Prefer current user's access token for authenticated calls
          final session = Supabase.instance.client.auth.currentSession;
          apiKey = session?.accessToken ?? SupabaseConfig.supabaseAnonKey;
        } catch (_) {
          apiKey = SupabaseConfig.supabaseAnonKey;
        }
      }

      final response = await http
          .post(
            Uri.parse(
              '${(baseUrl ?? SupabaseConfig.supabaseUrl)}/functions/v1/$functionName',
            ),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $apiKey',
            },
            body: body != null ? jsonEncode(body) : null,
          )
          .timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        final result = jsonDecode(response.body) as Map<String, dynamic>;
        _logger.i('Edge Function $functionName called successfully');
        return result;
      } else {
        final errorBody = response.body;
        _logger.e(
          'Edge Function $functionName failed: ${response.statusCode} - $errorBody',
        );
        throw Exception(
          'Edge Function failed: ${response.statusCode} - $errorBody',
        );
      }
    } catch (e) {
      _logger.e('Error calling Edge Function $functionName: $e');
      rethrow;
    }
  }
}

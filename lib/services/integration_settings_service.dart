import 'dart:convert';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:encrypt/encrypt.dart' as encrypt;
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/integration_setting_model.dart';
import 'package:http/http.dart' as http;
import '../utils/logger.dart';

/// Service for managing integration settings with encryption
class IntegrationSettingsService {
  final SupabaseClient _supabase = Supabase.instance.client;
  static final Logger _logger = Logger.getLogger('IntegrationSettingsService');

  // Encryption key (in production, this should be stored securely, not hardcoded)
  // For now, using a simple key - should be replaced with proper key management
  static const String _encryptionKeyString =
      'CPS_Integration_Settings_Key_2025';

  late final encrypt.Key _encryptionKey;
  late final encrypt.IV _iv;
  late final encrypt.Encrypter _encrypter;

  IntegrationSettingsService() {
    // Initialize encryption
    final keyBytes = sha256.convert(utf8.encode(_encryptionKeyString)).bytes;
    _encryptionKey = encrypt.Key(Uint8List.fromList(keyBytes));
    _iv = encrypt.IV.fromLength(16);
    _encrypter = encrypt.Encrypter(encrypt.AES(_encryptionKey));
  }

  /// Encrypt sensitive data
  String _encrypt(String plainText) {
    try {
      final encrypted = _encrypter.encrypt(plainText, iv: _iv);
      return encrypted.base64;
    } catch (e) {
      _logger.e('Encryption error', e);
      return plainText; // Fallback to plain text if encryption fails
    }
  }

  /// Decrypt sensitive data
  String _decrypt(String encryptedText) {
    try {
      final encrypted = encrypt.Encrypted.fromBase64(encryptedText);
      return _encrypter.decrypt(encrypted, iv: _iv);
    } catch (e) {
      _logger.e('Decryption error', e);
      return encryptedText; // Return as-is if decryption fails
    }
  }

  /// Encrypt configuration map
  Map<String, dynamic> _encryptConfig(Map<String, dynamic> config) {
    final encryptedConfig = <String, dynamic>{};
    for (final entry in config.entries) {
      if (entry.value is String && _isSensitiveField(entry.key)) {
        encryptedConfig[entry.key] = _encrypt(entry.value as String);
      } else {
        encryptedConfig[entry.key] = entry.value;
      }
    }
    return encryptedConfig;
  }

  /// Decrypt configuration map
  Map<String, dynamic> _decryptConfig(Map<String, dynamic> config) {
    final decryptedConfig = <String, dynamic>{};
    for (final entry in config.entries) {
      if (entry.value is String && _isSensitiveField(entry.key)) {
        decryptedConfig[entry.key] = _decrypt(entry.value as String);
      } else {
        decryptedConfig[entry.key] = entry.value;
      }
    }
    return decryptedConfig;
  }

  /// Check if field is sensitive and should be encrypted
  bool _isSensitiveField(String fieldName) {
    final sensitiveFields = [
      'api_key',
      'secret',
      'password',
      'token',
      'client_secret',
      'auth_token',
      'webhook_secret',
      'private_key',
    ];
    final lowerFieldName = fieldName.toLowerCase();
    return sensitiveFields.any((field) => lowerFieldName.contains(field));
  }

  /// Create integration settings table if it doesn't exist
  Future<void> ensureTableExists() async {
    try {
      // Check if table exists by trying to query it
      await _supabase.from('integration_settings').select('id').limit(1);
    } catch (e) {
      // Table doesn't exist, create it
      await _supabase.rpc<Map<String, dynamic>>(
        'exec',
        params: {
          'sql': '''
          CREATE TABLE IF NOT EXISTS integration_settings (
            id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
            name TEXT NOT NULL,
            category TEXT NOT NULL,
            provider TEXT NOT NULL,
            description TEXT,
            config JSONB NOT NULL DEFAULT '{}',
            is_active BOOLEAN DEFAULT true,
            last_tested_at TIMESTAMPTZ,
            last_test_result TEXT,
            last_test_message TEXT,
            created_at TIMESTAMPTZ DEFAULT NOW(),
            updated_at TIMESTAMPTZ DEFAULT NOW(),
            created_by TEXT NOT NULL,
            updated_by TEXT NOT NULL
          );

          -- Create index on category
          CREATE INDEX IF NOT EXISTS idx_integration_settings_category 
          ON integration_settings(category);

          -- Create index on provider
          CREATE INDEX IF NOT EXISTS idx_integration_settings_provider 
          ON integration_settings(provider);

          -- Enable RLS
          ALTER TABLE integration_settings ENABLE ROW LEVEL SECURITY;

          -- Drop existing policies if they exist
          DROP POLICY IF EXISTS "Super admins can view integration settings" ON integration_settings;
          DROP POLICY IF EXISTS "Super admins can insert integration settings" ON integration_settings;
          DROP POLICY IF EXISTS "Super admins can update integration settings" ON integration_settings;
          DROP POLICY IF EXISTS "Super admins can delete integration settings" ON integration_settings;

          -- Create RLS policies (Super Admin only)
          CREATE POLICY "Super admins can view integration settings"
          ON integration_settings FOR SELECT
          USING (
            EXISTS (
              SELECT 1 FROM users
              WHERE users.email = auth.jwt() ->> 'email'
              AND users.role = 'Super Admin'
            )
          );

          CREATE POLICY "Super admins can insert integration settings"
          ON integration_settings FOR INSERT
          WITH CHECK (
            EXISTS (
              SELECT 1 FROM users
              WHERE users.email = auth.jwt() ->> 'email'
              AND users.role = 'Super Admin'
            )
          );

          CREATE POLICY "Super admins can update integration settings"
          ON integration_settings FOR UPDATE
          USING (
            EXISTS (
              SELECT 1 FROM users
              WHERE users.email = auth.jwt() ->> 'email'
              AND users.role = 'Super Admin'
            )
          );

          CREATE POLICY "Super admins can delete integration settings"
          ON integration_settings FOR DELETE
          USING (
            EXISTS (
              SELECT 1 FROM users
              WHERE users.email = auth.jwt() ->> 'email'
              AND users.role = 'Super Admin'
            )
          );
        ''',
        },
      );
    }
  }

  /// Get all integration settings
  Future<List<IntegrationSetting>> getAllSettings() async {
    try {
      final response = await _supabase
          .from('integration_settings')
          .select()
          .order('name');

      final settings = (response as List<dynamic>)
          .map(
            (json) => IntegrationSetting.fromJson(json as Map<String, dynamic>),
          )
          .toList();

      // Decrypt configurations
      return settings.map((setting) {
        return setting.copyWith(config: _decryptConfig(setting.config));
      }).toList();
    } catch (e) {
      _logger.e('Error fetching integration settings', e);
      rethrow;
    }
  }

  /// Get settings by category
  Future<List<IntegrationSetting>> getSettingsByCategory(
    String category,
  ) async {
    try {
      final response = await _supabase
          .from('integration_settings')
          .select()
          .eq('category', category)
          .order('name');

      final settings = (response as List<dynamic>)
          .map(
            (json) => IntegrationSetting.fromJson(json as Map<String, dynamic>),
          )
          .toList();

      // Decrypt configurations
      return settings.map((setting) {
        return setting.copyWith(config: _decryptConfig(setting.config));
      }).toList();
    } catch (e) {
      _logger.e('Error fetching settings by category', e);
      rethrow;
    }
  }

  /// Get setting by ID
  Future<IntegrationSetting?> getSettingById(String id) async {
    try {
      final response = await _supabase
          .from('integration_settings')
          .select()
          .eq('id', id)
          .single();

      final setting = IntegrationSetting.fromJson(response);

      // Decrypt configuration
      return setting.copyWith(config: _decryptConfig(setting.config));
    } catch (e) {
      _logger.e('Error fetching setting by ID', e);
      return null;
    }
  }

  /// Create new integration setting
  Future<IntegrationSetting> createSetting({
    required String name,
    required String category,
    required String provider,
    required String description,
    required Map<String, dynamic> config,
    required String userId,
    bool isActive = true,
  }) async {
    try {
      // Encrypt sensitive fields in config
      final encryptedConfig = _encryptConfig(config);

      final response = await _supabase
          .from('integration_settings')
          .insert({
            'name': name.trim(),
            'category': category,
            'provider': provider,
            'description': description.trim(),
            'config': encryptedConfig,
            'is_active': isActive,
            'created_by': userId,
            'updated_by': userId,
          })
          .select()
          .single();

      final setting = IntegrationSetting.fromJson(response);

      // Return with decrypted config
      return setting.copyWith(config: _decryptConfig(setting.config));
    } catch (e) {
      _logger.e('Error creating integration setting', e);
      rethrow;
    }
  }

  /// Update integration setting
  Future<IntegrationSetting> updateSetting({
    required String id,
    String? name,
    String? description,
    Map<String, dynamic>? config,
    bool? isActive,
    required String userId,
  }) async {
    try {
      final updates = <String, dynamic>{
        'updated_by': userId,
        'updated_at': DateTime.now().toIso8601String(),
      };

      if (name != null) updates['name'] = name.trim();
      if (description != null) updates['description'] = description.trim();
      if (isActive != null) updates['is_active'] = isActive;
      if (config != null) {
        // Encrypt sensitive fields
        updates['config'] = _encryptConfig(config);
      }

      final response = await _supabase
          .from('integration_settings')
          .update(updates)
          .eq('id', id)
          .select()
          .single();

      final setting = IntegrationSetting.fromJson(response);

      // Return with decrypted config
      return setting.copyWith(config: _decryptConfig(setting.config));
    } catch (e) {
      _logger.e('Error updating integration setting', e);
      rethrow;
    }
  }

  /// Delete integration setting
  Future<void> deleteSetting(String id) async {
    try {
      await _supabase.from('integration_settings').delete().eq('id', id);
    } catch (e) {
      _logger.e('Error deleting integration setting', e);
      rethrow;
    }
  }

  /// Test integration connection
  Future<Map<String, dynamic>> testConnection({
    required String provider,
    required Map<String, dynamic> config,
  }) async {
    try {
      final providerInfo = IntegrationProviders.getProvider(provider);

      if (providerInfo == null || providerInfo.testEndpoint == null) {
        return {
          'success': false,
          'message': 'No test endpoint available for this provider',
        };
      }

      String testUrl = providerInfo.testEndpoint!;

      // Replace placeholders in URL
      for (final entry in config.entries) {
        testUrl = testUrl.replaceAll('{${entry.key}}', entry.value.toString());
        testUrl = testUrl.replaceAll(
          '{${entry.key.toUpperCase()}}',
          entry.value.toString(),
        );
      }

      // Prepare headers based on provider
      final headers = <String, String>{'Content-Type': 'application/json'};

      // Add authentication headers based on provider
      if (provider == 'stripe' && config.containsKey('api_key')) {
        headers['Authorization'] = 'Bearer ${config['api_key']}';
      } else if (provider == 'mailchimp' && config.containsKey('api_key')) {
        final apiKey = config['api_key'] as String;
        final encodedAuth = base64Encode(utf8.encode('anystring:$apiKey'));
        headers['Authorization'] = 'Basic $encodedAuth';
      } else if (provider == 'twilio') {
        final accountSid = config['account_sid'] as String;
        final authToken = config['auth_token'] as String;
        final encodedAuth = base64Encode(utf8.encode('$accountSid:$authToken'));
        headers['Authorization'] = 'Basic $encodedAuth';
      } else if (provider == 'plivo') {
        final authId = config['auth_id'] as String;
        final authToken = config['auth_token'] as String;
        final encodedAuth = base64Encode(utf8.encode('$authId:$authToken'));
        headers['Authorization'] = 'Basic $encodedAuth';
      } else if (provider == 'sinch') {
        final apiToken = config['api_token'] as String;
        headers['Authorization'] = 'Bearer $apiToken';
        headers['Content-Type'] = 'application/json';
      } else if (provider == 'telnyx') {
        final apiKey = config['api_key'] as String;
        headers['Authorization'] = 'Bearer $apiKey';
      }

      // Make test request
      final response = await http
          .get(Uri.parse(testUrl), headers: headers)
          .timeout(const Duration(seconds: 10));

      if (response.statusCode >= 200 && response.statusCode < 300) {
        return {
          'success': true,
          'message': 'Connection successful',
          'statusCode': response.statusCode,
        };
      } else {
        return {
          'success': false,
          'message': 'Connection failed: ${response.statusCode}',
          'statusCode': response.statusCode,
          'body': response.body,
        };
      }
    } catch (e) {
      return {'success': false, 'message': 'Connection error: ${e.toString()}'};
    }
  }

  /// Update test result
  Future<void> updateTestResult({
    required String id,
    required bool success,
    required String message,
  }) async {
    try {
      await _supabase
          .from('integration_settings')
          .update({
            'last_tested_at': DateTime.now().toIso8601String(),
            'last_test_result': success ? 'success' : 'failed',
            'last_test_message': message,
          })
          .eq('id', id);
    } catch (e) {
      _logger.e('Error updating test result', e);
    }
  }

  /// Get masked value for display (shows only last 4 characters)
  String getMaskedValue(String value) {
    if (value.length <= 4) return '****';
    return '${'*' * (value.length - 4)}${value.substring(value.length - 4)}';
  }

  /// Validate configuration against provider requirements
  Map<String, String> validateConfig({
    required String provider,
    required Map<String, dynamic> config,
  }) {
    final errors = <String, String>{};
    final providerInfo = IntegrationProviders.getProvider(provider);

    if (providerInfo == null) {
      errors['provider'] = 'Unknown provider';
      return errors;
    }

    for (final field in providerInfo.fields) {
      if (field.required && !config.containsKey(field.key)) {
        errors[field.key] = '${field.label} is required';
      } else if (field.required &&
          config[field.key].toString().trim().isEmpty) {
        errors[field.key] = '${field.label} cannot be empty';
      }

      // Validate URL fields
      if (field.type == 'url' && config.containsKey(field.key)) {
        final url = config[field.key].toString();
        if (url.isNotEmpty) {
          final uri = Uri.tryParse(url);
          if (uri == null || !(uri.hasAbsolutePath)) {
            errors[field.key] = 'Invalid URL format';
          }
        }
      }
    }

    return errors;
  }
}

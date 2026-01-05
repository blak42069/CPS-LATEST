import 'package:uuid/uuid.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:mailer/mailer.dart';
import 'package:mailer/smtp_server.dart';
import '../models/tax_settings_model.dart';
import '../models/system_setting_model.dart';
import '../utils/logger.dart';

/// Service for managing system settings (general, tax, company, email)
class SystemSettingsService {
  static final Logger _logger = Logger.getLogger('SystemSettingsService');
  late final SupabaseClient _supabase;

  static const String _systemSettingsTable = 'system_settings';
  static const String _taxSettingsTable = 'tax_settings';
  static const String _companySettingsTable = 'company_settings';
  static const String _emailSettingsTable = 'email_settings';

  void _initializeClient() {
    _supabase = Supabase.instance.client;
  }

  // ============ GENERAL SYSTEM SETTINGS ============

  /// Get all system settings
  Future<List<SystemSettingModel>> getAllSystemSettings() async {
    try {
      _initializeClient();
      final data = await _supabase
          .from(_systemSettingsTable)
          .select()
          .order('category')
          .order('setting_key');

      return (data as List<dynamic>)
          .map(
            (item) => SystemSettingModel.fromMap(item as Map<String, dynamic>),
          )
          .toList();
    } catch (e) {
      _logger.e('Error loading system settings: $e');
      rethrow;
    }
  }

  /// Get system settings by category
  Future<List<SystemSettingModel>> getSystemSettingsByCategory(
    String category,
  ) async {
    try {
      _initializeClient();
      final data = await _supabase
          .from(_systemSettingsTable)
          .select()
          .eq('category', category)
          .order('setting_key');

      return (data as List<dynamic>)
          .map(
            (item) => SystemSettingModel.fromMap(item as Map<String, dynamic>),
          )
          .toList();
    } catch (e) {
      _logger.e('Error loading system settings by category: $e');
      rethrow;
    }
  }

  /// Get a single system setting by key
  Future<SystemSettingModel?> getSystemSetting(String key) async {
    try {
      _initializeClient();
      final data = await _supabase
          .from(_systemSettingsTable)
          .select()
          .eq('setting_key', key)
          .maybeSingle();

      if (data == null) return null;
      return SystemSettingModel.fromMap(data);
    } catch (e) {
      _logger.e('Error loading system setting: $e');
      return null;
    }
  }

  /// Update a system setting
  Future<void> updateSystemSetting(SystemSettingModel setting) async {
    try {
      _initializeClient();

      if (!setting.isEditable) {
        throw Exception('This setting is not editable');
      }

      final updatedSetting = setting.copyWith(updatedAt: DateTime.now());
      await _supabase
          .from(_systemSettingsTable)
          .update(updatedSetting.toMap())
          .eq('id', setting.id);
      _logger.i('System setting updated: ${setting.settingKey}');
    } catch (e) {
      _logger.e('Error updating system setting: $e');
      rethrow;
    }
  }

  /// Create a new system setting
  Future<void> createSystemSetting(SystemSettingModel setting) async {
    try {
      _initializeClient();
      await _supabase.from(_systemSettingsTable).insert(setting.toMap());
      _logger.i('System setting created: ${setting.settingKey}');
    } catch (e) {
      _logger.e('Error creating system setting: $e');
      rethrow;
    }
  }

  // ============ TAX SETTINGS ============

  /// Get all tax settings
  Future<List<TaxSettingsModel>> getAllTaxSettings() async {
    try {
      _initializeClient();
      final data = await _supabase
          .from(_taxSettingsTable)
          .select()
          .order('name');

      return (data as List)
          .map((item) => TaxSettingsModel.fromMap(item as Map<String, dynamic>))
          .toList();
    } catch (e) {
      _logger.e('Error loading tax settings: $e');
      rethrow;
    }
  }

  /// Get default tax setting
  Future<TaxSettingsModel?> getDefaultTaxSetting() async {
    try {
      _initializeClient();
      final data = await _supabase
          .from(_taxSettingsTable)
          .select()
          .eq('is_default', true)
          .eq('is_active', true)
          .maybeSingle();

      if (data == null) return null;
      return TaxSettingsModel.fromMap(data);
    } catch (e) {
      _logger.e('Error loading default tax setting: $e');
      return null;
    }
  }

  /// Create tax setting
  Future<void> createTaxSetting(TaxSettingsModel setting) async {
    try {
      _initializeClient();

      // If this is set as default, unset all other defaults
      if (setting.isDefault) {
        await _unsetAllDefaults();
      }

      await _supabase.from(_taxSettingsTable).insert(setting.toMap());
      _logger.i('Tax setting created: ${setting.name}');
    } catch (e) {
      _logger.e('Error creating tax setting: $e');
      rethrow;
    }
  }

  /// Update tax setting
  Future<void> updateTaxSetting(TaxSettingsModel setting) async {
    try {
      _initializeClient();

      // If this is set as default, unset all other defaults
      if (setting.isDefault) {
        await _unsetAllDefaults();
      }

      final updatedSetting = setting.copyWith(updatedAt: DateTime.now());
      await _supabase
          .from(_taxSettingsTable)
          .update(updatedSetting.toMap())
          .eq('id', setting.id);
      _logger.i('Tax setting updated: ${setting.name}');
    } catch (e) {
      _logger.e('Error updating tax setting: $e');
      rethrow;
    }
  }

  /// Delete tax setting
  Future<void> deleteTaxSetting(String id) async {
    try {
      _initializeClient();
      await _supabase.from(_taxSettingsTable).delete().eq('id', id);
      _logger.i('Tax setting deleted: $id');
    } catch (e) {
      _logger.e('Error deleting tax setting: $e');
      rethrow;
    }
  }

  /// Unset all default tax settings
  Future<void> _unsetAllDefaults() async {
    try {
      _initializeClient();
      final allSettings = await getAllTaxSettings();

      for (final setting in allSettings.where((s) => s.isDefault)) {
        final updated = setting.copyWith(
          isDefault: false,
          updatedAt: DateTime.now(),
        );
        await _supabase
            .from(_taxSettingsTable)
            .update(updated.toMap())
            .eq('id', setting.id);
      }
    } catch (e) {
      _logger.e('Error unsetting defaults: $e');
    }
  }

  // ============ COMPANY SETTINGS ============

  /// Get company settings
  Future<CompanySettingsModel?> getCompanySettings() async {
    try {
      _initializeClient();
      final data = await _supabase
          .from(_companySettingsTable)
          .select()
          .limit(1)
          .maybeSingle();

      if (data == null) return null;
      return CompanySettingsModel.fromMap(data);
    } catch (e) {
      _logger.e('Error loading company settings: $e');
      return null;
    }
  }

  /// Save company settings
  Future<void> saveCompanySettings(CompanySettingsModel settings) async {
    try {
      _initializeClient();
      final existing = await getCompanySettings();

      final updatedSettings = settings.copyWith(updatedAt: DateTime.now());

      if (existing == null) {
        // Create new
        await _supabase
            .from(_companySettingsTable)
            .insert(updatedSettings.toMap());
        _logger.i('Company settings created');
      } else {
        // Update existing
        await _supabase
            .from(_companySettingsTable)
            .update(updatedSettings.toMap())
            .eq('id', existing.id);
        _logger.i('Company settings updated');
      }
    } catch (e) {
      _logger.e('Error saving company settings: $e');
      rethrow;
    }
  }

  // ============ EMAIL SETTINGS ============

  /// Get email settings
  Future<Map<String, dynamic>?> getEmailSettings() async {
    try {
      _initializeClient();
      final data = await _supabase
          .from(_emailSettingsTable)
          .select()
          .limit(1)
          .maybeSingle();

      if (data == null) return null;
      return data;
    } catch (e) {
      _logger.e('Error loading email settings: $e');
      return null;
    }
  }

  /// Save email settings
  Future<void> saveEmailSettings(Map<String, dynamic> settings) async {
    try {
      _initializeClient();
      final existing = await getEmailSettings();

      final updatedSettings = {
        ...settings,
        'updated_at': DateTime.now().toIso8601String(),
      };

      if (existing == null) {
        // Create new
        updatedSettings['id'] = const Uuid().v4();
        await _supabase.from(_emailSettingsTable).insert(updatedSettings);
        _logger.i('Email settings created');
      } else {
        // Update existing
        await _supabase
            .from(_emailSettingsTable)
            .update(updatedSettings)
            .eq('id', existing['id'] as String);
        _logger.i('Email settings updated');
      }
    } catch (e) {
      _logger.e('Error saving email settings: $e');
      rethrow;
    }
  }

  /// Test email settings by attempting to connect and authenticate with SMTP server
  Future<bool> testEmailSettings(Map<String, dynamic> settings) async {
    try {
      // Validate required fields
      final required = [
        'smtp_host',
        'smtp_port',
        'smtp_user',
        'smtp_password',
        'from_email',
      ];
      for (final field in required) {
        if (!settings.containsKey(field) ||
            settings[field] == null ||
            settings[field].toString().isEmpty) {
          throw Exception('Missing required field: $field');
        }
      }

      final smtpHost = settings['smtp_host'] as String;
      final smtpPort = settings['smtp_port'] is int
          ? settings['smtp_port'] as int
          : int.parse(settings['smtp_port'].toString());
      final smtpUser = settings['smtp_user'] as String;
      final smtpPassword = settings['smtp_password'] as String;
      final fromEmail = settings['from_email'] as String;
      final smtpEncryption = settings['smtp_encryption'] as String? ?? 'tls';

      _logger.i('Testing SMTP connection to $smtpHost:$smtpPort');

      // Create SMTP server configuration
      final smtpServer = smtpEncryption.toLowerCase() == 'ssl'
          ? SmtpServer(
              smtpHost,
              port: smtpPort,
              ssl: true,
              username: smtpUser,
              password: smtpPassword,
            )
          : SmtpServer(
              smtpHost,
              port: smtpPort,
              allowInsecure: false,
              username: smtpUser,
              password: smtpPassword,
            );

      // Create a test message (we won't actually send it, just validate connection)
      final message = Message()
        ..from = Address(fromEmail, 'CPS Smart Central Test')
        ..recipients =
            [Address(fromEmail)] // Send test to the from_email address
        ..subject = 'SMTP Configuration Test'
        ..text =
            'This is a test email to verify your SMTP settings are configured correctly.';

      // Attempt to send the test email
      // This will validate the connection, authentication, and send capabilities
      await send(message, smtpServer);

      _logger.i('Email settings test passed - SMTP connection successful');
      return true;
    } catch (e) {
      _logger.e('Error testing email settings: $e');
      // Re-throw with a more user-friendly message
      if (e.toString().contains('SocketException') ||
          e.toString().contains('connection')) {
        throw Exception(
          'Failed to connect to SMTP server. Please check the host and port settings.',
        );
      } else if (e.toString().contains('authentication') ||
          e.toString().contains('535')) {
        throw Exception(
          'SMTP authentication failed. Please check your username and password.',
        );
      } else if (e.toString().contains('timeout')) {
        throw Exception(
          'Connection to SMTP server timed out. Please check your network connection and server settings.',
        );
      } else {
        throw Exception('SMTP test failed: ${e.toString()}');
      }
    }
  }
}

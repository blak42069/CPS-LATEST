import 'package:flutter/foundation.dart';

/// Model for integration settings
/// Stores API keys, webhooks, and third-party integration configurations
class IntegrationSetting {
  final String id;
  final String name;
  final String category; // 'api_key', 'webhook', 'oauth', 'other'
  final String provider; // 'stripe', 'paypal', 'mailchimp', 'zapier', etc.
  final String description;
  final Map<String, dynamic> config; // Encrypted configuration data
  final bool isActive;
  final String? lastTestedAt;
  final String? lastTestResult; // 'success', 'failed', 'pending'
  final String? lastTestMessage;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String createdBy;
  final String updatedBy;

  IntegrationSetting({
    required this.id,
    required this.name,
    required this.category,
    required this.provider,
    required this.description,
    required this.config,
    this.isActive = true,
    this.lastTestedAt,
    this.lastTestResult,
    this.lastTestMessage,
    required this.createdAt,
    required this.updatedAt,
    required this.createdBy,
    required this.updatedBy,
  });

  /// Create from Supabase JSON
  factory IntegrationSetting.fromJson(Map<String, dynamic> json) {
    return IntegrationSetting(
      id: json['id'] as String,
      name: json['name'] as String,
      category: json['category'] as String,
      provider: json['provider'] as String,
      description: json['description'] as String? ?? '',
      config: json['config'] as Map<String, dynamic>? ?? {},
      isActive: json['is_active'] as bool? ?? true,
      lastTestedAt: json['last_tested_at'] as String?,
      lastTestResult: json['last_test_result'] as String?,
      lastTestMessage: json['last_test_message'] as String?,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
      createdBy: json['created_by'] as String,
      updatedBy: json['updated_by'] as String,
    );
  }

  /// Convert to Supabase JSON
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'category': category,
      'provider': provider,
      'description': description,
      'config': config,
      'is_active': isActive,
      'last_tested_at': lastTestedAt,
      'last_test_result': lastTestResult,
      'last_test_message': lastTestMessage,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
      'created_by': createdBy,
      'updated_by': updatedBy,
    };
  }

  /// Create a copy with updated fields
  IntegrationSetting copyWith({
    String? id,
    String? name,
    String? category,
    String? provider,
    String? description,
    Map<String, dynamic>? config,
    bool? isActive,
    String? lastTestedAt,
    String? lastTestResult,
    String? lastTestMessage,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? createdBy,
    String? updatedBy,
  }) {
    return IntegrationSetting(
      id: id ?? this.id,
      name: name ?? this.name,
      category: category ?? this.category,
      provider: provider ?? this.provider,
      description: description ?? this.description,
      config: config ?? this.config,
      isActive: isActive ?? this.isActive,
      lastTestedAt: lastTestedAt ?? this.lastTestedAt,
      lastTestResult: lastTestResult ?? this.lastTestResult,
      lastTestMessage: lastTestMessage ?? this.lastTestMessage,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      createdBy: createdBy ?? this.createdBy,
      updatedBy: updatedBy ?? this.updatedBy,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;

    return other is IntegrationSetting &&
        other.id == id &&
        other.name == name &&
        other.category == category &&
        other.provider == provider &&
        other.description == description &&
        mapEquals(other.config, config) &&
        other.isActive == isActive &&
        other.lastTestedAt == lastTestedAt &&
        other.lastTestResult == lastTestResult &&
        other.lastTestMessage == lastTestMessage &&
        other.createdAt == createdAt &&
        other.updatedAt == updatedAt &&
        other.createdBy == createdBy &&
        other.updatedBy == updatedBy;
  }

  @override
  int get hashCode {
    return Object.hash(
      id,
      name,
      category,
      provider,
      description,
      config,
      isActive,
      lastTestedAt,
      lastTestResult,
      lastTestMessage,
      createdAt,
      updatedAt,
      createdBy,
      updatedBy,
    );
  }
}

/// Predefined integration providers
class IntegrationProvider {
  final String id;
  final String name;
  final String category;
  final String description;
  final List<IntegrationField> fields;
  final String? testEndpoint;
  final String? documentationUrl;

  const IntegrationProvider({
    required this.id,
    required this.name,
    required this.category,
    required this.description,
    required this.fields,
    this.testEndpoint,
    this.documentationUrl,
  });
}

/// Field definition for integration configuration
class IntegrationField {
  final String key;
  final String label;
  final String type; // 'text', 'password', 'url', 'select'
  final bool required;
  final String? placeholder;
  final String? helpText;
  final List<String>? options; // For select type

  const IntegrationField({
    required this.key,
    required this.label,
    required this.type,
    this.required = false,
    this.placeholder,
    this.helpText,
    this.options,
  });
}

/// Predefined integration providers
class IntegrationProviders {
  static const List<IntegrationProvider> providers = [
    // Payment Gateways
    IntegrationProvider(
      id: 'stripe',
      name: 'Stripe',
      category: 'payment',
      description: 'Accept payments via Stripe',
      fields: [
        IntegrationField(
          key: 'api_key',
          label: 'API Key',
          type: 'password',
          required: true,
          placeholder: 'sk_live_...',
          helpText: 'Your Stripe secret API key',
        ),
        IntegrationField(
          key: 'webhook_secret',
          label: 'Webhook Secret',
          type: 'password',
          placeholder: 'whsec_...',
          helpText: 'Webhook signing secret for verifying events',
        ),
      ],
      testEndpoint: 'https://api.stripe.com/v1/balance',
      documentationUrl: 'https://stripe.com/docs/api',
    ),
    IntegrationProvider(
      id: 'paypal',
      name: 'PayPal',
      category: 'payment',
      description: 'Accept payments via PayPal',
      fields: [
        IntegrationField(
          key: 'client_id',
          label: 'Client ID',
          type: 'text',
          required: true,
          helpText: 'Your PayPal REST API client ID',
        ),
        IntegrationField(
          key: 'client_secret',
          label: 'Client Secret',
          type: 'password',
          required: true,
          helpText: 'Your PayPal REST API secret',
        ),
        IntegrationField(
          key: 'mode',
          label: 'Mode',
          type: 'select',
          required: true,
          options: ['sandbox', 'live'],
          helpText: 'Sandbox for testing, Live for production',
        ),
      ],
      testEndpoint: 'https://api.paypal.com/v1/oauth2/token',
      documentationUrl: 'https://developer.paypal.com/docs/api/overview/',
    ),

    // Email Marketing
    IntegrationProvider(
      id: 'mailchimp',
      name: 'Mailchimp',
      category: 'email',
      description: 'Email marketing and automation',
      fields: [
        IntegrationField(
          key: 'api_key',
          label: 'API Key',
          type: 'password',
          required: true,
          placeholder: 'xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx-us1',
          helpText: 'Your Mailchimp API key',
        ),
        IntegrationField(
          key: 'server_prefix',
          label: 'Server Prefix',
          type: 'text',
          required: true,
          placeholder: 'us1',
          helpText: 'Server prefix from your API key (e.g., us1, us2)',
        ),
      ],
      testEndpoint: 'https://{dc}.api.mailchimp.com/3.0/ping',
      documentationUrl: 'https://mailchimp.com/developer/',
    ),

    // Automation
    IntegrationProvider(
      id: 'zapier',
      name: 'Zapier',
      category: 'automation',
      description: 'Connect with 5000+ apps',
      fields: [
        IntegrationField(
          key: 'webhook_url',
          label: 'Webhook URL',
          type: 'url',
          required: true,
          placeholder: 'https://hooks.zapier.com/hooks/catch/...',
          helpText: 'Your Zapier webhook URL',
        ),
      ],
      documentationUrl: 'https://zapier.com/help/create/code-webhooks',
    ),

    // Accounting
    IntegrationProvider(
      id: 'xero',
      name: 'Xero',
      category: 'accounting',
      description: 'Accounting software integration',
      fields: [
        IntegrationField(
          key: 'client_id',
          label: 'Client ID',
          type: 'text',
          required: true,
          helpText: 'Your Xero OAuth 2.0 client ID',
        ),
        IntegrationField(
          key: 'client_secret',
          label: 'Client Secret',
          type: 'password',
          required: true,
          helpText: 'Your Xero OAuth 2.0 client secret',
        ),
        IntegrationField(
          key: 'tenant_id',
          label: 'Tenant ID',
          type: 'text',
          helpText: 'Your Xero organization tenant ID',
        ),
      ],
      testEndpoint: 'https://api.xero.com/connections',
      documentationUrl: 'https://developer.xero.com/documentation/',
    ),

    // Custom Webhook
    IntegrationProvider(
      id: 'custom_webhook',
      name: 'Custom Webhook',
      category: 'webhook',
      description: 'Send data to any webhook endpoint',
      fields: [
        IntegrationField(
          key: 'webhook_url',
          label: 'Webhook URL',
          type: 'url',
          required: true,
          placeholder: 'https://example.com/webhook',
          helpText: 'The endpoint to send webhook data to',
        ),
        IntegrationField(
          key: 'secret',
          label: 'Secret Key',
          type: 'password',
          placeholder: 'Optional secret for signing requests',
          helpText: 'Used to verify webhook authenticity',
        ),
        IntegrationField(
          key: 'method',
          label: 'HTTP Method',
          type: 'select',
          required: true,
          options: ['POST', 'PUT', 'PATCH'],
          helpText: 'HTTP method for webhook requests',
        ),
      ],
    ),

    // SMS
    IntegrationProvider(
      id: 'twilio',
      name: 'Twilio',
      category: 'sms',
      description: 'Send SMS notifications - \$15.50 free trial credit',
      fields: [
        IntegrationField(
          key: 'account_sid',
          label: 'Account SID',
          type: 'text',
          required: true,
          placeholder: 'ACxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx',
          helpText: 'Your Twilio Account SID',
        ),
        IntegrationField(
          key: 'auth_token',
          label: 'Auth Token',
          type: 'password',
          required: true,
          helpText: 'Your Twilio Auth Token',
        ),
        IntegrationField(
          key: 'from_number',
          label: 'From Number',
          type: 'text',
          required: true,
          placeholder: '+1234567890',
          helpText: 'Your Twilio phone number',
        ),
      ],
      testEndpoint:
          'https://api.twilio.com/2010-04-01/Accounts/{AccountSid}.json',
      documentationUrl: 'https://www.twilio.com/docs/usage/api',
    ),

    // Plivo - Free trial, often cheaper than Twilio
    IntegrationProvider(
      id: 'plivo',
      name: 'Plivo',
      category: 'sms',
      description: 'Send SMS notifications - Free trial, competitive pricing',
      fields: [
        IntegrationField(
          key: 'auth_id',
          label: 'Auth ID',
          type: 'text',
          required: true,
          placeholder: 'MAxxxxxxxxxxxxxxxx',
          helpText: 'Your Plivo Auth ID',
        ),
        IntegrationField(
          key: 'auth_token',
          label: 'Auth Token',
          type: 'password',
          required: true,
          helpText: 'Your Plivo Auth Token',
        ),
        IntegrationField(
          key: 'from_number',
          label: 'From Number',
          type: 'text',
          required: true,
          placeholder: '+1234567890',
          helpText: 'Your Plivo phone number',
        ),
      ],
      testEndpoint: 'https://api.plivo.com/v1/Account/{AuthId}/',
      documentationUrl: 'https://www.plivo.com/docs/',
    ),

    // Sinch - Best free tier (25K minutes free calling, free inbound SMS)
    IntegrationProvider(
      id: 'sinch',
      name: 'Sinch',
      category: 'sms',
      description: 'Send SMS notifications - Best free tier available',
      fields: [
        IntegrationField(
          key: 'service_plan_id',
          label: 'Service Plan ID',
          type: 'text',
          required: true,
          placeholder: 'xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx',
          helpText: 'Your Sinch Service Plan ID',
        ),
        IntegrationField(
          key: 'api_token',
          label: 'API Token',
          type: 'password',
          required: true,
          helpText: 'Your Sinch API Token',
        ),
        IntegrationField(
          key: 'from_number',
          label: 'From Number',
          type: 'text',
          required: true,
          placeholder: '+1234567890',
          helpText: 'Your Sinch phone number',
        ),
      ],
      testEndpoint:
          'https://us.sms.api.sinch.com/xms/v1/{ServicePlanId}/batches',
      documentationUrl: 'https://developers.sinch.com/docs/sms/',
    ),

    // Telnyx - Developer-friendly, competitive pricing
    IntegrationProvider(
      id: 'telnyx',
      name: 'Telnyx',
      category: 'sms',
      description: 'Send SMS notifications - Free trial, developer-friendly',
      fields: [
        IntegrationField(
          key: 'api_key',
          label: 'API Key',
          type: 'password',
          required: true,
          helpText: 'Your Telnyx API Key',
        ),
        IntegrationField(
          key: 'from_number',
          label: 'From Number',
          type: 'text',
          required: true,
          placeholder: '+1234567890',
          helpText: 'Your Telnyx phone number (in E.164 format)',
        ),
      ],
      testEndpoint: 'https://api.telnyx.com/v2/messaging_profiles',
      documentationUrl: 'https://developers.telnyx.com/',
    ),
  ];

  /// Get provider by ID
  static IntegrationProvider? getProvider(String id) {
    try {
      return providers.firstWhere((p) => p.id == id);
    } catch (e) {
      return null;
    }
  }

  /// Get providers by category
  static List<IntegrationProvider> getProvidersByCategory(String category) {
    return providers.where((p) => p.category == category).toList();
  }

  /// Get all categories
  static List<String> getCategories() {
    return providers.map((p) => p.category).toSet().toList()..sort();
  }
}

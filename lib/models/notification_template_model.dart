/// Model for notification templates
class NotificationTemplateModel {
  final String id;
  final String name;
  final String description;
  final String category; // 'quote', 'invoice', 'user', 'system', 'custom'
  final String
  triggerEvent; // 'quote_created', 'quote_approved', 'user_registered', etc.
  final String title; // Template for notification title (supports variables)
  final String body; // Template for notification body (supports variables)
  final String? actionUrl; // Optional URL to navigate to when clicked
  final Map<String, String>?
  variables; // Available variables and their descriptions
  final bool isActive;
  final bool isSystemTemplate; // System templates cannot be deleted
  final String createdBy;
  final DateTime createdAt;
  final DateTime updatedAt;

  NotificationTemplateModel({
    required this.id,
    required this.name,
    required this.description,
    required this.category,
    required this.triggerEvent,
    required this.title,
    required this.body,
    this.actionUrl,
    this.variables,
    required this.isActive,
    required this.isSystemTemplate,
    required this.createdBy,
    required this.createdAt,
    required this.updatedAt,
  });

  factory NotificationTemplateModel.fromJson(Map<String, dynamic> json) {
    return NotificationTemplateModel(
      id: json['id'] as String,
      name: json['name'] as String,
      description: json['description'] as String? ?? '',
      category: json['category'] as String,
      triggerEvent: json['trigger_event'] as String,
      title: json['title'] as String,
      body: json['body'] as String,
      actionUrl: json['action_url'] as String?,
      variables: json['variables'] != null
          ? Map<String, String>.from(json['variables'] as Map)
          : null,
      isActive: json['is_active'] as bool? ?? true,
      isSystemTemplate: json['is_system_template'] as bool? ?? false,
      createdBy: json['created_by'] as String,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'description': description,
      'category': category,
      'trigger_event': triggerEvent,
      'title': title,
      'body': body,
      'action_url': actionUrl,
      'variables': variables,
      'is_active': isActive,
      'is_system_template': isSystemTemplate,
      'created_by': createdBy,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  /// Replace variables in template text
  String replaceVariables(String template, Map<String, String> values) {
    String result = template;
    for (final entry in values.entries) {
      result = result.replaceAll('{{${entry.key}}}', entry.value);
    }
    return result;
  }

  /// Get rendered title with actual values
  String renderTitle(Map<String, String> values) {
    return replaceVariables(title, values);
  }

  /// Get rendered body with actual values
  String renderBody(Map<String, String> values) {
    return replaceVariables(body, values);
  }

  NotificationTemplateModel copyWith({
    String? id,
    String? name,
    String? description,
    String? category,
    String? triggerEvent,
    String? title,
    String? body,
    String? actionUrl,
    Map<String, String>? variables,
    bool? isActive,
    bool? isSystemTemplate,
    String? createdBy,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return NotificationTemplateModel(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      category: category ?? this.category,
      triggerEvent: triggerEvent ?? this.triggerEvent,
      title: title ?? this.title,
      body: body ?? this.body,
      actionUrl: actionUrl ?? this.actionUrl,
      variables: variables ?? this.variables,
      isActive: isActive ?? this.isActive,
      isSystemTemplate: isSystemTemplate ?? this.isSystemTemplate,
      createdBy: createdBy ?? this.createdBy,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

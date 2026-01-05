/// Model for system activity logs
class SystemLogModel {
  final String id;
  final String logLevel; // 'info', 'warning', 'error', 'critical'
  final String
  category; // 'auth', 'quote', 'item', 'client', 'user', 'system', etc.
  final String action; // 'create', 'update', 'delete', 'login', 'logout', etc.
  final String message;
  final String?
  userId; // User who performed the action (null for system actions)
  final String? userName; // Cached user name for performance
  final String? entityType; // 'quote', 'item', 'client', 'user', etc.
  final String? entityId; // ID of the affected entity
  final Map<String, dynamic>? metadata; // Additional context data
  final String? ipAddress;
  final String? userAgent;
  final DateTime createdAt;

  SystemLogModel({
    required this.id,
    required this.logLevel,
    required this.category,
    required this.action,
    required this.message,
    this.userId,
    this.userName,
    this.entityType,
    this.entityId,
    this.metadata,
    this.ipAddress,
    this.userAgent,
    required this.createdAt,
  });

  factory SystemLogModel.fromJson(Map<String, dynamic> json) {
    return SystemLogModel(
      id: json['id'] as String,
      logLevel: json['log_level'] as String,
      category: json['category'] as String,
      action: json['action'] as String,
      message: json['message'] as String,
      userId: json['user_id'] as String?,
      userName: json['user_name'] as String?,
      entityType: json['entity_type'] as String?,
      entityId: json['entity_id'] as String?,
      metadata: json['metadata'] as Map<String, dynamic>?,
      ipAddress: json['ip_address'] as String?,
      userAgent: json['user_agent'] as String?,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'log_level': logLevel,
      'category': category,
      'action': action,
      'message': message,
      'user_id': userId,
      'user_name': userName,
      'entity_type': entityType,
      'entity_id': entityId,
      'metadata': metadata,
      'ip_address': ipAddress,
      'user_agent': userAgent,
      'created_at': createdAt.toIso8601String(),
    };
  }

  /// Get color for log level
  static String getLogLevelColor(String level) {
    switch (level.toLowerCase()) {
      case 'info':
        return '#2196F3'; // Blue
      case 'warning':
        return '#FF9800'; // Orange
      case 'error':
        return '#F44336'; // Red
      case 'critical':
        return '#9C27B0'; // Purple
      default:
        return '#757575'; // Grey
    }
  }

  /// Get icon for category
  static String getLogCategoryIcon(String category) {
    switch (category.toLowerCase()) {
      case 'auth':
        return 'login';
      case 'quote':
        return 'description';
      case 'item':
        return 'inventory';
      case 'client':
        return 'business';
      case 'user':
        return 'person';
      case 'system':
        return 'settings';
      case 'permission':
        return 'admin_panel_settings';
      case 'report':
        return 'analytics';
      default:
        return 'info';
    }
  }
}

/// Model for persistent notifications stored in user_notifications table
/// This is the new notification system that replaces the old one
class AppNotification {
  final String id;
  final String userId;
  final String title;
  final String body;
  final String?
  category; // e.g., 'permissions', 'inventory', 'workflow', 'access_request', 'system'
  final String?
  kind; // Fine-grained event ID: USER_PERMISSIONS_UPDATED, CLIENT_CREATED, etc.
  final String? severity; // e.g., 'info', 'warning', 'critical'
  final DateTime createdAt;

  // State fields
  final DateTime? readAt; // null = unread, non-null = read
  final DateTime? archivedAt; // null = not archived, non-null = archived
  final DateTime? snoozedUntil; // for "Remove from popup temporarily"
  final bool muted; // for muting this particular notification from popup

  // Optional metadata (routing info, deep links, entity IDs, etc.)
  final Map<String, dynamic> meta;

  AppNotification({
    required this.id,
    required this.userId,
    required this.title,
    required this.body,
    this.category,
    this.kind,
    this.severity,
    required this.createdAt,
    this.readAt,
    this.archivedAt,
    this.snoozedUntil,
    this.muted = false,
    Map<String, dynamic>? meta,
  }) : meta = meta ?? {};

  /// Helper methods for category checks
  bool get isPermissionsChange => category == "permissions";
  bool get isInventory => category == "inventory";
  bool get isWorkflow => category == "workflow";
  bool get isAccessRequest => category == "access_request";
  bool get isSystem => category == "system";
  bool get isChat => category == "chat";

  /// Computed getters
  bool get isRead => readAt != null;
  bool get isArchived => archivedAt != null;
  bool get isSnoozed =>
      snoozedUntil != null && snoozedUntil!.isAfter(DateTime.now());

  /// Check if notification should appear in popup
  /// Rules: unread, unarchived, not muted, not snoozed (or snooze time passed)
  bool get isInPopup {
    if (isArchived) return false;
    if (muted) return false;
    if (isRead) return false;
    if (isSnoozed) return false;
    return true;
  }

  /// Create from Supabase database row
  factory AppNotification.fromMap(Map<String, dynamic> map) {
    return AppNotification(
      id: map['id'] as String,
      userId: map['user_id'] as String,
      title: map['title'] as String,
      body: map['body'] as String,
      category: map['category'] as String?,
      kind: map['kind'] as String?,
      severity: map['severity'] as String?,
      createdAt: DateTime.parse(map['created_at'] as String),
      readAt: map['read_at'] != null
          ? DateTime.parse(map['read_at'] as String)
          : null,
      archivedAt: map['archived_at'] != null
          ? DateTime.parse(map['archived_at'] as String)
          : null,
      snoozedUntil: map['snoozed_until'] != null
          ? DateTime.parse(map['snoozed_until'] as String)
          : null,
      muted: (map['muted'] as bool?) ?? false,
      meta: map['meta'] != null
          ? Map<String, dynamic>.from(map['meta'] as Map)
          : {},
    );
  }

  /// Convert to map for Supabase updates
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'user_id': userId,
      'title': title,
      'body': body,
      'category': category,
      'kind': kind,
      'severity': severity,
      'created_at': createdAt.toIso8601String(),
      'read_at': readAt?.toIso8601String(),
      'archived_at': archivedAt?.toIso8601String(),
      'snoozed_until': snoozedUntil?.toIso8601String(),
      'muted': muted,
      'meta': meta,
    };
  }

  /// Copy with method for immutable updates
  AppNotification copyWith({
    String? id,
    String? userId,
    String? title,
    String? body,
    String? category,
    String? kind,
    String? severity,
    DateTime? createdAt,
    DateTime? readAt,
    DateTime? archivedAt,
    DateTime? snoozedUntil,
    bool? muted,
    Map<String, dynamic>? meta,
  }) {
    return AppNotification(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      title: title ?? this.title,
      body: body ?? this.body,
      category: category ?? this.category,
      kind: kind ?? this.kind,
      severity: severity ?? this.severity,
      createdAt: createdAt ?? this.createdAt,
      readAt: readAt ?? this.readAt,
      archivedAt: archivedAt ?? this.archivedAt,
      snoozedUntil: snoozedUntil ?? this.snoozedUntil,
      muted: muted ?? this.muted,
      meta: meta ?? this.meta,
    );
  }

  @override
  String toString() {
    return 'AppNotification(id: $id, title: $title, isRead: $isRead, isArchived: $isArchived)';
  }
}

/// Filter enum for notification history
enum NotificationFilter { all, unread, read, archived }

class NotificationModel {
  final String id;
  final String userId; // ID of the user who should receive the notification
  final String title;
  final String message;
  final String type; // 'user_request', 'system', etc.
  final String? relatedId; // ID of the related entity (e.g., user request ID)
  final DateTime createdAt;
  final bool isRead;
  final DateTime? scheduledFor; // For scheduled notifications
  final bool isSent; // Whether scheduled notification has been sent
  final DateTime? snoozedUntil; // When notification is snoozed until
  final DateTime updatedAt;

  NotificationModel({
    required this.id,
    required this.userId,
    required this.title,
    required this.message,
    required this.type,
    this.relatedId,
    required this.createdAt,
    this.isRead = false,
    this.scheduledFor,
    this.isSent = true, // Default to true for immediate notifications
    this.snoozedUntil,
    DateTime? updatedAt,
  }) : updatedAt = updatedAt ?? createdAt;

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'userId': userId,
      'title': title,
      'message': message,
      'type': type,
      'relatedId': relatedId,
      'createdAt': createdAt.millisecondsSinceEpoch,
      'isRead': isRead,
      'scheduledFor': scheduledFor?.millisecondsSinceEpoch,
      'isSent': isSent,
      'snoozedUntil': snoozedUntil?.millisecondsSinceEpoch,
      'updatedAt': updatedAt.millisecondsSinceEpoch,
    };
  }

  factory NotificationModel.fromMap(Map<String, dynamic> map, String id) {
    return NotificationModel(
      id: id,
      userId: (map['userId'] as String?) ?? '',
      title: (map['title'] as String?) ?? '',
      message: (map['message'] as String?) ?? '',
      type: (map['type'] as String?) ?? '',
      relatedId: map['relatedId'] as String?,
      createdAt: map['createdAt'] != null
          ? DateTime.fromMillisecondsSinceEpoch(map['createdAt'] as int)
          : DateTime.now(),
      isRead: (map['isRead'] as bool?) ?? false,
      scheduledFor: map['scheduledFor'] != null
          ? DateTime.fromMillisecondsSinceEpoch(map['scheduledFor'] as int)
          : null,
      isSent: (map['isSent'] as bool?) ?? true,
      snoozedUntil: map['snoozedUntil'] != null
          ? DateTime.fromMillisecondsSinceEpoch(map['snoozedUntil'] as int)
          : null,
      updatedAt: map['updatedAt'] != null
          ? DateTime.fromMillisecondsSinceEpoch(map['updatedAt'] as int)
          : DateTime.now(),
    );
  }

  NotificationModel copyWith({
    String? id,
    String? userId,
    String? title,
    String? message,
    String? type,
    String? relatedId,
    DateTime? createdAt,
    bool? isRead,
    DateTime? scheduledFor,
    bool? isSent,
    DateTime? snoozedUntil,
    DateTime? updatedAt,
  }) {
    return NotificationModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      title: title ?? this.title,
      message: message ?? this.message,
      type: type ?? this.type,
      relatedId: relatedId ?? this.relatedId,
      createdAt: createdAt ?? this.createdAt,
      isRead: isRead ?? this.isRead,
      scheduledFor: scheduledFor ?? this.scheduledFor,
      isSent: isSent ?? this.isSent,
      snoozedUntil: snoozedUntil ?? this.snoozedUntil,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

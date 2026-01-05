class Conversation {
  Conversation({
    required this.id,
    required this.user1Id,
    required this.user2Id,
    required this.createdAt,
    required this.otherUserId,
    required this.otherUsername,
    this.lastMessage,
    this.lastMessageAt,
  });

  /// ID of the conversation
  final String id;

  /// ID of the first user in the conversation
  final String user1Id;

  /// ID of the second user in the conversation
  final String user2Id;

  /// Date and time when the conversation was created
  final DateTime createdAt;

  /// ID of the other user (not the current user)
  final String otherUserId;

  /// Username of the other user
  final String otherUsername;

  /// Last message content (optional)
  final String? lastMessage;

  /// Last message timestamp (optional)
  final DateTime? lastMessageAt;

  Conversation.fromMap({
    required Map<String, dynamic> map,
    required String myUserId,
  })  : id = map['id'] as String,
        user1Id = map['user1_id'] as String,
        user2Id = map['user2_id'] as String,
        createdAt = DateTime.parse(map['created_at'] as String),
        otherUserId = myUserId == map['user1_id']
            ? map['user2_id'] as String
            : map['user1_id'] as String,
        otherUsername = (map['other_username'] as String?) ?? '',
        lastMessage = map['last_message'] as String?,
        lastMessageAt = map['last_message_at'] != null
            ? DateTime.parse(map['last_message_at'] as String)
            : null;
}


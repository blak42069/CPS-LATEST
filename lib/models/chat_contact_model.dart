class ChatContactModel {
  final String id;
  final String firstName;
  final String lastName;
  final String? email;
  final String? profilePicture;
  final DateTime? lastMessageAt;
  final String? lastMessagePreview;
  final int unreadCount;

  ChatContactModel({
    required this.id,
    required this.firstName,
    required this.lastName,
    this.email,
    this.profilePicture,
    this.lastMessageAt,
    this.lastMessagePreview,
    this.unreadCount = 0,
  });

  String get fullName => '$firstName $lastName';
  String get displayName =>
      fullName.trim().isEmpty ? (email ?? 'Unknown') : fullName;
  bool get hasUnread => unreadCount > 0;

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'first_name': firstName,
      'last_name': lastName,
      'email': email,
      'profile_picture': profilePicture,
      'last_message_at': lastMessageAt?.toIso8601String(),
      'last_message_preview': lastMessagePreview,
      'unread_count': unreadCount,
    };
  }

  factory ChatContactModel.fromMap(Map<String, dynamic> map) {
    return ChatContactModel(
      id: map['id'] as String,
      firstName: map['first_name'] as String? ?? '',
      lastName: map['last_name'] as String? ?? '',
      email: map['email'] as String?,
      profilePicture: map['profile_picture'] as String?,
      lastMessageAt: map['last_message_at'] != null
          ? DateTime.parse(map['last_message_at'] as String)
          : null,
      lastMessagePreview: map['last_message_preview'] as String?,
      unreadCount: (map['unread_count'] as int?) ?? 0,
    );
  }

  ChatContactModel copyWith({
    String? id,
    String? firstName,
    String? lastName,
    String? email,
    String? profilePicture,
    DateTime? lastMessageAt,
    String? lastMessagePreview,
    int? unreadCount,
  }) {
    return ChatContactModel(
      id: id ?? this.id,
      firstName: firstName ?? this.firstName,
      lastName: lastName ?? this.lastName,
      email: email ?? this.email,
      profilePicture: profilePicture ?? this.profilePicture,
      lastMessageAt: lastMessageAt ?? this.lastMessageAt,
      lastMessagePreview: lastMessagePreview ?? this.lastMessagePreview,
      unreadCount: unreadCount ?? this.unreadCount,
    );
  }
}

import 'dart:convert';

class Message {
  Message({
    required this.id,
    required this.profileId,
    required this.content,
    required this.createdAt,
    required this.isMine,
    required this.chatId,
    this.deliveredAt,
    this.readAt,
    this.attachmentUrl,
    this.attachmentFileName,
    this.attachmentFileSize,
    this.attachmentExpiresAt,
    this.attachmentCaption,
  });

  /// ID of the message
  final String id;

  /// ID of the user who posted the message
  final String profileId;

  /// Text content of the message
  final String content;

  /// Date and time when the message was created
  final DateTime createdAt;

  /// Whether the message is sent by the user or not.
  final bool isMine;

  /// ID of the chat/conversation this message belongs to
  final String chatId;

  /// Date and time when the message was delivered (optional)
  final DateTime? deliveredAt;

  /// Date and time when the message was read (optional)
  final DateTime? readAt;

  final String? attachmentUrl;
  final String? attachmentFileName;
  final int? attachmentFileSize;
  final DateTime? attachmentExpiresAt;
  final String? attachmentCaption;

  /// Check if message is delivered
  bool get isDelivered => deliveredAt != null;

  /// Check if message is read
  bool get isRead => readAt != null;

  /// Get message status: 'sent', 'delivered', or 'read'
  String get status {
    if (readAt != null) return 'read';
    if (deliveredAt != null) return 'delivered';
    return 'sent';
  }

  Message.fromMap({required Map<String, dynamic> map, required String myUserId})
    : id = map['id'] as String,
      // Support both 'profile_id' and 'sender_id' column names
      profileId = (map['profile_id'] ?? map['sender_id']) as String,
      content = map['content'] as String,
      createdAt = DateTime.parse(map['created_at'] as String),
      isMine = myUserId == ((map['profile_id'] ?? map['sender_id']) as String),
      chatId = map['chat_id'] as String,
      deliveredAt = _parseDateTime(map['delivered_at']),
      readAt = _parseDateTime(map['read_at']),
      attachmentUrl = _extractAttachmentField(map['content'], 'url') as String?,
      attachmentFileName =
          _extractAttachmentField(map['content'], 'filename') as String?,
      attachmentFileSize =
          _extractAttachmentField(map['content'], 'size') as int?,
      attachmentExpiresAt = _parseDateTime(
        _extractAttachmentField(map['content'], 'expiresAt'),
      ),
      attachmentCaption =
          _extractAttachmentField(map['content'], 'caption') as String?;

  static DateTime? _parseDateTime(dynamic value) {
    if (value == null) return null;
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
    return null;
  }

  static dynamic _extractAttachmentField(dynamic content, String key) {
    try {
      if (content is String) {
        final c = content.trim();
        if (c.startsWith('{') && c.endsWith('}')) {
          final map = _tryParseJson(c);
          if (map != null && map['type'] == 'attachment') {
            return map[key];
          }
        }
      } else if (content is Map) {
        final map = content as Map<String, dynamic>;
        if (map['type'] == 'attachment') {
          return map[key];
        }
      }
    } catch (_) {}
    return null;
  }

  static Map<String, dynamic>? _tryParseJson(String s) {
    try {
      return _jsonDecode(s);
    } catch (_) {
      return null;
    }
  }

  static Map<String, dynamic> _jsonDecode(String s) {
    return (jsonDecode(s) as Map).cast<String, dynamic>();
  }
}

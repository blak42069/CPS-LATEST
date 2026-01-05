import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:emoji_picker_flutter/emoji_picker_flutter.dart';
import 'package:intl/intl.dart';
import 'dart:convert';
import 'package:url_launcher/url_launcher.dart';
import 'package:file_selector/file_selector.dart';

import '../models/message.dart';
import '../services/presence_service.dart';
import '../services/file_picker_service.dart';
import '../services/edge_function_service.dart';
import '../utils/platform_helper.dart';
import '../utils/supabase_config.dart';
import '../utils/constants.dart';
import '../utils/helpers.dart';
import '../screens/user_profile_view_screen.dart';
import 'chat_constants.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

DateTime _toSouthAfricaTime(DateTime dateTime) {
  return Helpers.toSouthAfricaTime(dateTime);
}

DateTime _southAfricaNow() => _toSouthAfricaTime(DateTime.now());

/// Helper function to format full date and time for message timestamp
String _formatMessageDateTime(DateTime dateTime) {
  return Helpers.formatChatTimestamp(dateTime);
}

/// Helper function to get date separator text
String? _getDateSeparatorText(DateTime dateTime) {
  final saNow = _southAfricaNow();
  final saDateTime = _toSouthAfricaTime(dateTime);
  final today = DateTime(saNow.year, saNow.month, saNow.day);
  final messageDate = DateTime(
    saDateTime.year,
    saDateTime.month,
    saDateTime.day,
  );

  // If message is from today
  if (messageDate == today) {
    return 'Today';
  }

  // If message is from yesterday
  final yesterday = today.subtract(const Duration(days: 1));
  if (messageDate == yesterday) {
    return 'Yesterday';
  }

  // If message is within last 7 days, show day name
  final daysDifference = today.difference(messageDate).inDays;
  if (daysDifference <= 7) {
    final dayFormat = DateFormat(
      'EEEE',
    ); // Full day name (Monday, Tuesday, etc.)
    return dayFormat.format(saDateTime);
  }

  // If message is older than 7 days, show date
  final dateFormat = DateFormat('dd/MM/yyyy');
  return dateFormat.format(saDateTime);
}

/// Helper function to check if two messages are on different days
bool _isDifferentDay(DateTime date1, DateTime date2) {
  final d1Sa = _toSouthAfricaTime(date1);
  final d2Sa = _toSouthAfricaTime(date2);
  final d1 = DateTime(d1Sa.year, d1Sa.month, d1Sa.day);
  final d2 = DateTime(d2Sa.year, d2Sa.month, d2Sa.day);
  return d1 != d2;
}

class _SendMessageIntent extends Intent {
  const _SendMessageIntent();
}

class _InsertNewlineIntent extends Intent {
  const _InsertNewlineIntent();
}

/// Helper function to mark message as delivered (can be called from anywhere)
Future<void> _markMessageAsDeliveredHelper(String messageId) async {
  try {
    final now = DateTime.now().toIso8601String();

    // Update message delivered_at
    await supabase
        .from('messages')
        .update({'delivered_at': now})
        .eq('id', messageId)
        .isFilter('delivered_at', null); // Only update if not already delivered

    // Note: The real-time subscription will catch the UPDATE event and update the UI
    // No need to manually refresh here
  } catch (e) {
    debugPrint('Error marking message as delivered: $e');
  }
}

/// Page to chat with someone.
///
/// Displays chat bubbles as a ListView and TextField to enter new chat.
class ChatPage extends StatefulWidget {
  const ChatPage({
    super.key,
    required this.chatId,
    required this.otherUserId,
    required this.otherUsername,
  });

  final String chatId;
  final String otherUserId;
  final String otherUsername;

  static Route<void> route({
    required String chatId,
    required String otherUserId,
    required String otherUsername,
  }) {
    return MaterialPageRoute(
      builder: (context) => ChatPage(
        chatId: chatId,
        otherUserId: otherUserId,
        otherUsername: otherUsername,
      ),
    );
  }

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  Stream<List<Message>> _messagesStream = Stream<List<Message>>.value([]);
  Map<String, dynamic>? _otherUserDetails;
  Map<String, dynamic>? _myUserDetails;
  RealtimeChannel? _messagesChannel;
  final StreamController<List<Message>> _messagesController =
      StreamController<List<Message>>.broadcast();
  final List<Message> _currentMessages = [];
  StreamSubscription<List<Message>>? _supabaseStreamSubscription;
  final ScrollController _scrollController = ScrollController();
  Timer? _pollingTimer; // Polling fallback for when real-time fails
  int _pollingBackoffSeconds = 2;

  // Scroll to bottom indicator state
  bool _isUserScrolledUp = false;
  int _newMessagesCount = 0;
  String? _lastMessageIdWhenScrolledUp;
  bool _isAtBottom = true;
  String? _myUserId; // users.id (not auth.users.id)

  @override
  void initState() {
    super.initState();
    // Initialize stream controller stream immediately
    _messagesStream = _messagesController.stream;
    // Add scroll listener to track user scroll position
    _scrollController.addListener(_onScroll);
    // Then initialize user ID and streams
    _initializeUserId();
    _loadOtherUserDetails();
    _loadMyUserDetails();
  }

  Future<void> _loadOtherUserDetails() async {
    try {
      final data = await supabase
          .from('users')
          .select('*')
          .eq('id', widget.otherUserId)
          .maybeSingle();
      if (!mounted) return;
      setState(() {
        _otherUserDetails = data == null
            ? null
            : {
                'id': data['id'],
                'firstName': data['first_name'],
                'lastName': data['last_name'],
                'email': data['email'],
                'phone': data['phone'],
                'profilePicture': data['profile_picture'],
                'lastSeenAt': _parseMaybeDateTime(data['last_seen_at']),
              };
      });
    } catch (_) {}
  }

  Future<void> _loadMyUserDetails() async {
    try {
      if (_myUserId == null) return;
      final data = await supabase
          .from('users')
          .select('*')
          .eq('id', _myUserId!)
          .maybeSingle();
      if (!mounted) return;
      setState(() {
        _myUserDetails = data == null
            ? null
            : {
                'id': data['id'],
                'firstName': data['first_name'],
                'lastName': data['last_name'],
                'email': data['email'],
                'phone': data['phone'],
                'profilePicture': data['profile_picture'],
                'lastSeenAt': _parseMaybeDateTime(data['last_seen_at']),
              };
      });
    } catch (_) {}
  }

  DateTime? _parseMaybeDateTime(dynamic value) {
    if (value == null) return null;
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
    return null;
  }

  void _showOtherUserProfile(BuildContext context) {
    UserProfileViewScreen.showAsModal(
      context,
      userId: widget.otherUserId,
      fallbackUsername: widget.otherUsername,
    );
  }

  Future<void> _initializeUserId() async {
    try {
      // Get the current user's users.id from auth_id
      final authUserId = supabase.auth.currentUser!.id;
      final myUserRecord = await supabase
          .from('users')
          .select('id')
          .eq('auth_id', authUserId)
          .single();
      _myUserId = myUserRecord['id'] as String;

      // Now initialize the stream and subscriptions
      _initializeStreams();
      // Load my user details after getting user ID
      _loadMyUserDetails();
    } catch (e) {
      debugPrint('Error initializing user ID: $e');
      if (mounted) {
        context.showErrorSnackBar(message: 'Failed to load chat');
      }
    }
  }

  void _initializeStreams() {
    if (_myUserId == null) return;

    // Create a combined stream that merges Supabase stream with manual updates
    final supabaseStream = supabase
        .from('messages')
        .stream(primaryKey: ['id'])
        .eq('chat_id', widget.chatId)
        .order('created_at')
        .map(
          (maps) => maps
              .map((map) => Message.fromMap(map: map, myUserId: _myUserId!))
              .toList(),
        );

    // Subscribe to Supabase stream and merge with local cache
    // This ensures real-time status updates aren't overwritten
    _supabaseStreamSubscription = supabaseStream.listen((messages) {
      debugPrint('📡 Supabase stream emitted ${messages.length} messages');

      // Merge stream messages with existing cache, preserving real-time status updates
      // Real-time UPDATE events take precedence over stream data
      bool hasChanges = false;
      for (final message in messages) {
        final index = _currentMessages.indexWhere((m) => m.id == message.id);
        if (index != -1) {
          // Preserve status updates from real-time events
          // Real-time UPDATE events take precedence over stream data
          final existing = _currentMessages[index];

          // Determine which read status is newer (if both exist, compare timestamps)
          DateTime? newerReadAt;
          if (existing.isRead && message.isRead) {
            // Both have read status - use the later timestamp
            if (existing.readAt != null && message.readAt != null) {
              newerReadAt = existing.readAt!.isAfter(message.readAt!)
                  ? existing.readAt
                  : message.readAt;
            } else if (existing.readAt != null) {
              newerReadAt = existing.readAt;
            } else if (message.readAt != null) {
              newerReadAt = message.readAt;
            }
          } else if (existing.isRead) {
            // Existing has read status, keep it
            newerReadAt = existing.readAt;
          } else if (message.isRead) {
            // Stream has read status, use it
            newerReadAt = message.readAt;
          }

          // Determine which delivered status is newer
          DateTime? newerDeliveredAt;
          if (existing.isDelivered && message.isDelivered) {
            // Both have delivered status - use the later timestamp
            if (existing.deliveredAt != null && message.deliveredAt != null) {
              newerDeliveredAt =
                  existing.deliveredAt!.isAfter(message.deliveredAt!)
                  ? existing.deliveredAt
                  : message.deliveredAt;
            } else if (existing.deliveredAt != null) {
              newerDeliveredAt = existing.deliveredAt;
            } else if (message.deliveredAt != null) {
              newerDeliveredAt = message.deliveredAt;
            }
          } else if (existing.isDelivered) {
            // Existing has delivered status, keep it
            newerDeliveredAt = existing.deliveredAt;
          } else if (message.isDelivered) {
            // Stream has delivered status, use it
            newerDeliveredAt = message.deliveredAt;
          }

          // Check if we need to update (only if status or content changed)
          final needsUpdate =
              existing.content != message.content ||
              existing.deliveredAt != newerDeliveredAt ||
              existing.readAt != newerReadAt;

          if (needsUpdate) {
            // Merge: use the newer status from either source
            _currentMessages[index] = Message(
              id: message.id,
              profileId: message.profileId,
              content: message.content,
              createdAt: message.createdAt,
              isMine: message.isMine,
              chatId: message.chatId,
              deliveredAt: newerDeliveredAt,
              readAt: newerReadAt,
            );
            hasChanges = true;
            debugPrint(
              '📡 Stream: Merged message ${message.id} - delivered=${newerDeliveredAt != null}, read=${newerReadAt != null}',
            );
          }
        } else {
          // New message from stream, add it
          _currentMessages.add(message);
          hasChanges = true;
          debugPrint('📡 Stream: Added new message ${message.id} from stream');
        }
      }

      // Don't remove messages that aren't in the stream yet - they might be:
      // 1. Just added via onMessageSent (waiting for stream to catch up)
      // 2. Just received via real-time INSERT (waiting for stream to catch up)
      // The stream will eventually include them, so we keep them in the cache

      // Only update stream if there were actual changes
      if (hasChanges) {
        // Sort by creation time
        _currentMessages.sort((a, b) => a.createdAt.compareTo(b.createdAt));

        // Update new messages count if user has scrolled up
        _updateNewMessagesCount();

        // Create a new list instance to ensure StreamBuilder detects the change
        final updatedList = List<Message>.from(_currentMessages);

        if (!_messagesController.isClosed) {
          _messagesController.add(updatedList);
          debugPrint(
            '📡 Stream subscription: Updated stream with ${updatedList.length} messages',
          );
        }

        // Auto-scroll to bottom if user is at bottom
        if (_shouldAutoScrollToBottom() && mounted) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && _scrollController.hasClients) {
              _scrollController.animateTo(
                _scrollController.position.maxScrollExtent,
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeOut,
              );
            }
          });
        }
      }
    });

    // Stream is already initialized in initState, just load messages
    // Load initial messages
    _refreshMessages();

    // Subscribe to realtime updates for this conversation
    _subscribeToRealtime();

    _startPolling();

    // Mark existing messages as delivered and conversation as read when opened
    _markExistingMessagesAsDelivered();
    _markConversationAsRead();
  }

  /// Start polling for new messages as a fallback when real-time fails
  void _startPolling({int? intervalSeconds}) {
    _pollingTimer?.cancel();
    final interval = Duration(
      seconds: intervalSeconds ?? _pollingBackoffSeconds,
    );
    _pollingTimer = Timer.periodic(interval, (timer) async {
      if (!mounted || _myUserId == null) {
        timer.cancel();
        return;
      }
      await _checkForNewMessages();
      await _refreshOutgoingMessageStatuses();
    });
  }

  /// Check for new messages that might have been missed by real-time
  Future<void> _checkForNewMessages() async {
    try {
      if (_currentMessages.isEmpty) return;

      // Check for messages created after our latest message
      final newMessages = await supabase
          .from('messages')
          .select()
          .eq('chat_id', widget.chatId)
          .gt('created_at', _currentMessages.last.createdAt.toIso8601String())
          .order('created_at');

      if (newMessages.isNotEmpty) {
        debugPrint('📬 Polling found ${newMessages.length} new message(s)');

        // Add new messages to the list
        for (final map in newMessages as List) {
          final newMessage = Message.fromMap(
            map: map as Map<String, dynamic>,
            myUserId: _myUserId!,
          );

          final existingIndex = _currentMessages.indexWhere(
            (m) => m.id == newMessage.id,
          );
          if (existingIndex == -1) {
            _currentMessages.add(newMessage);
            debugPrint('📬 Polling: Added message ${newMessage.id}');
          }
        }

        // Sort and update stream
        _currentMessages.sort((a, b) => a.createdAt.compareTo(b.createdAt));
        final updatedList = List<Message>.from(_currentMessages);

        if (!_messagesController.isClosed) {
          _messagesController.add(updatedList);
        }

        // Mark as delivered/read if from other user
        for (final map in newMessages as List) {
          final senderId = map['sender_id'] as String?;
          if (senderId != null && senderId != _myUserId) {
            final messageId = map['id'] as String?;
            if (messageId != null) {
              await _markMessageAsDelivered(messageId);
              await _markMessageAsRead(messageId);
            }
          }
        }
      }
    } catch (e) {
      debugPrint('❌ Error polling for new messages: $e');
    }
  }

  DateTime? _parseDateTime(dynamic value) {
    if (value == null) return null;
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
    return null;
  }

  Future<void> _refreshOutgoingMessageStatuses() async {
    try {
      if (!mounted || _myUserId == null || _currentMessages.isEmpty) return;

      final pendingIds = _currentMessages
          .where((m) => m.isMine && (!m.isDelivered || !m.isRead))
          .map((m) => m.id)
          .toList();

      if (pendingIds.isEmpty) return;

      final idsToCheck = pendingIds.length > 40
          ? pendingIds.sublist(0, 40)
          : pendingIds;

      final rows = await supabase
          .from('messages')
          .select('id, delivered_at, read_at')
          .inFilter('id', idsToCheck);

      if (rows.isEmpty) return;

      var hasChanges = false;

      for (final row in rows as List) {
        final messageId = row['id'] as String?;
        if (messageId == null) continue;

        final index = _currentMessages.indexWhere((m) => m.id == messageId);
        if (index == -1) continue;

        final existing = _currentMessages[index];
        if (!existing.isMine) continue;

        final deliveredAt = _parseDateTime(row['delivered_at']);
        final readAt = _parseDateTime(row['read_at']);

        final newerDeliveredAt = deliveredAt ?? existing.deliveredAt;
        final newerReadAt = readAt ?? existing.readAt;

        final shouldUpdate =
            existing.deliveredAt != newerDeliveredAt ||
            existing.readAt != newerReadAt;
        if (!shouldUpdate) continue;

        _currentMessages[index] = Message(
          id: existing.id,
          profileId: existing.profileId,
          content: existing.content,
          createdAt: existing.createdAt,
          isMine: existing.isMine,
          chatId: existing.chatId,
          deliveredAt: newerDeliveredAt,
          readAt: newerReadAt,
        );
        hasChanges = true;
      }

      if (!hasChanges) return;

      final updatedList = List<Message>.from(_currentMessages);
      if (!_messagesController.isClosed) {
        _messagesController.add(updatedList);
      }
    } catch (e) {
      debugPrint('❌ Error refreshing outgoing message statuses: $e');
    }
  }

  /// Handle scroll events to detect if user has scrolled up
  void _onScroll() {
    if (!_scrollController.hasClients) return;

    final maxScroll = _scrollController.position.maxScrollExtent;
    final currentScroll = _scrollController.position.pixels;
    final threshold = 100.0; // Consider "at bottom" if within 100px of bottom

    // Check if user is at bottom
    final wasAtBottom = _isAtBottom;
    _isAtBottom = (maxScroll - currentScroll) <= threshold;

    // If user was at bottom and scrolled up, mark as scrolled up
    if (wasAtBottom && !_isAtBottom) {
      _isUserScrolledUp = true;
      if (_currentMessages.isNotEmpty) {
        _lastMessageIdWhenScrolledUp = _currentMessages.last.id;
        debugPrint(
          '👆 User scrolled up, last message ID: $_lastMessageIdWhenScrolledUp',
        );
      }
    }

    // If user scrolled back to bottom, reset scroll state
    if (!wasAtBottom && _isAtBottom) {
      _isUserScrolledUp = false;
      _newMessagesCount = 0;
      _lastMessageIdWhenScrolledUp = null;
      debugPrint('👇 User scrolled to bottom, resetting new message count');
    }
  }

  /// Check if there are new messages since user scrolled up
  void _updateNewMessagesCount() {
    if (!_isUserScrolledUp || _currentMessages.isEmpty) {
      _newMessagesCount = 0;
      return;
    }

    if (_lastMessageIdWhenScrolledUp == null) {
      _newMessagesCount = 0;
      return;
    }

    // Find the index of the last message when user scrolled up
    final lastIndex = _currentMessages.indexWhere(
      (m) => m.id == _lastMessageIdWhenScrolledUp,
    );
    if (lastIndex == -1) {
      // Last message not found, might have been deleted or replaced
      _newMessagesCount = 0;
      return;
    }

    // Count messages after the last message when user scrolled up
    final newCount = _currentMessages.length - lastIndex - 1;
    if (newCount != _newMessagesCount) {
      setState(() {
        _newMessagesCount = newCount;
      });
      debugPrint('📊 New messages count updated: $_newMessagesCount');
    }
  }

  /// Scroll to bottom and reset new message count
  void _scrollToBottom() {
    if (!_scrollController.hasClients) return;

    _scrollController.animateTo(
      _scrollController.position.maxScrollExtent,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
    );

    // Reset state after scrolling
    setState(() {
      _isUserScrolledUp = false;
      _newMessagesCount = 0;
      _lastMessageIdWhenScrolledUp = null;
      _isAtBottom = true;
    });
  }

  /// Check if we should auto-scroll to bottom when new message arrives
  bool _shouldAutoScrollToBottom() {
    // Auto-scroll if user is at bottom or hasn't manually scrolled up
    return _isAtBottom || !_isUserScrolledUp;
  }

  /// Build messages list with date separators
  Widget _buildMessagesList(List<Message> messages) {
    // Build list of items (messages + separators)
    final List<Widget> items = [];
    final otherFirstName = _otherUserDetails?['firstName'];
    final otherLastName = _otherUserDetails?['lastName'];
    final otherFullName = [
      if (otherFirstName is String && otherFirstName.trim().isNotEmpty)
        otherFirstName.trim(),
      if (otherLastName is String && otherLastName.trim().isNotEmpty)
        otherLastName.trim(),
    ].join(' ');

    for (int i = 0; i < messages.length; i++) {
      final message = messages[i];

      // Add date separator if needed
      if (i == 0) {
        // Always show separator before first message
        final separatorText = _getDateSeparatorText(message.createdAt);
        if (separatorText != null) {
          items.add(_DateSeparator(text: separatorText));
        }
      } else {
        // Check if date changed from previous message
        final previousMessage = messages[i - 1];
        if (_isDifferentDay(message.createdAt, previousMessage.createdAt)) {
          final separatorText = _getDateSeparatorText(message.createdAt);
          if (separatorText != null) {
            items.add(_DateSeparator(text: separatorText));
          }
        }
      }

      // Add message
      final otherProfilePicture = _otherUserDetails?['profilePicture'] as String?;
      final myProfilePicture = _myUserDetails?['profilePicture'] as String?;
      items.add(
        _ChatBubble(
          message: message,
          senderName: message.isMine
              ? 'You'
              : (otherFullName.isNotEmpty
                    ? otherFullName
                    : widget.otherUsername),
          profilePicture: message.isMine ? myProfilePicture : otherProfilePicture,
        ),
      );
    }

    return ListView.builder(
      controller: _scrollController,
      itemCount: items.length,
      itemBuilder: (context, index) => items[index],
    );
  }

  /// Mark existing undelivered messages from other user as delivered
  /// (Stream Chat: when receiving message.new, mark as delivered)
  Future<void> _markExistingMessagesAsDelivered() async {
    try {
      if (_myUserId == null) return;

      // Get conversation to find other user
      final chat = await supabase
          .from('conversations')
          .select('user1_id, user2_id')
          .eq('id', widget.chatId)
          .single();

      final user1Id = chat['user1_id'] as String;
      final user2Id = chat['user2_id'] as String;

      // Both user1Id and user2Id are users.id values, so compare directly
      final otherUserId = (user1Id == _myUserId) ? user2Id : user1Id;

      // Get all undelivered messages from other user
      final undeliveredMessages = await supabase
          .from('messages')
          .select('id')
          .eq('chat_id', widget.chatId)
          .eq('sender_id', otherUserId)
          .isFilter('delivered_at', null);

      if (undeliveredMessages.isEmpty) return;

      // Mark all as delivered (each call creates its own timestamp)
      for (final msg in undeliveredMessages as List) {
        await _markMessageAsDelivered(msg['id'] as String);
      }
    } catch (e) {
      // Ignore errors
    }
  }

  void _subscribeToRealtime() {
    _messagesChannel = supabase
        .channel('messages_${widget.chatId}')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'messages',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'chat_id',
            value: widget.chatId,
          ),
          callback: (payload) async {
            debugPrint(
              '📨 INSERT event received for message ${payload.newRecord['id']}',
            );
            final messageData = payload.newRecord;
            final senderId = messageData['sender_id'] as String?;

            // Use users.id for comparison (senderId is already users.id)
            if (_myUserId == null) {
              debugPrint('⚠️ _myUserId is null, cannot process message');
              return;
            }

            // Create Message object from the new record
            try {
              final newMessage = Message.fromMap(
                map: messageData,
                myUserId: _myUserId!,
              );

              final isFromMe = senderId == _myUserId;
              debugPrint(
                'INSERT: Parsed message ${newMessage.id} from ${isFromMe ? 'me' : 'other user'}, content: ${newMessage.content}',
              );

              // Add to current messages if not already present
              final existingIndex = _currentMessages.indexWhere(
                (m) => m.id == newMessage.id,
              );
              if (existingIndex == -1) {
                _currentMessages.add(newMessage);
                _currentMessages.sort(
                  (a, b) => a.createdAt.compareTo(b.createdAt),
                );

                // Update new messages count if user has scrolled up
                _updateNewMessagesCount();

                // Create a new list instance to ensure StreamBuilder detects the change
                final updatedList = List<Message>.from(_currentMessages);

                // Update stream immediately - this should trigger UI update
                if (!_messagesController.isClosed) {
                  _messagesController.add(updatedList);
                  debugPrint(
                    'INSERT: Added message ${newMessage.id} to stream, total: ${updatedList.length}',
                  );

                  // Auto-scroll to bottom only if user is at bottom
                  if (_shouldAutoScrollToBottom() && mounted) {
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (mounted && _scrollController.hasClients) {
                        _scrollController.animateTo(
                          _scrollController.position.maxScrollExtent,
                          duration: const Duration(milliseconds: 300),
                          curve: Curves.easeOut,
                        );
                      }
                    });
                  }
                } else {
                  debugPrint('INSERT: Stream controller is closed!');
                }
              } else {
                // Update existing message (in case status changed)
                _currentMessages[existingIndex] = newMessage;
                final updatedList = List<Message>.from(_currentMessages);
                if (!_messagesController.isClosed) {
                  _messagesController.add(updatedList);
                  debugPrint(
                    'INSERT: Updated existing message ${newMessage.id} in stream',
                  );
                }
              }
            } catch (e) {
              debugPrint('❌ Error parsing new message from realtime: $e');
              debugPrint('Message data: $messageData');
              // If parsing fails, refresh from database
              _refreshMessages();
            }

            // If message is from other user AND user is viewing this chat, mark as read
            // Delivery is handled globally by MessageDeliveryService when message arrives
            // Read status is only set when user is actively viewing the chat
            if (senderId != null &&
                _myUserId != null &&
                senderId != _myUserId) {
              final messageId = messageData['id'] as String?;
              if (messageId != null) {
                // Mark as read immediately since user is viewing the chat
                // This will show blue checkmarks to the sender
                debugPrint(
                  '✅ INSERT: Marking message $messageId as read (user actively viewing chat)',
                );
                await _markMessageAsRead(messageId);
              }
            }
          },
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'messages',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'chat_id',
            value: widget.chatId,
          ),
          callback: (payload) async {
            // Update message in cache when status changes (delivered/read)
            final messageData = payload.newRecord;
            final messageId = messageData['id'] as String?;
            if (messageId != null && _myUserId != null) {
              try {
                // Log the payload to debug
                final deliveredAt = messageData['delivered_at'];
                final readAt = messageData['read_at'];
                debugPrint(
                  '🔄 UPDATE event received for message $messageId: delivered_at=$deliveredAt, read_at=$readAt',
                );

                final updatedMessage = Message.fromMap(
                  map: messageData,
                  myUserId: _myUserId!,
                );

                // Find message in cache
                final index = _currentMessages.indexWhere(
                  (m) => m.id == messageId,
                );
                if (index != -1) {
                  final existing = _currentMessages[index];

                  // Check if status actually changed
                  final readStatusChanged =
                      updatedMessage.isRead != existing.isRead;
                  final deliveredStatusChanged =
                      updatedMessage.isDelivered != existing.isDelivered;
                  final contentChanged =
                      updatedMessage.content != existing.content;

                  // Check if timestamps are newer (for cases where both have status but timestamp is newer)
                  final readTimestampNewer =
                      updatedMessage.isRead &&
                      existing.isRead &&
                      updatedMessage.readAt != null &&
                      existing.readAt != null &&
                      updatedMessage.readAt!.isAfter(existing.readAt!);
                  final deliveredTimestampNewer =
                      updatedMessage.isDelivered &&
                      existing.isDelivered &&
                      updatedMessage.deliveredAt != null &&
                      existing.deliveredAt != null &&
                      updatedMessage.deliveredAt!.isAfter(
                        existing.deliveredAt!,
                      );

                  final shouldUpdate =
                      readStatusChanged ||
                      deliveredStatusChanged ||
                      contentChanged ||
                      readTimestampNewer ||
                      deliveredTimestampNewer;

                  if (shouldUpdate) {
                    // Replace existing message with updated one
                    _currentMessages[index] = updatedMessage;
                    debugPrint(
                      '✅ UPDATE: Updated message $messageId in cache: sent=${!updatedMessage.isDelivered && !updatedMessage.isRead}, delivered=${updatedMessage.isDelivered}, read=${updatedMessage.isRead}',
                    );

                    // Create a new list instance to ensure StreamBuilder detects the change
                    final updatedList = List<Message>.from(_currentMessages);

                    // Update stream immediately to reflect status change
                    if (!_messagesController.isClosed) {
                      _messagesController.add(updatedList);
                      debugPrint(
                        '✅ UPDATE: Stream updated with ${updatedList.length} messages',
                      );
                    }
                  } else {
                    debugPrint(
                      '⏭️ UPDATE: Message $messageId already has same or newer status, skipping',
                    );
                  }
                } else {
                  // If not found, add it (might be a new message that arrived via UPDATE before INSERT)
                  _currentMessages.add(updatedMessage);
                  _currentMessages.sort(
                    (a, b) => a.createdAt.compareTo(b.createdAt),
                  );
                  debugPrint(
                    '➕ UPDATE: Added message $messageId to cache: delivered=${updatedMessage.isDelivered}, read=${updatedMessage.isRead}',
                  );

                  // Create a new list instance to ensure StreamBuilder detects the change
                  final updatedList = List<Message>.from(_currentMessages);

                  // Update stream immediately
                  if (!_messagesController.isClosed) {
                    _messagesController.add(updatedList);
                    debugPrint(
                      '✅ UPDATE: Stream updated with ${updatedList.length} messages',
                    );
                  }
                }
              } catch (e) {
                debugPrint('❌ Error parsing updated message from realtime: $e');
                debugPrint('Payload data: $messageData');
                // If parsing fails, refresh from database
                await _refreshMessages();
              }
            } else {
              debugPrint('❌ UPDATE event received but messageId is null');
              // Fallback: refresh all messages
              await _refreshMessages();
            }
          },
        )
        .subscribe((status, [error]) {
          if (status == RealtimeSubscribeStatus.subscribed) {
            debugPrint(
              '✅ Successfully subscribed to real-time channel: messages_${widget.chatId}',
            );
            _pollingTimer?.cancel();
            _pollingBackoffSeconds = 2;
          } else if (status == RealtimeSubscribeStatus.timedOut) {
            debugPrint(
              '⏱️ Real-time subscription timed out for channel: messages_${widget.chatId}, retrying...',
            );
            // Retry subscription after a delay
            Future.delayed(const Duration(seconds: 2), () {
              if (mounted && _messagesChannel != null) {
                _messagesChannel!.unsubscribe();
                _subscribeToRealtime();
              }
            });
            _pollingBackoffSeconds = (_pollingBackoffSeconds * 2).clamp(2, 30);
            if (_pollingTimer == null) {
              _startPolling();
            }
          } else if (status == RealtimeSubscribeStatus.channelError) {
            debugPrint(
              '❌ Real-time subscription error for channel: messages_${widget.chatId}, error: $error',
            );
            // Retry subscription after a delay, especially for token expiration
            if (error != null && error.toString().contains('Token')) {
              debugPrint(
                '🔄 Token error detected, retrying subscription in 3 seconds...',
              );
              Future.delayed(const Duration(seconds: 3), () {
                if (mounted && _messagesChannel != null) {
                  _messagesChannel!.unsubscribe();
                  _subscribeToRealtime();
                }
              });
            } else {
              // For other errors, retry after a longer delay
              Future.delayed(const Duration(seconds: 5), () {
                if (mounted && _messagesChannel != null) {
                  _messagesChannel!.unsubscribe();
                  _subscribeToRealtime();
                }
              });
            }
            _pollingBackoffSeconds = (_pollingBackoffSeconds * 2).clamp(2, 30);
            if (_pollingTimer == null) {
              _startPolling();
            }
          }
        });

    debugPrint(
      '📡 Attempting to subscribe to real-time channel: messages_${widget.chatId}',
    );
  }

  /// Mark a message as delivered (Stream Chat: message.delivered event)
  Future<void> _markMessageAsDelivered(String messageId) async {
    await _markMessageAsDeliveredHelper(messageId);
  }

  /// Mark a message as read (Stream Chat: message.read event)
  Future<void> _markMessageAsRead(String messageId) async {
    try {
      final now = DateTime.now().toIso8601String();

      // Update message read_at
      await supabase
          .from('messages')
          .update({'read_at': now})
          .eq('id', messageId)
          .isFilter('read_at', null); // Only update if not already read

      // Note: The real-time subscription will catch the UPDATE event and update the UI
      // This will trigger an UPDATE event that the sender will receive, showing blue checkmarks
    } catch (e) {
      debugPrint('Error marking message as read: $e');
    }
  }

  /// Refresh messages from database
  Future<void> _refreshMessages() async {
    try {
      if (_myUserId == null) return;

      final messages = await supabase
          .from('messages')
          .select()
          .eq('chat_id', widget.chatId)
          .order('created_at');

      final refreshedMessages = (messages as List)
          .map(
            (map) => Message.fromMap(
              map: map as Map<String, dynamic>,
              myUserId: _myUserId!,
            ),
          )
          .toList();

      // Merge with existing cache to preserve any pending real-time updates
      // but ensure we have the latest status from database
      for (final message in refreshedMessages) {
        final index = _currentMessages.indexWhere((m) => m.id == message.id);
        if (index != -1) {
          // Update existing message with latest from database
          _currentMessages[index] = message;
        } else {
          // New message, add it
          _currentMessages.add(message);
        }
      }

      // Don't remove messages that aren't in the refreshed list - they might be:
      // 1. Just added via onMessageSent (waiting for database to catch up)
      // 2. Just received via real-time INSERT (waiting for database to catch up)
      // The database will eventually include them, so we keep them in the cache

      // Sort by creation time
      _currentMessages.sort((a, b) => a.createdAt.compareTo(b.createdAt));

      // Update new messages count if user has scrolled up
      _updateNewMessagesCount();

      // Create a new list instance to ensure StreamBuilder detects the change
      final updatedList = List<Message>.from(_currentMessages);

      if (!_messagesController.isClosed) {
        _messagesController.add(updatedList);
        debugPrint(
          '_refreshMessages: Updated stream with ${updatedList.length} messages',
        );
        // Auto-scroll to bottom after refresh only if user is at bottom
        if (_shouldAutoScrollToBottom() && mounted) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && _scrollController.hasClients) {
              _scrollController.jumpTo(
                _scrollController.position.maxScrollExtent,
              );
              // Update scroll state after jumping
              _isAtBottom = true;
              _isUserScrolledUp = false;
              _newMessagesCount = 0;
            }
          });
        }
      }
    } catch (e) {
      debugPrint('Error refreshing messages: $e');
    }
  }

  @override
  void dispose() {
    _pollingTimer?.cancel();
    _messagesChannel?.unsubscribe();
    _supabaseStreamSubscription?.cancel();
    _messagesController.close();
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  /// Mark conversation as read (Stream Chat: message.read event)
  /// This marks all messages in the channel as read when the channel is opened
  Future<void> _markConversationAsRead() async {
    try {
      if (_myUserId == null) return;

      final now = DateTime.now().toIso8601String();

      // Get conversation info to determine which user we are
      final chat = await supabase
          .from('conversations')
          .select('user1_id, user2_id')
          .eq('id', widget.chatId)
          .single();

      final user1Id = chat['user1_id'] as String;
      final user2Id = chat['user2_id'] as String;

      // Both user1Id and user2Id are users.id values, so compare directly
      final isUser1 = user1Id == _myUserId;
      final otherUserId = isUser1 ? user2Id : user1Id;

      // Get all unread messages from other user (Stream Chat: mark channel as read)
      final unreadMessages = await supabase
          .from('messages')
          .select('id, read_at, created_at')
          .eq('chat_id', widget.chatId)
          .eq('sender_id', otherUserId)
          .isFilter('read_at', null)
          .order('created_at', ascending: false);

      if (unreadMessages.isEmpty) return;

      // Mark all unread messages as read
      // This will trigger UPDATE events for each message, which the real-time subscription will catch
      final result = await supabase
          .from('messages')
          .update({'read_at': now})
          .eq('chat_id', widget.chatId)
          .eq('sender_id', otherUserId)
          .isFilter('read_at', null);

      debugPrint(
        '_markConversationAsRead: Updated ${(result as List).length} messages as read',
      );

      // Update conversation's updated_at timestamp
      await supabase
          .from('conversations')
          .update({'updated_at': now})
          .eq('id', widget.chatId);

      // Note: The real-time subscription will catch the UPDATE events and update the UI
      // Each message update will trigger a separate UPDATE event, which will update the cache
      // No need to manually refresh here
    } catch (e) {
      debugPrint('Error marking conversation as read: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final presenceService = PresenceService();

    return Scaffold(
      appBar: AppBar(
        title: StreamBuilder<Set<String>>(
          stream:
              presenceService.onlineUsersStream ??
              Stream<Set<String>>.value(presenceService.onlineUsers),
          initialData: presenceService.onlineUsers,
          builder: (context, snapshot) {
            final isOnline = (snapshot.data ?? const <String>{}).contains(
              widget.otherUserId,
            );
            final profilePicture =
                _otherUserDetails?['profilePicture'] as String?;
            final provider = Helpers.getProfileImageProvider(profilePicture);
            final nameParts = widget.otherUsername
                .trim()
                .split(RegExp(r'\s+'))
                .where((p) => p.isNotEmpty)
                .toList();
            final initials = nameParts.isEmpty
                ? '?'
                : nameParts
                      .take(2)
                      .map((p) => p.characters.first.toUpperCase())
                      .join();
            final statusColor = isOnline
                ? Colors.green
                : AppConstants.errorColor;
            return InkWell(
              onTap: () => _showOtherUserProfile(context),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundImage: provider,
                    backgroundColor: AppConstants.primaryColor.withValues(
                      alpha: 0.3,
                    ),
                    child: provider == null
                        ? Text(
                            initials,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          )
                        : null,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.otherUsername,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 18,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        UserStatusText(userId: widget.otherUserId),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: ShapeDecoration(
                      color: statusColor.withValues(alpha: 0.18),
                      shape: StadiumBorder(
                        side: BorderSide(
                          color: statusColor.withValues(alpha: 0.8),
                        ),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          isOnline ? 'Online' : 'Offline',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: statusColor,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Container(
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: statusColor.withValues(alpha: 0.8),
                              width: 2,
                            ),
                          ),
                          child: Center(
                            child: Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(
                                color: statusColor,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
      body: StreamBuilder<List<Message>>(
        stream: _messagesStream,
        builder: (context, snapshot) {
          if (snapshot.hasData) {
            final messages = snapshot.data!;
            return Stack(
              children: [
                Column(
                  children: [
                    Expanded(
                      child: messages.isEmpty
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(24.0),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Icons.chat_bubble_outline_rounded,
                                      size: 80,
                                      color: colorScheme.onSurface.withValues(
                                        alpha: 0.5,
                                      ),
                                    ),
                                    const SizedBox(height: 24),
                                    Text(
                                      'Start your conversation',
                                      style: theme.textTheme.titleLarge
                                          ?.copyWith(
                                            color: colorScheme.onSurface,
                                            fontWeight: FontWeight.w600,
                                          ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      'Send a message to ${widget.otherUsername}',
                                      style: theme.textTheme.bodyMedium
                                          ?.copyWith(
                                            color: colorScheme.onSurface
                                                .withValues(alpha: 0.7),
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          : _buildMessagesList(messages),
                    ),
                    _MessageBar(
                      chatId: widget.chatId,
                      onMessageSent: (messageData) {
                        // Immediately add message to cache for instant UI update
                        if (messageData != null && _myUserId != null) {
                          try {
                            final newMessage = Message.fromMap(
                              map: messageData,
                              myUserId: _myUserId!,
                            );

                            // Add to cache if not already present
                            if (!_currentMessages.any(
                              (m) => m.id == newMessage.id,
                            )) {
                              _currentMessages.add(newMessage);
                              _currentMessages.sort(
                                (a, b) => a.createdAt.compareTo(b.createdAt),
                              );

                              // Update new messages count if user has scrolled up
                              _updateNewMessagesCount();

                              // Create a new list instance to ensure StreamBuilder detects the change
                              final updatedList = List<Message>.from(
                                _currentMessages,
                              );

                              // Update stream immediately to show message
                              if (!_messagesController.isClosed) {
                                _messagesController.add(updatedList);
                                debugPrint(
                                  'onMessageSent: Added message ${newMessage.id} to stream, total: ${updatedList.length}',
                                );
                                // Auto-scroll to bottom only if user is at bottom
                                if (_shouldAutoScrollToBottom() && mounted) {
                                  WidgetsBinding.instance.addPostFrameCallback((
                                    _,
                                  ) {
                                    if (mounted &&
                                        _scrollController.hasClients) {
                                      _scrollController.animateTo(
                                        _scrollController
                                            .position
                                            .maxScrollExtent,
                                        duration: const Duration(
                                          milliseconds: 300,
                                        ),
                                        curve: Curves.easeOut,
                                      );
                                    }
                                  });
                                }
                              }
                            } else {
                              debugPrint(
                                'Message ${newMessage.id} already in cache, skipping',
                              );
                            }
                          } catch (e) {
                            debugPrint('Error parsing sent message: $e');
                            // If parsing fails, refresh from database
                            _refreshMessages();
                          }
                        } else {
                          debugPrint(
                            'onMessageSent called with null messageData, refreshing...',
                          );
                          // Fallback: refresh messages after sending
                          _refreshMessages();
                        }
                      },
                    ),
                  ],
                ),
                // Scroll to bottom indicator
                if (_newMessagesCount > 0 && _isUserScrolledUp)
                  Positioned(
                    bottom: 80, // Position above message bar
                    right: 16,
                    child: _ScrollToBottomButton(
                      newMessagesCount: _newMessagesCount,
                      onTap: _scrollToBottom,
                    ),
                  ),
              ],
            );
          } else {
            return preloader;
          }
        },
      ),
    );
  }
}

/// Set of widget that contains TextField and Button to submit message
class _MessageBar extends StatefulWidget {
  const _MessageBar({required this.chatId, this.onMessageSent});

  final String chatId;
  final void Function(Map<String, dynamic>?)? onMessageSent;

  @override
  State<_MessageBar> createState() => _MessageBarState();
}

class _MessageBarState extends State<_MessageBar> {
  late final TextEditingController _textController;
  bool _showEmojiPicker = false;
  late final FocusNode _focusNode;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    // Ensure focus is maintained when widget is built
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_showEmojiPicker && !_focusNode.hasFocus) {
        _focusNode.requestFocus();
      }
    });

    return Column(
      children: [
        Material(
          color: colorScheme.surface,
          elevation: 8,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 8.0,
                vertical: 4.0,
              ),
              child: Row(
                children: [
                  IconButton(
                    icon: Icon(
                      _showEmojiPicker
                          ? Icons.keyboard_rounded
                          : Icons.emoji_emotions_rounded,
                      color: colorScheme.primary,
                    ),
                    onPressed: () {
                      setState(() {
                        _showEmojiPicker = !_showEmojiPicker;
                        if (_showEmojiPicker) {
                          _focusNode.unfocus();
                        } else {
                          // Request focus when closing emoji picker
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            if (mounted) {
                              _focusNode.requestFocus();
                            }
                          });
                        }
                      });
                    },
                    tooltip: 'Emoji',
                  ),
                  IconButton(
                    icon: Icon(
                      Icons.attach_file_rounded,
                      color: colorScheme.primary,
                    ),
                    onPressed: () async {
                      await _attachFile();
                    },
                    tooltip: 'Attach File',
                  ),
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        color: colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: Shortcuts(
                        shortcuts: const <ShortcutActivator, Intent>{
                          SingleActivator(LogicalKeyboardKey.enter):
                              _SendMessageIntent(),
                          SingleActivator(
                            LogicalKeyboardKey.enter,
                            shift: true,
                          ): _InsertNewlineIntent(),
                        },
                        child: Actions(
                          actions: <Type, Action<Intent>>{
                            _SendMessageIntent:
                                CallbackAction<_SendMessageIntent>(
                                  onInvoke: (intent) {
                                    _submitMessage();
                                    return null;
                                  },
                                ),
                            _InsertNewlineIntent:
                                CallbackAction<_InsertNewlineIntent>(
                                  onInvoke: (intent) {
                                    _insertNewline();
                                    return null;
                                  },
                                ),
                          },
                          child: TextField(
                            keyboardType: TextInputType.multiline,
                            maxLines: null,
                            textInputAction: TextInputAction.send,
                            autofocus: true,
                            controller: _textController,
                            focusNode: _focusNode,
                            onSubmitted: (_) => _submitMessage(),
                            style: theme.textTheme.bodyLarge?.copyWith(
                              color: colorScheme.onSurface,
                            ),
                            decoration: InputDecoration(
                              hintText: 'Type a message',
                              hintStyle: theme.textTheme.bodyLarge?.copyWith(
                                color: colorScheme.onSurface.withValues(
                                  alpha: 0.5,
                                ),
                              ),
                              border: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: () => _submitMessage(),
                    style: FilledButton.styleFrom(
                      shape: const CircleBorder(),
                      padding: const EdgeInsets.all(12),
                      backgroundColor: colorScheme.primary,
                      foregroundColor: colorScheme.onPrimary,
                    ),
                    child: const Icon(Icons.send_rounded),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (_showEmojiPicker)
          SizedBox(
            height: 250,
            child: Builder(
              builder: (context) {
                final emojiColorScheme = Theme.of(context).colorScheme;
                return EmojiPicker(
                  onEmojiSelected: (category, emoji) {
                    final text = _textController.text;
                    final selection = _textController.selection;
                    final newText = text.replaceRange(
                      selection.start,
                      selection.end,
                      emoji.emoji,
                    );
                    _textController.value = TextEditingValue(
                      text: newText,
                      selection: TextSelection.collapsed(
                        offset: selection.start + emoji.emoji.length,
                      ),
                    );
                  },
                  config: Config(
                    height: 256,
                    checkPlatformCompatibility: true,
                    emojiViewConfig: EmojiViewConfig(
                      emojiSizeMax: 28 * (1.0),
                      backgroundColor: emojiColorScheme.surface,
                    ),
                    skinToneConfig: const SkinToneConfig(),
                    categoryViewConfig: const CategoryViewConfig(),
                    bottomActionBarConfig: const BottomActionBarConfig(
                      enabled: true,
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }

  @override
  void initState() {
    super.initState();
    _textController = TextEditingController();
    _focusNode = FocusNode();
    _focusNode.addListener(() {
      if (_focusNode.hasFocus) {
        setState(() {
          _showEmojiPicker = false;
        });
      }
    });
    // Request focus after the first frame to ensure the field is always focused
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_showEmojiPicker) {
        _focusNode.requestFocus();
      }
    });
  }

  @override
  void dispose() {
    // Unfocus when leaving the chat page
    _focusNode.unfocus();
    _textController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _insertNewline() {
    final text = _textController.text;
    final selection = _textController.selection;
    final start = selection.start < 0 ? text.length : selection.start;
    final end = selection.end < 0 ? text.length : selection.end;

    final newText = text.replaceRange(start, end, '\n');
    _textController.value = TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(offset: start + 1),
    );
  }

  Future<void> _attachFile() async {
    XFile? picked;
    try {
      picked = await FilePickerService.pickDocument();
      if (picked == null) {
        // User cancelled or no file selected
        return;
      }
    } catch (e) {
      // Handle file picker errors
      if (!mounted) return;
      final errorMessage = e.toString();
      context.showErrorSnackBar(
        message: 'Error selecting file: ${errorMessage.contains('Permission') ? 'Permission denied. Please grant file access.' : errorMessage}',
      );
      return;
    }
    
    try {

      final name = picked.name;
      final bytes = await picked.readAsBytes();
      final size = bytes.length;

      // Validate file size (50MB limit, but base64 increases size by ~33%)
      // So we limit to ~37MB to account for base64 encoding
      const maxSizeBeforeBase64 = 37 * 1024 * 1024; // 37MB
      if (size > maxSizeBeforeBase64) {
        if (!mounted) return;
        context.showErrorSnackBar(
          message: 'File size exceeds 37MB limit. Please choose a smaller file.',
        );
        return;
      }

      final b64 = base64Encode(bytes);
      final edge = EdgeFunctionService();
      Map<String, dynamic> result;
      
      try {
        result = await edge.callEdgeFunction(
          functionName: 'upload-temp-file',
          body: {'name': name, 'b64': b64},
          baseUrl: SupabaseConfig.supabaseUrl,
        );
      } catch (firstError) {
        // Try with edge base URL as fallback
        try {
          String baseUrl = SupabaseConfig.edgeBaseUrl;
          if (PlatformHelper.isAndroid && baseUrl.contains('localhost')) {
            baseUrl = baseUrl.replaceFirst('localhost', '10.0.2.2');
          }
          result = await edge.callEdgeFunction(
            functionName: 'upload-temp-file',
            body: {'name': name, 'b64': b64},
            baseUrl: baseUrl,
          );
        } catch (secondError) {
          if (!mounted) return;
          final errorMessage = firstError.toString();
          context.showErrorSnackBar(
            message: 'Failed to upload attachment: ${errorMessage.contains('timeout') ? 'Upload timeout. File may be too large.' : errorMessage}',
          );
          return;
        }
      }

      // Check for error in response
      if (result.containsKey('error')) {
        if (!mounted) return;
        final errorMsg = result['error'] as String? ?? 'Unknown error';
        context.showErrorSnackBar(
          message: 'Upload failed: $errorMsg',
        );
        return;
      }

      final url = result['url'] as String?;
      final expiresAtStr = result['expiresAt'] as String?;
      DateTime? expiresAt = expiresAtStr != null
          ? DateTime.tryParse(expiresAtStr)
          : null;
      expiresAt ??= DateTime.now().add(const Duration(hours: 24));
      
      await _sendAttachmentMessage(
        name: name,
        url: url,
        size: size,
        expiresAt: expiresAt,
      );
    } catch (e) {
      if (!mounted) return;
      final errorMessage = e.toString();
      context.showErrorSnackBar(
        message: 'Failed to upload attachment: ${errorMessage.contains('timeout') ? 'Upload timeout. Please try a smaller file.' : errorMessage}',
      );
    }
  }

  Future<void> _sendAttachmentMessage({
    required String name,
    required String? url,
    required int size,
    required DateTime expiresAt,
    String? caption,
  }) async {
    if (url == null || url.isEmpty) {
      if (!mounted) return;
      context.showErrorSnackBar(message: 'Upload failed');
      return;
    }
    final currentUser = supabase.auth.currentUser;
    if (currentUser == null) {
      if (!mounted) return;
      context.showErrorSnackBar(
        message: 'You must be logged in to send messages',
      );
      return;
    }
    final authUserId = currentUser.id;
    try {
      final myUserRecord = await supabase
          .from('users')
          .select('id')
          .eq('auth_id', authUserId)
          .single();
      final myUserId = myUserRecord['id'] as String;
      final conversation = await supabase
          .from('conversations')
          .select('user1_id, user2_id')
          .eq('id', widget.chatId)
          .single();
      final user1Id = conversation['user1_id'] as String;
      final user2Id = conversation['user2_id'] as String;
      final senderUserId = myUserId;
      final receiverUserId = (user1Id == myUserId) ? user2Id : user1Id;
      final contentMap = {
        'type': 'attachment',
        'url': url,
        'filename': name,
        'size': size,
        'expiresAt': expiresAt.toIso8601String(),
        if (caption != null && caption.isNotEmpty) 'caption': caption,
      };
      final response = await supabase
          .from('messages')
          .insert({
            'sender_id': senderUserId,
            'receiver_id': receiverUserId,
            'content': jsonEncode(contentMap),
            'chat_id': widget.chatId,
          })
          .select()
          .single();
      if (widget.onMessageSent != null) {
        widget.onMessageSent!.call(response);
      }
    } on PostgrestException catch (error) {
      if (!mounted) return;
      context.showErrorSnackBar(
        message: 'Failed to send attachment: ${error.message}',
      );
    } catch (_) {
      if (!mounted) return;
      context.showErrorSnackBar(message: 'Failed to send attachment');
    }
  }

  void _submitMessage() async {
    final text = _textController.text.trim();
    if (text.isEmpty) {
      return;
    }

    // Get current user ID
    final currentUser = supabase.auth.currentUser;
    if (currentUser == null) {
      debugPrint('❌ Cannot send message: User not authenticated');
      if (mounted) {
        context.showErrorSnackBar(
          message: 'You must be logged in to send messages',
        );
      }
      return;
    }

    final authUserId = currentUser.id;
    debugPrint('📤 Attempting to send message: "$text"');
    debugPrint('   Auth User ID: $authUserId');
    debugPrint('   Chat ID: ${widget.chatId}');

    // Close emoji picker when sending
    if (_showEmojiPicker) {
      setState(() {
        _showEmojiPicker = false;
      });
    }
    _textController.clear();

    try {
      // Get the current user's users.id from auth_id
      // messages table uses users.id, not auth.users.id
      final myUserRecord = await supabase
          .from('users')
          .select('id')
          .eq('auth_id', authUserId)
          .single();
      final myUserId = myUserRecord['id'] as String;

      // Get conversation to determine receiver_id
      // The conversation has user1_id and user2_id which are users.id values
      debugPrint('📤 Fetching conversation details...');
      final conversation = await supabase
          .from('conversations')
          .select('user1_id, user2_id')
          .eq('id', widget.chatId)
          .single();

      final user1Id = conversation['user1_id'] as String;
      final user2Id = conversation['user2_id'] as String;

      // Determine which user is the receiver
      // Both user1Id and user2Id are already users.id values
      final senderUserId = myUserId;
      final receiverUserId = (user1Id == myUserId) ? user2Id : user1Id;

      debugPrint('📤 Sender (users.id): $senderUserId');
      debugPrint('📤 Receiver (users.id): $receiverUserId');

      // Insert message using sender_id, receiver_id, and chat_id
      // Message starts with "sent" status (single grey checkmark)
      // Delivery will be handled by MessageDeliveryService when recipient receives it
      debugPrint('📤 Inserting message into database...');
      final response = await supabase
          .from('messages')
          .insert({
            'sender_id': senderUserId,
            'receiver_id': receiverUserId,
            'content': text,
            'chat_id': widget.chatId,
          })
          .select()
          .single();

      debugPrint('✅ Message inserted successfully');
      debugPrint('   Response: $response');

      final messageId = response['id'] as String;
      debugPrint(
        '📤 Message $messageId sent - status: sent (single checkmark)',
      );
      debugPrint('   → Will be marked as delivered when recipient receives it');
      debugPrint('   → Will be marked as read when recipient views the chat');

      // Immediately notify parent to add message to cache for instant UI update
      if (widget.onMessageSent != null) {
        debugPrint('📤 Calling onMessageSent callback...');
        widget.onMessageSent!.call(response);
      } else {
        debugPrint('⚠️ onMessageSent callback is null');
      }

      // Delivery status handled by global service and realtime

      // Update conversation's updated_at timestamp
      try {
        await supabase
            .from('conversations')
            .update({'updated_at': DateTime.now().toIso8601String()})
            .eq('id', widget.chatId);
        debugPrint('✅ Conversation updated_at timestamp updated');
      } catch (e) {
        debugPrint('⚠️ Failed to update conversation timestamp: $e');
        // Don't fail the whole operation if this fails
      }

      // Create notification for the recipient
      try {
        // Get receiver's auth_id to create notification
        final receiverUserRecord = await supabase
            .from('users')
            .select('auth_id')
            .eq('id', receiverUserId)
            .single();
        final receiverAuthId = receiverUserRecord['auth_id'] as String;

        // Get sender's username for notification
        final senderProfile = await supabase
            .from('profiles')
            .select('username')
            .eq('id', senderUserId)
            .single();
        final senderUsername = senderProfile['username'] as String;

        // Create notification in user_notifications table (AppNotification model)
        await supabase.from('user_notifications').insert({
          'user_id':
              receiverAuthId, // user_notifications.user_id uses auth.users.id
          'title': 'New message from $senderUsername',
          'body': text.length > 100 ? '${text.substring(0, 100)}...' : text,
          'category': 'chat',
          'kind': 'NEW_MESSAGE',
          'severity': 'info',
          'created_at': DateTime.now().toIso8601String(),
          'read_at': null,
          'meta': {
            'chat_id': widget.chatId,
            'sender_id': senderUserId, // users.id
            'message_id': messageId,
          },
        });
        debugPrint('✅ Notification created for recipient');
      } catch (e) {
        debugPrint('⚠️ Failed to create notification: $e');
        // Don't fail the whole operation if notification creation fails
      }

      // Request focus again after sending message so user can continue typing
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_showEmojiPicker) {
          _focusNode.requestFocus();
        }
      });
    } on PostgrestException catch (error) {
      debugPrint('❌ PostgrestException: ${error.message}');
      debugPrint('   Code: ${error.code}');
      debugPrint('   Details: ${error.details}');
      debugPrint('   Hint: ${error.hint}');
      if (!mounted) return;
      context.showErrorSnackBar(
        message: 'Failed to send message: ${error.message}',
      );
    } catch (error, stackTrace) {
      debugPrint('❌ Unexpected error sending message: $error');
      debugPrint('   Stack trace: $stackTrace');
      if (!mounted) return;
      context.showErrorSnackBar(
        message: 'Failed to send message: ${error.toString()}',
      );
    }
  }
}

class _ChatBubble extends StatelessWidget {
  const _ChatBubble({
    required this.message,
    required this.senderName,
    this.profilePicture,
  });

  final Message message;
  final String senderName;
  final String? profilePicture;

  Widget _buildStatusIndicator(BuildContext context) {
    if (!message.isMine) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    // Status indicators following WhatsApp/Stream Chat pattern:
    // sent: single checkmark (onPrimary with opacity)
    // delivered: double checkmark (onPrimary with opacity)
    // read: double checkmark (Blue/Distinct color)

    // Use onPrimary for sent/delivered to ensure visibility on primary background
    final sentColor = colorScheme.onPrimary.withValues(alpha: 0.7);
    final deliveredColor = colorScheme.onPrimary.withValues(alpha: 0.7);

    // For read status, use a distinct blue color
    // Determine if background is dark or light to choose appropriate blue
    final isDarkBackground =
        ThemeData.estimateBrightnessForColor(colorScheme.primary) ==
        Brightness.dark;
    final readColor = isDarkBackground ? Colors.lightBlueAccent : Colors.blue;

    if (message.isRead) {
      // Read: double checkmark in blue
      return Icon(Icons.done_all_rounded, size: 16, color: readColor);
    } else if (message.isDelivered) {
      // Delivered: double checkmark in onPrimary with opacity
      return Icon(Icons.done_all_rounded, size: 16, color: deliveredColor);
    } else {
      // Sent: single checkmark in onPrimary with opacity
      return Icon(Icons.done_rounded, size: 16, color: sentColor);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isAttachment = message.attachmentUrl != null;
    Widget contentWidget;
    if (isAttachment) {
      final url = message.attachmentUrl!;
      final name = message.attachmentFileName ?? 'Attachment';
      final size = message.attachmentFileSize;
      final expires =
          message.attachmentExpiresAt ??
          message.createdAt.add(const Duration(hours: 24));
      final now = DateTime.now();
      final expired = now.isAfter(expires);
      final remaining = expired ? Duration.zero : expires.difference(now);
      final remainingText = expired
          ? 'Expired'
          : (remaining.inHours >= 1
                ? 'Expires in ${remaining.inHours}h'
                : 'Expires in ${remaining.inMinutes}m');
      contentWidget = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.attach_file_rounded,
                color: message.isMine
                    ? colorScheme.onPrimary
                    : colorScheme.onSurface,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '$name${size != null ? ' · ${(size / (1024 * 1024)).toStringAsFixed(2)} MB' : ''}',
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: message.isMine
                        ? colorScheme.onPrimary
                        : colorScheme.onSurface,
                    height: 1.4,
                    fontWeight: FontWeight.w600,
                  ),
                  overflow: TextOverflow.ellipsis,
                  maxLines: 2,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              FilledButton.tonal(
                onPressed: expired
                    ? null
                    : () async {
                        final uri = Uri.parse(url);
                        await launchUrl(
                          uri,
                          mode: LaunchMode.externalApplication,
                        );
                      },
                child: const Text('Download'),
              ),
              const SizedBox(width: 12),
              Text(
                remainingText,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: message.isMine
                      ? colorScheme.onPrimary.withValues(alpha: 0.8)
                      : colorScheme.onSurface.withValues(alpha: 0.7),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (message.attachmentCaption != null &&
              message.attachmentCaption!.trim().isNotEmpty)
            Text(
              message.attachmentCaption!,
              style: theme.textTheme.bodyLarge?.copyWith(
                color: message.isMine
                    ? colorScheme.onPrimary
                    : colorScheme.onSurface,
                height: 1.4,
              ),
            ),
          const SizedBox(height: 6),
          Text(
            message.isMine
                ? (expired
                      ? 'Expired. You can resend if needed.'
                      : 'Available for 24 hours.')
                : (expired
                      ? 'Expired.'
                      : 'Please download and save within 24 hours.'),
            style: theme.textTheme.bodySmall?.copyWith(
              color: message.isMine
                  ? colorScheme.onPrimary.withValues(alpha: 0.8)
                  : colorScheme.onSurface.withValues(alpha: 0.7),
              fontStyle: FontStyle.italic,
            ),
          ),
        ],
      );
    } else {
      contentWidget = Text(
        message.content,
        style: theme.textTheme.bodyLarge?.copyWith(
          color: message.isMine ? colorScheme.onPrimary : colorScheme.onSurface,
          height: 1.4,
        ),
      );
    }
    final bubble = Flexible(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
        decoration: BoxDecoration(
          color: message.isMine
              ? colorScheme.primary
              : colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(20),
            topRight: const Radius.circular(20),
            bottomLeft: Radius.circular(message.isMine ? 20 : 4),
            bottomRight: Radius.circular(message.isMine ? 4 : 20),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            // Only show sender name for incoming messages (not for "You")
            if (!message.isMine)
              Text(
                senderName,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: AppConstants.accentColor,
                  fontWeight: FontWeight.w700,
                ),
              ),
            if (!message.isMine) const SizedBox(height: 6),
            contentWidget,
            const SizedBox(height: 4),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (message.isMine) ...[
                  _buildStatusIndicator(context),
                  const SizedBox(width: 4),
                ],
                Text(
                  _formatMessageDateTime(message.createdAt),
                  style: TextStyle(
                    fontSize: 11,
                    color: message.isMine
                        ? colorScheme.onPrimary.withValues(alpha: 0.8)
                        : colorScheme.onSurface.withValues(alpha: 0.6),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    final avatarProvider = Helpers.getProfileImageProvider(profilePicture);
    final nameParts = senderName
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    final initials = nameParts.isEmpty
        ? '?'
        : nameParts
              .take(2)
              .map((p) => p.characters.first.toUpperCase())
              .join();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Row(
        mainAxisAlignment: message.isMine
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!message.isMine) ...[
            CircleAvatar(
              radius: 16,
              backgroundImage: avatarProvider,
              backgroundColor: colorScheme.primaryContainer,
              child: avatarProvider == null
                  ? Text(
                      initials,
                      style: TextStyle(
                        color: colorScheme.onPrimaryContainer,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    )
                  : null,
            ),
            const SizedBox(width: 8),
          ],
          bubble,
          if (message.isMine) ...[
            const SizedBox(width: 8),
            CircleAvatar(
              radius: 16,
              backgroundImage: avatarProvider,
              backgroundColor: colorScheme.primaryContainer,
              child: avatarProvider == null
                  ? Text(
                      initials,
                      style: TextStyle(
                        color: colorScheme.onPrimaryContainer,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    )
                  : null,
            ),
          ],
        ],
      ),
    );
  }
}

/// Date separator widget (shows "Today", "Yesterday", day name, or date)
class _DateSeparator extends StatelessWidget {
  const _DateSeparator({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            text,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colorScheme.onSurface,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

/// Floating button to scroll to bottom with new message count
class _ScrollToBottomButton extends StatelessWidget {
  const _ScrollToBottomButton({
    required this.newMessagesCount,
    required this.onTap,
  });

  final int newMessagesCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return FilledButton(
      onPressed: onTap,
      style: FilledButton.styleFrom(
        shape: const CircleBorder(),
        padding: const EdgeInsets.all(16),
        backgroundColor: colorScheme.primary,
        foregroundColor: colorScheme.onPrimary,
        elevation: 4,
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          const Icon(Icons.arrow_downward_rounded, size: 24),
          if (newMessagesCount > 0)
            Positioned(
              top: 0,
              right: 0,
              child: Badge(
                label: Text(
                  newMessagesCount > 99 ? '99+' : '$newMessagesCount',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                backgroundColor: colorScheme.error,
                textColor: colorScheme.onError,
              ),
            ),
        ],
      ),
    );
  }
}

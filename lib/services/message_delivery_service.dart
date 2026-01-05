import 'dart:async';
import 'package:flutter/widgets.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../utils/logger.dart';

/// Service to automatically mark incoming messages as delivered when user is online
/// This works globally, regardless of which screen the user is on
///
/// Message Delivery Flow:
/// 1. When a message is sent, it starts with "sent" status (single grey checkmark)
/// 2. When recipient is online and receives the message (INSERT event), mark as "delivered" (double grey checkmark)
/// 3. When recipient views the chat, mark as "read" (double blue checkmark)
class MessageDeliveryService {
  static final MessageDeliveryService _instance =
      MessageDeliveryService._internal();
  factory MessageDeliveryService() => _instance;
  MessageDeliveryService._internal();

  final Logger _logger = Logger.getLogger('MessageDeliveryService');
  RealtimeChannel? _globalMessagesChannel;
  bool _isListening = false;
  final Set<String> _processedMessages =
      {}; // Track messages we've already processed
  Timer? _pollingTimer; // Polling fallback for when real-time fails
  String? _myUserId; // Store users.id for polling
  int _pollingBackoffSeconds = 5;
  int _pollingConsecutiveFailures = 0;
  DateTime? _lastPollingErrorLogAt;
  bool _pausedByLifecycle = false;
  _MessageDeliveryLifecycleObserver? _lifecycleObserver;

  Future<String?> _resolveUsersTableId({
    required SupabaseClient supabase,
    required String authUserId,
    required String? email,
  }) async {
    try {
      final byAuthId = await supabase
          .from('users')
          .select('id')
          .eq('auth_id', authUserId)
          .maybeSingle();
      if (byAuthId != null && byAuthId['id'] != null) {
        return byAuthId['id'] as String;
      }
    } catch (_) {}

    try {
      final byId = await supabase
          .from('users')
          .select('id')
          .eq('id', authUserId)
          .maybeSingle();
      if (byId != null && byId['id'] != null) {
        return byId['id'] as String;
      }
    } catch (_) {}

    if (email != null && email.isNotEmpty) {
      try {
        final byEmail = await supabase
            .from('users')
            .select('id')
            .eq('email', email)
            .maybeSingle();
        if (byEmail != null && byEmail['id'] != null) {
          return byEmail['id'] as String;
        }
      } catch (_) {}
    }

    return null;
  }

  /// Start listening for all incoming messages and mark them as delivered
  Future<void> startListening() async {
    debugPrint(
      '🔄 MessageDeliveryService.startListening() called, _isListening=$_isListening',
    );

    if (_isListening && _pollingTimer != null) {
      debugPrint(
        '⚠️ MessageDeliveryService already listening and polling, skipping start',
      );
      return;
    }

    try {
      _attachLifecycleObserverIfNeeded();
      final supabase = Supabase.instance.client;
      final authUser = supabase.auth.currentUser;
      final authUserId = authUser?.id;

      debugPrint('🔄 MessageDeliveryService: authUserId = $authUserId');

      if (authUserId == null) {
        _logger.w('Cannot start message delivery service: user not logged in');
        debugPrint('❌ Cannot start MessageDeliveryService: user not logged in');
        return;
      }

      debugPrint(
        '🔄 MessageDeliveryService: Fetching users.id from auth_id...',
      );
      final myUserId = await _resolveUsersTableId(
        supabase: supabase,
        authUserId: authUserId,
        email: authUser?.email,
      );
      if (myUserId == null) {
        _logger.w(
          'Cannot start message delivery service: users table record not found',
        );
        debugPrint(
          '❌ Cannot start MessageDeliveryService: users table record not found',
        );
        return;
      }
      _myUserId = myUserId; // Store for polling

      debugPrint(
        '🔄 MessageDeliveryService: Got users.id = $myUserId, auth.id = $authUserId',
      );
      _logger.i(
        'Starting global message delivery service for user: $myUserId (auth: $authUserId)',
      );
      debugPrint(
        '🚀 Starting global message delivery service for user: $myUserId (auth: $authUserId)',
      );

      // Start polling immediately - this is the primary mechanism
      _startPolling();

      // Also try real-time subscription as a bonus
      try {
        _globalMessagesChannel = supabase
            .channel('global_messages_delivery_$myUserId')
            .onPostgresChanges(
              event: PostgresChangeEvent.insert,
              schema: 'public',
              table: 'messages',
              callback: (payload) async {
                try {
                  final messageData = payload.newRecord;
                  final senderId = messageData['sender_id'] as String?;
                  final receiverId = messageData['receiver_id'] as String?;
                  final messageId = messageData['id'] as String?;

                  if (senderId == null ||
                      receiverId == null ||
                      messageId == null) {
                    return;
                  }

                  // Skip if this message is from the current user (we sent it)
                  if (senderId == myUserId) {
                    return;
                  }

                  // Skip if this message is not for the current user
                  if (receiverId != myUserId) {
                    return;
                  }

                  // Skip if we've already processed this message
                  if (_processedMessages.contains(messageId)) {
                    return;
                  }

                  // Check if message is already delivered
                  final deliveredAt = messageData['delivered_at'];
                  if (deliveredAt != null) {
                    _processedMessages.add(messageId);
                    return;
                  }

                  // Mark message as delivered immediately (recipient received it)
                  // The sender will see the update via real-time or polling
                  debugPrint('📬 Real-time: Processing message $messageId');
                  debugPrint(
                    '   Sender: $senderId, Receiver: $receiverId, My User ID: $myUserId',
                  );

                  final now = DateTime.now().toIso8601String();
                  final result = await supabase
                      .from('messages')
                      .update({'delivered_at': now})
                      .eq('id', messageId)
                      .isFilter('delivered_at', null)
                      .select('id')
                      .maybeSingle();

                  if (result != null) {
                    _processedMessages.add(messageId);
                    debugPrint(
                      '✅ Real-time: Marked message $messageId as delivered',
                    );
                    _logger.i(
                      'Real-time: Marked message $messageId as delivered',
                    );
                  }
                } catch (e) {
                  debugPrint(
                    '❌ Error in real-time message delivery handler: $e',
                  );
                  _logger.e('Error in real-time message delivery handler: $e');
                }
              },
            )
            .subscribe((status, [error]) {
              if (status == RealtimeSubscribeStatus.subscribed) {
                _isListening = true;
                _logger.i(
                  'Global message delivery service real-time subscribed',
                );
                debugPrint(
                  '✅ Global message delivery service real-time subscribed',
                );
              } else if (status == RealtimeSubscribeStatus.timedOut) {
                _logger.w('Global message delivery subscription timed out');
                debugPrint(
                  '⚠️ Real-time subscription timed out, polling will continue',
                );
              } else if (status == RealtimeSubscribeStatus.channelError) {
                _logger.e('Global message delivery subscription error: $error');
                debugPrint(
                  '❌ Real-time subscription error: $error, polling will continue',
                );
              }
            });
      } catch (e) {
        debugPrint(
          '⚠️ Error setting up real-time subscription: $e, but polling will continue',
        );
        _logger.e('Error setting up real-time subscription: $e');
      }
    } catch (e, stackTrace) {
      _logger.e('Error starting global message delivery service: $e');
      debugPrint('❌ Error starting MessageDeliveryService: $e');
      debugPrint('Stack trace: $stackTrace');
      _isListening = false;
      // Still try to start polling even if real-time fails
      if (_myUserId != null) {
        _startPolling();
      }
    }
  }

  /// Start polling for undelivered messages as a fallback
  void _startPolling() {
    _pollingTimer?.cancel();
    if (_myUserId == null) {
      debugPrint('⚠️ Cannot start polling: _myUserId is null');
      return;
    }

    _pollingBackoffSeconds = 5;
    _pollingConsecutiveFailures = 0;
    _scheduleNextPoll(const Duration(milliseconds: 50));
  }

  void _scheduleNextPoll(Duration delay) {
    _pollingTimer?.cancel();
    if (_myUserId == null || _pausedByLifecycle) return;
    _pollingTimer = Timer(delay, _pollOnce);
  }

  Future<void> _pollOnce() async {
    if (_myUserId == null || _pausedByLifecycle) return;

    try {
      final supabase = Supabase.instance.client;

      final fiveMinutesAgo = DateTime.now()
          .subtract(const Duration(minutes: 5))
          .toIso8601String();
      final undeliveredMessages = await supabase
          .from('messages')
          .select('id, sender_id, receiver_id, delivered_at, created_at')
          .eq('receiver_id', _myUserId!)
          .isFilter('delivered_at', null)
          .gte('created_at', fiveMinutesAgo)
          .order('created_at', ascending: false)
          .limit(20);

      if (undeliveredMessages.isNotEmpty) {
        final now = DateTime.now().toIso8601String();
        for (final msg in undeliveredMessages as List) {
          final messageId = msg['id'] as String;
          final senderId = msg['sender_id'] as String;

          if (_processedMessages.contains(messageId)) {
            continue;
          }

          if (senderId == _myUserId) {
            continue;
          }

          try {
            final result = await supabase
                .from('messages')
                .update({'delivered_at': now})
                .eq('id', messageId)
                .isFilter('delivered_at', null)
                .select('id')
                .maybeSingle();

            if (result != null) {
              _processedMessages.add(messageId);
              _logger.i('Polling: Marked message $messageId as delivered');
            }
          } catch (_) {}
        }
      }

      _pollingConsecutiveFailures = 0;
      _pollingBackoffSeconds = 5;
    } catch (e) {
      _pollingConsecutiveFailures += 1;
      _pollingBackoffSeconds = (_pollingBackoffSeconds * 2).clamp(5, 60);

      final now = DateTime.now();
      final shouldLog =
          _lastPollingErrorLogAt == null ||
          now.difference(_lastPollingErrorLogAt!).inSeconds >= 20;
      if (shouldLog) {
        _lastPollingErrorLogAt = now;
        _logger.e(
          'Message delivery polling error (failures=$_pollingConsecutiveFailures, next=${_pollingBackoffSeconds}s): $e',
        );
      }
    } finally {
      _scheduleNextPoll(Duration(seconds: _pollingBackoffSeconds));
    }
  }

  void _attachLifecycleObserverIfNeeded() {
    if (_lifecycleObserver != null) return;
    _lifecycleObserver = _MessageDeliveryLifecycleObserver(
      onPaused: _pausePollingByLifecycle,
      onResumed: _resumePollingByLifecycle,
    );
    WidgetsBinding.instance.addObserver(_lifecycleObserver!);
  }

  void _detachLifecycleObserverIfNeeded() {
    if (_lifecycleObserver == null) return;
    WidgetsBinding.instance.removeObserver(_lifecycleObserver!);
    _lifecycleObserver = null;
  }

  void _pausePollingByLifecycle() {
    _pausedByLifecycle = true;
    _pollingTimer?.cancel();
    _pollingTimer = null;
  }

  void _resumePollingByLifecycle() {
    _pausedByLifecycle = false;
    if (_myUserId == null) return;
    if (_pollingTimer == null) {
      _scheduleNextPoll(Duration(seconds: _pollingBackoffSeconds));
    }
  }

  /// Stop listening for incoming messages
  Future<void> stopListening() async {
    _pollingTimer?.cancel();
    _pollingTimer = null;
    _pausedByLifecycle = false;
    _pollingBackoffSeconds = 5;
    _pollingConsecutiveFailures = 0;
    _lastPollingErrorLogAt = null;

    if (!_isListening && _globalMessagesChannel == null) return;

    try {
      _logger.i('Stopping global message delivery service');
      debugPrint('🛑 Stopping MessageDeliveryService');

      await _globalMessagesChannel?.unsubscribe();
      _globalMessagesChannel = null;
      _isListening = false;
      _processedMessages.clear();
      _myUserId = null;
      _detachLifecycleObserverIfNeeded();

      _logger.i('Global message delivery service stopped');
      debugPrint('✅ MessageDeliveryService stopped');
    } catch (e) {
      _logger.e('Error stopping global message delivery service: $e');
      debugPrint('❌ Error stopping MessageDeliveryService: $e');
    }
  }

  /// Check if service is currently listening
  bool get isListening => _isListening || _pollingTimer != null;

  /// Dispose resources
  void dispose() {
    stopListening();
  }
}

class _MessageDeliveryLifecycleObserver extends WidgetsBindingObserver {
  _MessageDeliveryLifecycleObserver({
    required this.onPaused,
    required this.onResumed,
  });

  final VoidCallback onPaused;
  final VoidCallback onResumed;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        onResumed();
        break;
      case AppLifecycleState.inactive:
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
        onPaused();
        break;
    }
  }
}

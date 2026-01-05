import 'dart:async';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../utils/logger.dart';

/// Manages realtime broadcast channel subscriptions for the app
/// Handles notifications, quotes, items, and room messages
class RealtimeChannelManager {
  static final RealtimeChannelManager _instance =
      RealtimeChannelManager._internal();
  factory RealtimeChannelManager() => _instance;
  RealtimeChannelManager._internal();

  final Logger _logger = Logger.getLogger('RealtimeChannelManager');
  late SupabaseClient _supabase;
  final Map<String, RealtimeChannel> _channels = {};
  bool _initialized = false;

  /// Initialize the channel manager
  Future<void> initialize() async {
    if (_initialized) return;

    try {
      _supabase = Supabase.instance.client;
      _initialized = true;
      _logger.i('RealtimeChannelManager initialized');

      // Set auth token for realtime
      final session = _supabase.auth.currentSession;
      if (session != null) {
        await _supabase.realtime.setAuth(session.accessToken);
      }

      // Listen for auth state changes to update realtime auth
      _supabase.auth.onAuthStateChange.listen((data) {
        final session = data.session;
        if (session != null) {
          _supabase.realtime.setAuth(session.accessToken);
          _rehydrateChannels();
        } else {
          _cleanup();
        }
      });
    } catch (e) {
      _logger.e('Error initializing RealtimeChannelManager: $e');
      _initialized = false;
    }
  }

  /// Build a channel with proper configuration
  RealtimeChannel _buildChannel(
    String topic, {
    bool isPrivate = true,
    bool enablePresence = false,
    String? presenceKey,
  }) {
    final channelTopic = isPrivate && !topic.startsWith('private:')
        ? 'private:$topic'
        : topic;
    final opts = enablePresence
        ? RealtimeChannelConfig(key: presenceKey ?? 'anon')
        : const RealtimeChannelConfig();
    final channel = _supabase.channel(channelTopic, opts: opts);

    // Configure broadcast
    if (enablePresence) {
      channel.onPresenceSync((state) {
        // Presence sync handler will be set in subscribeToRoom
      });
    }

    return channel;
  }

  /// Subscribe to user notifications
  /// Topic: user:{userId}:notifications
  Future<RealtimeChannel> subscribeToUserNotifications(
    String userId,
    void Function(Map<String, dynamic> payload) onNotification,
  ) async {
    if (!_initialized) await initialize();

    final topic = 'user:$userId:notifications';

    // Return existing channel if already subscribed
    if (_channels.containsKey(topic)) {
      return _channels[topic]!;
    }

    final channel = _buildChannel(topic, isPrivate: true);

    channel.onBroadcast(
      event: '*',
      callback: (payload, [ref]) {
        _logger.i('Notification received: $payload');
        // Payload structure from broadcast_changes: {event_type, new, old, table, schema}
        final data = payload;
        onNotification(data);
      },
    );

    channel.subscribe();
    _channels[topic] = channel;
    _logger.i('Subscribed to notifications: $topic');

    return channel;
  }

  Stream<Map<String, dynamic>> notificationsBroadcastStream(String userId) {
    final controller = StreamController<Map<String, dynamic>>.broadcast();
    () async {
      try {
        final ch = await subscribeToUserNotifications(userId, (payload) {
          if (!controller.isClosed) controller.add(payload);
        });
        ch.subscribe();
      } catch (e) {
        _logger.w('Notifications stream error: $e');
      }
    }();
    return controller.stream;
  }

  /// Subscribe to all quotes updates
  /// Topic: quotes:all
  Future<RealtimeChannel> subscribeToQuotesAll(
    void Function(
      String eventType,
      Map<String, dynamic>? newRecord,
      Map<String, dynamic>? oldRecord,
    )
    onQuoteChange,
  ) async {
    if (!_initialized) await initialize();

    const topic = 'quotes:all';

    if (_channels.containsKey(topic)) {
      return _channels[topic]!;
    }

    final channel = _buildChannel(topic, isPrivate: true);

    channel.onBroadcast(
      event: '*',
      callback: (payload, [ref]) {
        final data = payload;
        final eventType = data['event_type'] as String? ?? 'UNKNOWN';
        final newRecord = data['new'] as Map<String, dynamic>?;
        final oldRecord = data['old'] as Map<String, dynamic>?;

        _logger.i('Quote change (all): $eventType');
        onQuoteChange(eventType, newRecord, oldRecord);
      },
    );

    channel.subscribe();
    _channels[topic] = channel;
    _logger.i('Subscribed to quotes:all');

    return channel;
  }

  /// Subscribe to a specific quote's updates
  /// Topic: quotes:{quoteId}:changes
  Future<RealtimeChannel> subscribeToQuote(
    String quoteId,
    void Function(
      String eventType,
      Map<String, dynamic>? newRecord,
      Map<String, dynamic>? oldRecord,
    )
    onQuoteChange,
  ) async {
    if (!_initialized) await initialize();

    final topic = 'quotes:$quoteId:changes';

    if (_channels.containsKey(topic)) {
      return _channels[topic]!;
    }

    final channel = _buildChannel(topic, isPrivate: true);

    channel.onBroadcast(
      event: '*',
      callback: (payload, [ref]) {
        final data = payload;
        final eventType = data['event_type'] as String? ?? 'UNKNOWN';
        final newRecord = data['new'] as Map<String, dynamic>?;
        final oldRecord = data['old'] as Map<String, dynamic>?;

        _logger.i('Quote change ($quoteId): $eventType');
        onQuoteChange(eventType, newRecord, oldRecord);
      },
    );

    channel.subscribe();
    _channels[topic] = channel;
    _logger.i('Subscribed to quote: $topic');

    return channel;
  }

  /// Subscribe to all items updates
  /// Topic: items:all
  Future<RealtimeChannel> subscribeToItemsAll(
    void Function(
      String eventType,
      Map<String, dynamic>? newRecord,
      Map<String, dynamic>? oldRecord,
    )
    onItemChange,
  ) async {
    if (!_initialized) await initialize();

    const topic = 'items:all';

    if (_channels.containsKey(topic)) {
      return _channels[topic]!;
    }

    final channel = _buildChannel(topic, isPrivate: true);

    channel.onBroadcast(
      event: '*',
      callback: (payload, [ref]) {
        final data = payload;
        final eventType = data['event_type'] as String? ?? 'UNKNOWN';
        final newRecord = data['new'] as Map<String, dynamic>?;
        final oldRecord = data['old'] as Map<String, dynamic>?;

        _logger.i('Item change (all): $eventType');
        onItemChange(eventType, newRecord, oldRecord);
      },
    );

    channel.subscribe();
    _channels[topic] = channel;
    _logger.i('Subscribed to items:all');

    return channel;
  }

  /// Subscribe to a specific item's updates
  /// Topic: items:{itemId}:changes
  Future<RealtimeChannel> subscribeToItem(
    String itemId,
    void Function(
      String eventType,
      Map<String, dynamic>? newRecord,
      Map<String, dynamic>? oldRecord,
    )
    onItemChange,
  ) async {
    if (!_initialized) await initialize();

    final topic = 'items:$itemId:changes';

    if (_channels.containsKey(topic)) {
      return _channels[topic]!;
    }

    final channel = _buildChannel(topic, isPrivate: true);

    channel.onBroadcast(
      event: '*',
      callback: (payload, [ref]) {
        final data = payload;
        final eventType = data['event_type'] as String? ?? 'UNKNOWN';
        final newRecord = data['new'] as Map<String, dynamic>?;
        final oldRecord = data['old'] as Map<String, dynamic>?;

        _logger.i('Item change ($itemId): $eventType');
        onItemChange(eventType, newRecord, oldRecord);
      },
    );

    channel.subscribe();
    _channels[topic] = channel;
    _logger.i('Subscribed to item: $topic');

    return channel;
  }

  /// Subscribe to room messages with presence
  /// Topic: room:{roomId}:messages
  Future<RealtimeChannel> subscribeToRoom(
    String roomId, {
    required void Function(Map<String, dynamic> message) onMessage,
    void Function(Map<String, dynamic> state)? onPresenceSync,
    void Function(RealtimePresenceJoinPayload payload)? onPresenceJoin,
    void Function(RealtimePresenceLeavePayload payload)? onPresenceLeave,
  }) async {
    if (!_initialized) await initialize();

    final topic = 'room:$roomId:messages';
    final presenceKey = _supabase.auth.currentUser?.id ?? 'anon';

    if (_channels.containsKey(topic)) {
      return _channels[topic]!;
    }

    final channel = _buildChannel(
      topic,
      isPrivate: true,
      enablePresence: true,
      presenceKey: presenceKey,
    );

    // Listen for broadcast messages
    channel.onBroadcast(
      event: '*',
      callback: (payload, [ref]) {
        _logger.i('Room message received: $payload');
        final data = payload;
        onMessage(data);
      },
    );

    // Listen for presence events
    if (onPresenceSync != null ||
        onPresenceJoin != null ||
        onPresenceLeave != null) {
      channel.onPresenceSync((state) {
        _logger.i('Presence sync');
        if (onPresenceSync != null) {
          // Access the presence state from the channel
          final presenceState = channel.presenceState();
          final stateMap = <String, dynamic>{};
          // presenceState is a List<SinglePresenceState>
          for (final singleState in presenceState) {
            stateMap[singleState.key] = singleState.presences
                .map((Presence p) => p.payload)
                .toList();
          }
          onPresenceSync(stateMap);
        }
      });

      if (onPresenceJoin != null) {
        channel.onPresenceJoin((payload, [ref]) {
          _logger.i('Presence join: ${payload.key}');
          onPresenceJoin(payload);
        });
      }

      if (onPresenceLeave != null) {
        channel.onPresenceLeave((payload, [ref]) {
          _logger.i('Presence leave: ${payload.key}');
          onPresenceLeave(payload);
        });
      }
    }

    channel.subscribe((status, [error]) {
      if (status == RealtimeSubscribeStatus.subscribed) {
        () async {
          try {
            await channel.track({
              'user_id': presenceKey,
              'online_at': DateTime.now().toIso8601String(),
            });
          } catch (e) {
            _logger.w('Error tracking room presence: $e');
          }
        }();
      } else if (status == RealtimeSubscribeStatus.channelError) {
        _logger.w('Room subscription error: $error');
      }
    });
    _channels[topic] = channel;
    _logger.i('Subscribed to room: $topic');

    return channel;
  }

  /// Send a broadcast message to a room
  Future<void> sendRoomMessage(
    String roomId,
    String event,
    Map<String, dynamic> payload,
  ) async {
    if (!_initialized) await initialize();

    final topic = 'room:$roomId:messages';
    final channel = _channels[topic];

    if (channel == null) {
      throw Exception('Not subscribed to room: $topic');
    }

    await channel.sendBroadcastMessage(event: event, payload: payload);

    _logger.i('Sent message to room $roomId: $event');
  }

  /// Subscribe to a generic channel with broadcast support
  Future<RealtimeChannel> subscribeToChannel(
    String topic, {
    bool isPrivate = true,
    required void Function(Map<String, dynamic> payload) onBroadcast,
  }) async {
    if (!_initialized) await initialize();

    // Return existing channel if already subscribed
    if (_channels.containsKey(topic)) {
      return _channels[topic]!;
    }

    final channelName = isPrivate ? 'private:$topic' : topic;
    final channel = _buildChannel(channelName, isPrivate: isPrivate);

    channel.onBroadcast(
      event: '*',
      callback: (payload, [ref]) {
        _logger.i('Broadcast received on $topic: $payload');
        onBroadcast(payload);
      },
    );

    channel.subscribe();
    _channels[topic] = channel;
    _logger.i('Subscribed to channel: $topic');

    return channel;
  }

  /// Unsubscribe from a channel
  Future<void> unsubscribe(String topic) async {
    final channel = _channels.remove(topic);
    if (channel != null) {
      await _supabase.removeChannel(channel);
      _logger.i('Unsubscribed from: $topic');
    }
  }

  /// Rehydrate all channels after reconnection or auth refresh
  Future<void> _rehydrateChannels() async {
    _logger.i('Rehydrating channels...');

    final session = _supabase.auth.currentSession;
    if (session != null) {
      await _supabase.realtime.setAuth(session.accessToken);
    }

    for (final channel in _channels.values) {
      // Re-subscribe if channel is not active
      // Note: Supabase channels can only be subscribed once per instance
      // If already subscribed, this will throw an error which we catch and ignore
      try {
        channel.subscribe();
      } catch (e) {
        final errorMessage = e.toString();
        // Ignore "already subscribed" errors as they're expected during rehydration
        if (errorMessage.contains('tried to subscribe multiple times') ||
            errorMessage.contains('already subscribed')) {
          _logger.d('Channel already subscribed, skipping re-subscription');
        } else {
          _logger.w('Error re-subscribing to channel: $e');
        }
      }
    }
  }

  /// Clean up all channels
  Future<void> _cleanup() async {
    _logger.i('Cleaning up channels...');

    for (final channel in _channels.values) {
      await _supabase.removeChannel(channel);
    }
    _channels.clear();
  }

  /// Dispose the channel manager
  Future<void> dispose() async {
    await _cleanup();
    _initialized = false;
  }

  /// Get all active channel topics
  List<String> getActiveChannels() => _channels.keys.toList();

  /// Check if subscribed to a topic
  bool isSubscribedTo(String topic) => _channels.containsKey(topic);
}

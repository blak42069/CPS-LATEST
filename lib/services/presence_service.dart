import 'dart:async';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../utils/logger.dart';
import '../utils/user_utils.dart';

/// Service to track user online/offline status using Supabase Realtime Presence
class PresenceService {
  static final PresenceService _instance = PresenceService._internal();
  factory PresenceService() => _instance;
  PresenceService._internal();

  final Logger _logger = Logger.getLogger('PresenceService');
  RealtimeChannel? _presenceChannel;
  final Set<String> _onlineUsers = {};
  final Map<String, DateTime> _lastSeenByUserId = {};
  bool _isTracking = false;
  StreamController<Set<String>>? _onlineUsersController;
  String? _myUsersId;
  Timer? _lastSeenHeartbeat;

  void _ensureController() {
    if (_onlineUsersController == null || _onlineUsersController!.isClosed) {
      _onlineUsersController = StreamController<Set<String>>.broadcast();
    }
  }

  void _emitOnlineUsers(Set<String> onlineSet) {
    _onlineUsers
      ..clear()
      ..addAll(onlineSet);

    if (_onlineUsersController != null && !_onlineUsersController!.isClosed) {
      _onlineUsersController!.add(Set<String>.from(_onlineUsers));
    }
  }

  void _syncOnlineUsersFromChannel() {
    final channel = _presenceChannel;
    if (channel == null) return;

    final onlineSet = <String>{};
    try {
      final presenceState = channel.presenceState();
      for (final singleState in presenceState) {
        for (final presence in singleState.presences) {
          final payload = presence.payload;
          final userId = payload['user_id'];
          if (userId is String && userId.isNotEmpty) {
            onlineSet.add(userId);
          }
        }
      }
    } catch (e) {
      _logger.w('Error reading presence state: $e');
    }

    _emitOnlineUsers(onlineSet);
  }

  /// Initialize presence tracking for the current user
  Future<void> startTracking() async {
    if (_isTracking) return;

    try {
      final supabase = Supabase.instance.client;
      final authId = supabase.auth.currentUser?.id;

      if (authId == null) {
        _logger.w('Cannot start presence tracking: user not logged in');
        return;
      }

      _ensureController();

      final usersId = await resolveUsersIdFromAuthId(supabase, authId);
      final presenceUserId = usersId ?? authId;
      _myUsersId = presenceUserId;
      await _updateMyLastSeen(supabase);
      _lastSeenHeartbeat?.cancel();
      _lastSeenHeartbeat = Timer.periodic(const Duration(minutes: 1), (_) {
        _updateMyLastSeen(supabase);
      });

      _logger.i(
        'Starting presence tracking for user: $presenceUserId (auth_id=$authId)',
      );

      // Create a presence channel for all users
      _presenceChannel = supabase
          .channel(
            'presence:users',
            opts: RealtimeChannelConfig(key: presenceUserId),
          )
          .onPresenceSync((_) {
            _syncOnlineUsersFromChannel();
          })
          .onPresenceJoin((payload, [ref]) {
            _logger.i('User joined presence: ${payload.key}');
            _lastSeenByUserId.remove(payload.key);
            _syncOnlineUsersFromChannel();
          })
          .onPresenceLeave((payload, [ref]) {
            _logger.i('User left presence: ${payload.key}');
            _lastSeenByUserId[payload.key] = DateTime.now().toUtc();
            _syncOnlineUsersFromChannel();
          })
          .subscribe((status, [error]) {
            if (status == RealtimeSubscribeStatus.subscribed) {
              final channel = _presenceChannel;
              if (channel == null) return;

              () async {
                try {
                  await channel.track({
                    'user_id': presenceUserId,
                    'auth_id': authId,
                    'online_at': DateTime.now().toIso8601String(),
                  });
                  _isTracking = true;
                  _logger.i('Presence tracking started successfully');
                } catch (e) {
                  _logger.e('Error tracking presence: $e');
                }
              }();
            } else if (status == RealtimeSubscribeStatus.timedOut) {
              _logger.w('Presence subscription timed out');
            } else if (status == RealtimeSubscribeStatus.channelError) {
              _logger.e('Presence subscription error: $error');
            }
          });
    } catch (e) {
      _logger.e('Error starting presence tracking: $e');
    }
  }

  Future<void> _updateMyLastSeen(SupabaseClient supabase) async {
    final myUsersId = _myUsersId;
    if (myUsersId == null) return;
    try {
      await supabase
          .from('users')
          .update({'last_seen_at': DateTime.now().toUtc().toIso8601String()})
          .eq('id', myUsersId);
    } catch (_) {}
  }

  /// Check if a user is online
  bool isUserOnline(String userId) {
    return _onlineUsers.contains(userId);
  }

  DateTime? lastSeen(String userId) => _lastSeenByUserId[userId];

  /// Get all online users
  Set<String> get onlineUsers => Set<String>.from(_onlineUsers);

  /// Stream of online users changes
  Stream<Set<String>>? get onlineUsersStream => _onlineUsersController?.stream;

  /// Stop presence tracking
  Future<void> stopTracking() async {
    if (!_isTracking) return;

    try {
      final supabase = Supabase.instance.client;
      _lastSeenHeartbeat?.cancel();
      _lastSeenHeartbeat = null;
      await _updateMyLastSeen(supabase);
      _logger.i('Stopping presence tracking');

      // Untrack this user
      await _presenceChannel?.untrack();

      // Unsubscribe from channel
      await _presenceChannel?.unsubscribe();

      _presenceChannel = null;
      _isTracking = false;
      _myUsersId = null;
      _emitOnlineUsers(<String>{});

      // Close stream controller
      await _onlineUsersController?.close();
      _onlineUsersController = null;

      _logger.i('Presence tracking stopped');
    } catch (e) {
      _logger.e('Error stopping presence tracking: $e');
    }
  }

  /// Dispose resources
  void dispose() {
    stopTracking();
  }
}

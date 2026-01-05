import 'dart:async';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/app_notification.dart';
import '../utils/logger.dart';
import 'realtime_channel_manager.dart';

/// Service for handling realtime notification updates
/// Subscribes to user notification channels and emits new notifications
class NotificationsRealtimeService {
  static final Logger _logger = Logger.getLogger(
    'NotificationsRealtimeService',
  );
  final RealtimeChannelManager _channelManager = RealtimeChannelManager();

  RealtimeChannel? _currentChannel;
  RealtimeChannel? _adminChannel;
  final _notificationStreamController =
      StreamController<AppNotification>.broadcast();
  String? _currentUserId;
  bool _isSubscribed = false;
  bool _isAdmin = false;

  /// Stream of new notifications
  Stream<AppNotification> get notificationStream =>
      _notificationStreamController.stream;

  /// Subscribe to notifications for a user
  /// Channel: notifications:user:{userId}
  /// If user is admin, also subscribes to: notifications:admins
  /// Event: notification.created
  Future<void> subscribe(String userId, {bool isAdmin = false}) async {
    if (_isSubscribed && _currentUserId == userId && _isAdmin == isAdmin) {
      _logger.i('Already subscribed to notifications for user $userId');
      return;
    }

    // Unsubscribe from previous channels if exists
    if (_currentChannel != null && _currentUserId != userId) {
      await unsubscribe();
    }

    try {
      _currentUserId = userId;
      _isAdmin = isAdmin;
      await _channelManager.initialize();

      // Subscribe to user-specific notifications
      final userTopic = 'notifications:user:$userId';
      _currentChannel = await _channelManager.subscribeToChannel(
        userTopic,
        isPrivate: true,
        onBroadcast: (payload) {
          _handleNotificationEvent(payload);
        },
      );

      _isSubscribed = true;
      _logger.i('Subscribed to notifications channel: $userTopic');

      // If admin, also subscribe to admin notifications channel
      if (isAdmin) {
        final adminTopic = 'notifications:admins';
        _adminChannel = await _channelManager.subscribeToChannel(
          adminTopic,
          isPrivate: true,
          onBroadcast: (payload) {
            _handleNotificationEvent(payload);
          },
        );
        _logger.i('Subscribed to admin notifications channel: $adminTopic');
      }
    } catch (e) {
      _logger.e('Error subscribing to notifications: $e');
      _isSubscribed = false;
      rethrow;
    }
  }

  /// Handle notification event from realtime
  void _handleNotificationEvent(Map<String, dynamic> payload) {
    try {
      // Handle different payload structures
      Map<String, dynamic>? notificationData;

      // Check if payload has the standard notification envelope
      if (payload['type'] == 'notification') {
        notificationData = payload;
      } else if (payload.containsKey('notification')) {
        notificationData = payload['notification'] as Map<String, dynamic>;
      } else if (payload.containsKey('id') && payload.containsKey('title')) {
        // Direct notification object
        notificationData = payload;
      }

      if (notificationData == null) {
        _logger.d('Received non-notification payload: $payload');
        return;
      }

      // Ensure we have required fields
      if (!notificationData.containsKey('notification_id') &&
          !notificationData.containsKey('id')) {
        _logger.w('Notification payload missing id: $payload');
        return;
      }

      // Convert to AppNotification
      // Use notification_id if available, otherwise id
      final notificationId =
          notificationData['notification_id'] as String? ??
          notificationData['id'] as String? ??
          '';

      // Build notification map for fromMap
      final notificationMap = {
        'id': notificationId,
        'user_id':
            notificationData['recipient_user_id'] as String? ??
            _currentUserId ??
            '',
        'title': notificationData['title'] as String? ?? '',
        'body': notificationData['body'] as String? ?? '',
        'category': notificationData['category'] as String?,
        'kind': notificationData['kind'] as String?,
        'severity': notificationData['severity'] as String?,
        'created_at':
            notificationData['created_at'] as String? ??
            DateTime.now().toIso8601String(),
        'read_at': null,
        'archived_at': null,
        'snoozed_until': null,
        'muted': false,
        'meta': notificationData['meta'] as Map<String, dynamic>? ?? {},
      };

      final notification = AppNotification.fromMap(notificationMap);

      _logger.i('Received new notification: ${notification.id}');
      _notificationStreamController.add(notification);
    } catch (e) {
      _logger.e('Error handling notification event: $e');
    }
  }

  /// Unsubscribe from notifications
  Future<void> unsubscribe() async {
    if (!_isSubscribed) return;

    try {
      if (_currentChannel != null && _currentUserId != null) {
        final topic = 'notifications:user:$_currentUserId';
        await _channelManager.unsubscribe(topic);
        _logger.i('Unsubscribed from notifications channel: $topic');
      }

      if (_adminChannel != null) {
        await _channelManager.unsubscribe('notifications:admins');
        _logger.i('Unsubscribed from admin notifications channel');
      }

      _currentChannel = null;
      _adminChannel = null;
      _currentUserId = null;
      _isSubscribed = false;
      _isAdmin = false;
    } catch (e) {
      _logger.e('Error unsubscribing from notifications: $e');
    }
  }

  /// Dispose the service
  void dispose() {
    unsubscribe();
    _notificationStreamController.close();
  }
}

import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/app_notification.dart';
import '../repositories/notification_repository.dart';
import '../services/notifications_realtime_service.dart';
import '../services/realtime_service.dart';
import '../utils/logger.dart';

/// Controller for managing notification state
/// Handles both repository operations and realtime updates
class NotificationController extends ChangeNotifier {
  static final Logger _logger = Logger.getLogger('NotificationController');

  final NotificationRepository _repository = NotificationRepository();
  final NotificationsRealtimeService _realtimeService =
      NotificationsRealtimeService();
  final RealtimeService _dbRealtime = RealtimeService();

  StreamSubscription<AppNotification>? _realtimeSubscription;
  StreamSubscription<RealtimeEvent>? _dbSubscription;

  // Callback for showing pop-up notifications (set from main.dart)
  static void Function(AppNotification)? _showPopupCallback;

  // State
  List<AppNotification> _allNotifications = [];
  bool _isLoadingInitial = false;
  bool _isUpdating = false;
  String? _currentUserId;

  // Getters
  List<AppNotification> get allNotifications => _allNotifications;
  bool get isLoadingInitial => _isLoadingInitial;
  bool get isUpdating => _isUpdating;

  /// Get inbox notifications (not archived)
  List<AppNotification> get inboxNotifications =>
      _allNotifications.where((n) => !n.isArchived).toList();

  /// Get archived notifications
  List<AppNotification> get archivedNotifications =>
      _allNotifications.where((n) => n.isArchived).toList();

  /// Get popup notifications (unread, unarchived, not muted, not snoozed)
  List<AppNotification> get popupNotifications =>
      _allNotifications.where((n) => n.isInPopup && !n.isChat).toList();

  List<AppNotification> get popupChatNotifications =>
      _allNotifications.where((n) => n.isInPopup && n.isChat).toList();

  /// Get unread count
  int get unreadCount =>
      _allNotifications.where((n) => !n.isRead && !n.isChat).length;

  int get chatUnreadCount =>
      _allNotifications.where((n) => !n.isRead && n.isChat).length;

  /// Get computed flags
  bool get hasUnread => unreadCount > 0;
  bool get hasBellNotifications => popupNotifications.isNotEmpty;

  /// Initialize the controller for a user
  /// Loads initial notifications and subscribes to realtime updates
  /// userId: users.id from the users table
  Future<void> init(String userId, {bool isAdmin = false}) async {
    if (_currentUserId == userId && _allNotifications.isNotEmpty) {
      _logger.i('Controller already initialized for user $userId');
      return;
    }

    _currentUserId = userId;
    _isLoadingInitial = true;
    notifyListeners();

    try {
      // Get auth.users.id for notifications (user_notifications.user_id references auth.users.id)
      // The Edge Function creates notifications with auth.users.id
      final supabase = Supabase.instance.client;
      final authUserId = supabase.auth.currentUser?.id;

      // If authUserId is not available, try to get it from users table
      String? notificationUserId = authUserId;
      if (notificationUserId == null) {
        try {
          final userResponse = await supabase
              .from('users')
              .select('auth_id')
              .eq('id', userId)
              .maybeSingle();

          if (userResponse != null && userResponse['auth_id'] != null) {
            notificationUserId = userResponse['auth_id'] as String;
            _logger.i('Found auth_id for user $userId: $notificationUserId');
          } else {
            // Fallback: use users.id if auth_id is not set (for backward compatibility)
            notificationUserId = userId;
            _logger.w(
              'No auth_id found for user $userId, using users.id as fallback',
            );
          }
        } catch (e) {
          _logger.e('Error fetching auth_id for user $userId: $e');
          notificationUserId = userId; // Fallback
        }
      }

      _logger.i(
        'Using notification user ID: $notificationUserId (users.id: $userId)',
      );

      // Load initial notifications using auth.users.id
      await refresh(notificationUserId: notificationUserId);

      // Use auth.users.id for Realtime subscription (notification channels use auth.users.id)
      // The Edge Function broadcasts to private:notifications:user:{auth.users.id}
      final subscriptionUserId = notificationUserId;
      _logger.i(
        'Subscribing to notifications with auth ID: $subscriptionUserId (users.id: $userId)',
      );

      // Subscribe to realtime updates (includes admin channel if admin)
      await _realtimeService.subscribe(subscriptionUserId, isAdmin: isAdmin);

      // Listen for new notifications
      _realtimeSubscription = _realtimeService.notificationStream.listen(
        (notification) {
          _handleNewNotification(notification);
        },
        onError: (Object error) {
          _logger.e('Error in realtime notification stream: $error');
        },
      );

      await _dbRealtime.initialize();
      _dbSubscription = _dbRealtime
          .notificationsEventStream(subscriptionUserId)
          .listen(
            (event) {
              final map = event.newRecord;
              if (map.isEmpty) return;
              final n = AppNotification.fromMap(map);
              _handleNewNotification(n);
            },
            onError: (Object error) {
              _logger.e('Error in DB notifications stream: $error');
            },
          );

      _logger.i('NotificationController initialized for user $userId');
    } catch (e) {
      _logger.e('Error initializing NotificationController: $e');
    } finally {
      _isLoadingInitial = false;
      notifyListeners();
    }
  }

  /// Set callback for showing pop-up notifications
  static void setShowPopupCallback(void Function(AppNotification) callback) {
    _showPopupCallback = callback;
  }

  /// Handle new notification from realtime
  void _handleNewNotification(AppNotification notification) {
    // Check if notification already exists (avoid duplicates)
    final existingIndex = _allNotifications.indexWhere(
      (n) => n.id == notification.id,
    );

    if (existingIndex >= 0) {
      // Update existing notification
      _allNotifications[existingIndex] = notification;
    } else {
      // Add new notification at the beginning
      _allNotifications.insert(0, notification);

      // Show pop-up for new chat notifications
      if (notification.isChat &&
          notification.isInPopup &&
          _showPopupCallback != null) {
        _showPopupCallback!(notification);
      }
    }

    _logger.i('Added/updated notification: ${notification.id}');
    notifyListeners();
  }

  /// Refresh notifications from repository
  /// notificationUserId: auth.users.id (defaults to current user's auth_id)
  Future<void> refresh({String? notificationUserId}) async {
    if (_currentUserId == null) return;

    _isUpdating = true;
    notifyListeners();

    try {
      // Use provided notificationUserId or get auth.users.id from current user
      String? userIdForNotifications = notificationUserId;
      if (userIdForNotifications == null) {
        final supabase = Supabase.instance.client;
        userIdForNotifications = supabase.auth.currentUser?.id;

        // If still null, try to get from users table
        if (userIdForNotifications == null) {
          try {
            final userResponse = await supabase
                .from('users')
                .select('auth_id')
                .eq('id', _currentUserId!)
                .maybeSingle();

            if (userResponse != null && userResponse['auth_id'] != null) {
              userIdForNotifications = userResponse['auth_id'] as String;
            } else {
              userIdForNotifications = _currentUserId; // Fallback
            }
          } catch (e) {
            _logger.e('Error fetching auth_id: $e');
            userIdForNotifications = _currentUserId; // Fallback
          }
        }
      }

      if (userIdForNotifications == null) {
        _logger.w('Cannot refresh notifications: no user ID available');
        return;
      }

      // Fetch all notifications (history) using auth.users.id
      final all = await _repository.fetchHistory(
        userIdForNotifications,
        filter: NotificationFilter.all,
      );

      // Also fetch bell notifications to ensure we have the latest state
      final bell = await _repository.fetchBellNotifications(
        userIdForNotifications,
      );

      // Merge and deduplicate
      final Map<String, AppNotification> notificationMap = {};

      // Add all notifications
      for (final n in all) {
        notificationMap[n.id] = n;
      }

      // Update with bell notifications (they have latest state)
      for (final n in bell) {
        notificationMap[n.id] = n;
      }

      _allNotifications = notificationMap.values.toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

      _logger.i(
        'Refreshed ${_allNotifications.length} notifications for user $userIdForNotifications',
      );
    } catch (e) {
      _logger.e('Error refreshing notifications: $e');
    } finally {
      _isUpdating = false;
      notifyListeners();
    }
  }

  /// Mark notification as read
  Future<void> markAsRead(AppNotification notification) async {
    try {
      // Update local state immediately for instant UI feedback
      final index = _allNotifications.indexWhere(
        (n) => n.id == notification.id,
      );
      if (index >= 0) {
        _allNotifications[index] = notification.copyWith(
          readAt: DateTime.now(),
        );
        notifyListeners(); // Instant UI update
      }

      // Then update database (non-blocking)
      await _repository.markRead(notification.id);
    } catch (e) {
      _logger.e('Error marking notification as read: $e');
      // Refresh to sync state on error
      await refresh();
    }
  }

  /// Mark all chat notifications from a specific sender as read
  /// This is used when a user opens a chat conversation
  Future<void> markAllChatNotificationsFromSenderAsRead(String senderId) async {
    if (_currentUserId == null) return;

    try {
      // Get auth.users.id for notifications
      final supabase = Supabase.instance.client;
      final authUserId = supabase.auth.currentUser?.id;

      // If authUserId is not available, try to get it from users table
      String? notificationUserId = authUserId;
      if (notificationUserId == null) {
        try {
          final userResponse = await supabase
              .from('users')
              .select('auth_id')
              .eq('id', _currentUserId!)
              .maybeSingle();

          if (userResponse != null && userResponse['auth_id'] != null) {
            notificationUserId = userResponse['auth_id'] as String;
          } else {
            notificationUserId = _currentUserId; // Fallback
          }
        } catch (e) {
          _logger.e('Error fetching auth_id: $e');
          notificationUserId = _currentUserId; // Fallback
        }
      }

      if (notificationUserId == null) {
        _logger.w('Cannot mark notifications as read: no user ID available');
        return;
      }

      // Mark all chat notifications from this sender as read
      await _repository.markAllChatNotificationsFromSenderAsRead(
        notificationUserId,
        senderId,
      );

      // Update local state - mark all matching notifications as read
      for (int i = 0; i < _allNotifications.length; i++) {
        final notification = _allNotifications[i];
        if (notification.isChat &&
            !notification.isRead &&
            notification.meta.containsKey('sender_id') &&
            notification.meta['sender_id'] == senderId) {
          _allNotifications[i] = notification.copyWith(readAt: DateTime.now());
        }
      }

      notifyListeners();
      await refresh();
    } catch (e) {
      _logger.e('Error marking chat notifications from sender as read: $e');
      await refresh();
    }
  }

  /// Mark notification as unread
  Future<void> markAsUnread(AppNotification notification) async {
    try {
      // Update local state immediately for instant UI feedback
      final index = _allNotifications.indexWhere(
        (n) => n.id == notification.id,
      );
      if (index >= 0) {
        _allNotifications[index] = notification.copyWith(readAt: null);
        notifyListeners(); // Instant UI update
      }

      // Then update database (non-blocking)
      await _repository.markUnread(notification.id);
    } catch (e) {
      _logger.e('Error marking notification as unread: $e');
      await refresh();
    }
  }

  /// Archive notification
  Future<void> archive(AppNotification notification) async {
    try {
      await _repository.archive(notification.id);

      // Update local state
      final index = _allNotifications.indexWhere(
        (n) => n.id == notification.id,
      );
      if (index >= 0) {
        _allNotifications[index] = notification.copyWith(
          archivedAt: DateTime.now(),
        );
        notifyListeners();
      }
    } catch (e) {
      _logger.e('Error archiving notification: $e');
      await refresh();
    }
  }

  /// Unarchive notification
  Future<void> unarchive(AppNotification notification) async {
    try {
      await _repository.unarchive(notification.id);

      // Update local state
      final index = _allNotifications.indexWhere(
        (n) => n.id == notification.id,
      );
      if (index >= 0) {
        _allNotifications[index] = notification.copyWith(archivedAt: null);
        notifyListeners();
      }
    } catch (e) {
      _logger.e('Error unarchiving notification: $e');
      await refresh();
    }
  }

  /// Snooze notification
  Future<void> snooze(AppNotification notification, Duration duration) async {
    try {
      await _repository.snooze(notification.id, duration);

      // Update local state
      final index = _allNotifications.indexWhere(
        (n) => n.id == notification.id,
      );
      if (index >= 0) {
        final snoozeUntil = DateTime.now().add(duration);
        _allNotifications[index] = notification.copyWith(
          snoozedUntil: snoozeUntil,
        );
        notifyListeners();
      }
    } catch (e) {
      _logger.e('Error snoozing notification: $e');
      await refresh();
    }
  }

  /// Set notification muted state
  Future<void> setMuted(AppNotification notification, bool muted) async {
    try {
      if (muted) {
        await _repository.mute(notification.id);
      } else {
        await _repository.unmute(notification.id);
      }

      // Update local state
      final index = _allNotifications.indexWhere(
        (n) => n.id == notification.id,
      );
      if (index >= 0) {
        _allNotifications[index] = notification.copyWith(muted: muted);
        notifyListeners();
      }
    } catch (e) {
      _logger.e('Error setting notification muted state: $e');
      await refresh();
    }
  }

  /// Clear all popup notifications (mark all as read)
  Future<void> clearPopup() async {
    if (_currentUserId == null) return;

    try {
      // Get auth.users.id for notifications (user_notifications.user_id references auth.users.id)
      final supabase = Supabase.instance.client;
      final authUserId = supabase.auth.currentUser?.id;

      // If authUserId is not available, try to get it from users table
      String? notificationUserId = authUserId;
      if (notificationUserId == null) {
        try {
          final userResponse = await supabase
              .from('users')
              .select('auth_id')
              .eq('id', _currentUserId!)
              .maybeSingle();

          if (userResponse != null && userResponse['auth_id'] != null) {
            notificationUserId = userResponse['auth_id'] as String;
          } else {
            // Fallback: use users.id if auth_id is not set (for backward compatibility)
            notificationUserId = _currentUserId;
            _logger.w(
              'No auth_id found for user $_currentUserId, using users.id as fallback',
            );
          }
        } catch (e) {
          _logger.e('Error fetching auth_id for user $_currentUserId: $e');
          notificationUserId = _currentUserId; // Fallback
        }
      }

      if (notificationUserId == null) {
        _logger.w('Cannot clear notifications: no user ID available');
        return;
      }

      await _repository.markAllReadForUserNonChat(notificationUserId);
      await refresh();
    } catch (e) {
      _logger.e('Error clearing popup: $e');
      await refresh();
    }
  }

  Future<void> clearChatPopup() async {
    if (_currentUserId == null) return;

    try {
      final supabase = Supabase.instance.client;
      final authUserId = supabase.auth.currentUser?.id;

      String? notificationUserId = authUserId;
      if (notificationUserId == null) {
        try {
          final userResponse = await supabase
              .from('users')
              .select('auth_id')
              .eq('id', _currentUserId!)
              .maybeSingle();

          if (userResponse != null && userResponse['auth_id'] != null) {
            notificationUserId = userResponse['auth_id'] as String;
          } else {
            notificationUserId = _currentUserId;
          }
        } catch (e) {
          _logger.e('Error fetching auth_id for user $_currentUserId: $e');
          notificationUserId = _currentUserId;
        }
      }

      if (notificationUserId == null) {
        _logger.w('Cannot clear chat notifications: no user ID available');
        return;
      }

      await _repository.markAllReadForUserChat(notificationUserId);
      await refresh();
    } catch (e) {
      _logger.e('Error clearing chat popup: $e');
      await refresh();
    }
  }

  /// Reset controller (on logout)
  Future<void> reset() async {
    await _realtimeSubscription?.cancel();
    await _dbSubscription?.cancel();
    await _realtimeService.unsubscribe();

    _allNotifications = [];
    _currentUserId = null;
    _isLoadingInitial = false;
    _isUpdating = false;

    notifyListeners();
  }

  @override
  void dispose() {
    _realtimeSubscription?.cancel();
    _dbSubscription?.cancel();
    _realtimeService.dispose();
    super.dispose();
  }
}

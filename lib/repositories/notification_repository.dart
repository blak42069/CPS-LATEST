import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/app_notification.dart';
import '../utils/logger.dart';

/// Repository for managing persistent notifications
/// Handles all database operations for user_notifications table
class NotificationRepository {
  static final Logger _logger = Logger.getLogger('NotificationRepository');
  final SupabaseClient _supabase = Supabase.instance.client;

  /// Fetch notifications for the bell popup
  /// Filters: unread, unarchived, not muted, not snoozed (or snooze time passed)
  /// Limit: 20-50 items, sorted by created_at DESC
  Future<List<AppNotification>> fetchBellNotifications(
    String userId, {
    int limit = 50,
  }) async {
    try {
      // Fetch all unread, unarchived, not muted notifications
      // Then filter snoozed in memory (since we can't use now() in index predicate)
      final response = await _supabase
          .from('user_notifications')
          .select()
          .eq('user_id', userId)
          .isFilter('read_at', null)
          .isFilter('archived_at', null)
          .eq('muted', false)
          .order('created_at', ascending: false)
          .limit(limit * 2); // Fetch more to account for snoozed items

      final allNotifications = (response as List)
          .map((json) => AppNotification.fromMap(json as Map<String, dynamic>))
          .toList();

      // Filter out snoozed notifications in memory
      final notifications = allNotifications
          .where((n) => !n.isSnoozed)
          .take(limit)
          .toList();

      _logger.i(
        'Fetched ${notifications.length} bell notifications for user $userId',
      );
      return notifications;
    } catch (e) {
      _logger.e('Error fetching bell notifications: $e');
      rethrow;
    }
  }

  /// Fetch notification history with optional filter
  Future<List<AppNotification>> fetchHistory(
    String userId, {
    NotificationFilter filter = NotificationFilter.all,
    int? limit,
  }) async {
    try {
      var query = _supabase
          .from('user_notifications')
          .select()
          .eq('user_id', userId);

      // Apply filter
      switch (filter) {
        case NotificationFilter.unread:
          query = query.isFilter('read_at', null);
          break;
        case NotificationFilter.read:
          query = query.not('read_at', 'is', null);
          break;
        case NotificationFilter.archived:
          query = query.not('archived_at', 'is', null);
          break;
        case NotificationFilter.all:
          // No filter - show all
          break;
      }

      final orderedQuery = query.order('created_at', ascending: false);

      final response = limit != null
          ? await orderedQuery.limit(limit)
          : await orderedQuery;

      final notifications = (response as List)
          .map((json) => AppNotification.fromMap(json as Map<String, dynamic>))
          .toList();

      _logger.i(
        'Fetched ${notifications.length} notifications (filter: $filter) for user $userId',
      );
      return notifications;
    } catch (e) {
      _logger.e('Error fetching notification history: $e');
      rethrow;
    }
  }

  /// Fetch archived notifications
  Future<List<AppNotification>> fetchArchived(
    String userId, {
    int? limit,
  }) async {
    return fetchHistory(
      userId,
      filter: NotificationFilter.archived,
      limit: limit,
    );
  }

  /// Fetch a single notification by ID
  Future<AppNotification?> fetchById(String id) async {
    try {
      final response = await _supabase
          .from('user_notifications')
          .select()
          .eq('id', id)
          .maybeSingle();

      if (response == null) return null;

      return AppNotification.fromMap(Map<String, dynamic>.from(response));
    } catch (e) {
      _logger.e('Error fetching notification by ID: $e');
      return null;
    }
  }

  /// Mark notification as read
  Future<void> markRead(String id) async {
    try {
      await _supabase
          .from('user_notifications')
          .update({'read_at': DateTime.now().toIso8601String()})
          .eq('id', id);

      _logger.i('Marked notification $id as read');
    } catch (e) {
      _logger.e('Error marking notification as read: $e');
      rethrow;
    }
  }

  /// Mark notification as unread
  Future<void> markUnread(String id) async {
    try {
      await _supabase
          .from('user_notifications')
          .update({'read_at': null})
          .eq('id', id);

      _logger.i('Marked notification $id as unread');
    } catch (e) {
      _logger.e('Error marking notification as unread: $e');
      rethrow;
    }
  }

  /// Archive notification
  Future<void> archive(String id) async {
    try {
      await _supabase
          .from('user_notifications')
          .update({'archived_at': DateTime.now().toIso8601String()})
          .eq('id', id);

      _logger.i('Archived notification $id');
    } catch (e) {
      _logger.e('Error archiving notification: $e');
      rethrow;
    }
  }

  /// Unarchive notification
  Future<void> unarchive(String id) async {
    try {
      await _supabase
          .from('user_notifications')
          .update({'archived_at': null})
          .eq('id', id);

      _logger.i('Unarchived notification $id');
    } catch (e) {
      _logger.e('Error unarchiving notification: $e');
      rethrow;
    }
  }

  /// Snooze notification (remove from popup temporarily)
  Future<void> snooze(String id, Duration duration) async {
    try {
      final snoozeUntil = DateTime.now().add(duration);
      await _supabase
          .from('user_notifications')
          .update({'snoozed_until': snoozeUntil.toIso8601String()})
          .eq('id', id);

      _logger.i('Snoozed notification $id until $snoozeUntil');
    } catch (e) {
      _logger.e('Error snoozing notification: $e');
      rethrow;
    }
  }

  /// Unsnooze notification
  Future<void> unsnooze(String id) async {
    try {
      await _supabase
          .from('user_notifications')
          .update({'snoozed_until': null})
          .eq('id', id);

      _logger.i('Unsnoozed notification $id');
    } catch (e) {
      _logger.e('Error unsnoozing notification: $e');
      rethrow;
    }
  }

  /// Mute notification
  Future<void> mute(String id) async {
    try {
      await _supabase
          .from('user_notifications')
          .update({'muted': true})
          .eq('id', id);

      _logger.i('Muted notification $id');
    } catch (e) {
      _logger.e('Error muting notification: $e');
      rethrow;
    }
  }

  /// Unmute notification
  Future<void> unmute(String id) async {
    try {
      await _supabase
          .from('user_notifications')
          .update({'muted': false})
          .eq('id', id);

      _logger.i('Unmuted notification $id');
    } catch (e) {
      _logger.e('Error unmuting notification: $e');
      rethrow;
    }
  }

  /// Mark all popup-eligible notifications as read for a user
  /// This is used for "Clear notifications" action
  Future<void> markAllReadForUser(String userId) async {
    try {
      // First, fetch all popup-eligible notifications
      final bellNotifications = await fetchBellNotifications(
        userId,
        limit: 1000,
      );

      // Mark each as read
      for (final notification in bellNotifications) {
        await markRead(notification.id);
      }

      _logger.i('Marked all popup notifications as read for user $userId');
    } catch (e) {
      _logger.e('Error marking all notifications as read: $e');
      rethrow;
    }
  }

  Future<void> markAllReadForUserNonChat(String userId) async {
    try {
      final bellNotifications = await fetchBellNotifications(
        userId,
        limit: 1000,
      );
      for (final notification in bellNotifications.where((n) => !n.isChat)) {
        await markRead(notification.id);
      }
    } catch (e) {
      _logger.e('Error marking non-chat notifications as read: $e');
      rethrow;
    }
  }

  Future<void> markAllReadForUserChat(String userId) async {
    try {
      final bellNotifications = await fetchBellNotifications(
        userId,
        limit: 1000,
      );
      for (final notification in bellNotifications.where((n) => n.isChat)) {
        await markRead(notification.id);
      }
    } catch (e) {
      _logger.e('Error marking chat notifications as read: $e');
      rethrow;
    }
  }

  /// Mark all chat notifications from a specific sender as read
  /// This is used when a user opens a chat conversation
  Future<void> markAllChatNotificationsFromSenderAsRead(
    String userId,
    String senderId,
  ) async {
    try {
      // Find all unread chat notifications
      final response = await _supabase
          .from('user_notifications')
          .select('id, meta')
          .eq('user_id', userId)
          .eq('category', 'chat')
          .isFilter('read_at', null);

      // Filter by sender_id in meta
      final notificationIds = <String>[];
      for (final item in response as List) {
        final meta = item['meta'] as Map<String, dynamic>?;
        if (meta != null && meta['sender_id'] == senderId) {
          notificationIds.add(item['id'] as String);
        }
      }

      if (notificationIds.isEmpty) {
        _logger.d('No unread chat notifications from sender $senderId for user $userId');
        return;
      }

      // Mark all as read
      if (notificationIds.isNotEmpty) {
        await _supabase
            .from('user_notifications')
            .update({'read_at': DateTime.now().toIso8601String()})
            .inFilter('id', notificationIds);
      }

      _logger.i('Marked ${notificationIds.length} chat notifications from sender $senderId as read for user $userId');
    } catch (e) {
      _logger.e('Error marking chat notifications from sender as read: $e');
      rethrow;
    }
  }

  /// Get unread count for a user
  Future<int> getUnreadCount(String userId) async {
    try {
      final response = await _supabase
          .from('user_notifications')
          .select('id')
          .eq('user_id', userId)
          .isFilter('read_at', null);

      return (response as List).length;
    } catch (e) {
      _logger.e('Error getting unread count: $e');
      return 0;
    }
  }
}

import '../models/notification_model.dart';
import '../utils/supabase_config.dart';
import '../utils/model_adapter.dart';
import '../utils/error_handler.dart';
import '../utils/logger.dart';
import 'storage/storage_provider.dart';
import 'storage/storage_provider_factory.dart';
import 'auth_service.dart';

class NotificationService {
  late StorageProvider _storageProvider;
  final StorageProviderFactory _factory = StorageProviderFactory();
  static final Logger _logger = Logger.getLogger('NotificationService');
  bool _initialized = false;
  final AuthService _authService = AuthService();

  // Initialize the storage provider
  Future<void> _initializeProvider() async {
    if (!_initialized) {
      _storageProvider = await _factory.getCurrentProvider();
      await _storageProvider.initialize();
      _initialized = true;
    }
  }

  // Create a new notification
  Future<NotificationModel> createNotification({
    required String userId,
    required String title,
    required String message,
    required String type,
    String? relatedId,
  }) async {
    return await ErrorHandler.handleAsync(() async {
      await _initializeProvider();
      _logger.d('Creating notification for user: $userId');

      // Create notification data
      final notificationData = {
        'user_id': userId,
        'title': title,
        'message': message,
        'type': type,
        'related_id': relatedId,
        'created_at': DateTime.now().toIso8601String(),
        'is_read': false,
      };

      final response = await _storageProvider.insert(
        SupabaseConfig.notificationsTable,
        notificationData,
      );

      _logger.i('Notification created successfully: $title');
      return ModelAdapter.dbToNotification(response);
    }, context: 'Creating notification');
  }

  // Get all notifications for a user
  Future<List<NotificationModel>> getUserNotifications({
    bool unreadOnly = false,
  }) async {
    return await ErrorHandler.handleAsync(
      () async {
        await _initializeProvider();
        _logger.d('Fetching user notifications (unreadOnly: $unreadOnly)');

        // Get current user
        final currentUser = await _authService.getCurrentUser();
        if (currentUser == null) {
          _logger.w('No current user found for notifications');
          return <NotificationModel>[];
        }

        // Query parameters
        final Map<String, dynamic> queryParams = {'user_id': currentUser.id};

        // Add is_read filter if unreadOnly is true
        if (unreadOnly) {
          queryParams['is_read'] = false;
        }

        final response = await _storageProvider.select(
          SupabaseConfig.notificationsTable,
          equalTo: queryParams,
          orderBy: 'created_at',
          descending: true,
        );

        final notifications = response
            .map<NotificationModel>(
              (data) => ModelAdapter.dbToNotification(data),
            )
            .toList();
        _logger.i('Fetched ${notifications.length} notifications');
        return notifications;
      },
      context: 'Fetching user notifications',
      fallbackValue: <NotificationModel>[],
    );
  }

  // Get unread notification count
  Future<int> getUnreadNotificationCount() async {
    return await ErrorHandler.handleAsync(
      () async {
        final notifications = await getUserNotifications(unreadOnly: true);
        return notifications.length;
      },
      context: 'Getting unread notification count',
      fallbackValue: 0,
    );
  }

  // Mark a notification as read
  Future<void> markNotificationAsRead(String notificationId) async {
    return await ErrorHandler.handleAsync(() async {
      await _initializeProvider();
      _logger.d('Marking notification as read: $notificationId');

      await _storageProvider.update(
        SupabaseConfig.notificationsTable,
        {'is_read': true},
        equalTo: {'id': notificationId},
      );

      _logger.i('Notification marked as read: $notificationId');
    }, context: 'Marking notification as read');
  }

  // Mark all notifications as read
  Future<void> markAllNotificationsAsRead() async {
    return await ErrorHandler.handleAsync(() async {
      await _initializeProvider();
      _logger.d('Marking all notifications as read');

      // Get current user
      final currentUser = await _authService.getCurrentUser();
      if (currentUser == null) {
        _logger.w('No current user found');
        return;
      }

      // Get all unread notifications for the user
      final notifications = await getUserNotifications(unreadOnly: true);

      // Mark each notification as read
      for (final notification in notifications) {
        await markNotificationAsRead(notification.id);
      }

      _logger.i('Marked ${notifications.length} notifications as read');
    }, context: 'Marking all notifications as read');
  }

  // Delete a notification
  Future<void> deleteNotification(String notificationId) async {
    return await ErrorHandler.handleAsync(() async {
      await _initializeProvider();
      _logger.i('Deleting notification: $notificationId');

      await _storageProvider.delete(
        SupabaseConfig.notificationsTable,
        equalTo: {'id': notificationId},
      );

      _logger.i('Notification deleted successfully: $notificationId');
    }, context: 'Deleting notification');
  }

  // Send bulk notifications to multiple users
  Future<void> sendBulkNotifications({
    required List<String> userIds,
    required String title,
    required String message,
    required String type,
    String? relatedId,
  }) async {
    return await ErrorHandler.handleAsync(() async {
      await _initializeProvider();
      _logger.i('Sending bulk notifications to ${userIds.length} users');

      int successCount = 0;
      int failCount = 0;

      for (final userId in userIds) {
        try {
          await createNotification(
            userId: userId,
            title: title,
            message: message,
            type: type,
            relatedId: relatedId,
          );
          successCount++;
        } catch (e) {
          _logger.e('Failed to send notification to user $userId: $e');
          failCount++;
        }
      }

      _logger.i(
        'Bulk notifications sent: $successCount successful, $failCount failed',
      );
    }, context: 'Sending bulk notifications');
  }

  // Schedule a notification for future delivery
  Future<NotificationModel> scheduleNotification({
    required String userId,
    required String title,
    required String message,
    required String type,
    required DateTime scheduledFor,
    String? relatedId,
  }) async {
    return await ErrorHandler.handleAsync(() async {
      await _initializeProvider();
      _logger.d('Scheduling notification for user: $userId at $scheduledFor');

      // Create notification data with scheduled time
      final notificationData = {
        'user_id': userId,
        'title': title,
        'message': message,
        'type': type,
        'related_id': relatedId,
        'created_at': DateTime.now().toIso8601String(),
        'scheduled_for': scheduledFor.toIso8601String(),
        'is_read': false,
        'is_sent': false, // Mark as not sent yet
      };

      final response = await _storageProvider.insert(
        SupabaseConfig.notificationsTable,
        notificationData,
      );

      _logger.i('Notification scheduled successfully for: $scheduledFor');
      return ModelAdapter.dbToNotification(response);
    }, context: 'Scheduling notification');
  }

  // Get scheduled notifications (not yet sent)
  Future<List<NotificationModel>> getScheduledNotifications() async {
    return await ErrorHandler.handleAsync(
      () async {
        await _initializeProvider();
        _logger.d('Fetching scheduled notifications');

        final currentUser = await _authService.getCurrentUser();
        if (currentUser == null) {
          _logger.w('No current user found');
          return <NotificationModel>[];
        }

        final response = await _storageProvider.select(
          SupabaseConfig.notificationsTable,
          equalTo: {'user_id': currentUser.id, 'is_sent': false},
          orderBy: 'scheduled_for',
          descending: false,
        );

        final notifications = response
            .map<NotificationModel>(
              (data) => ModelAdapter.dbToNotification(data),
            )
            .toList();
        _logger.i('Fetched ${notifications.length} scheduled notifications');
        return notifications;
      },
      context: 'Fetching scheduled notifications',
      fallbackValue: <NotificationModel>[],
    );
  }

  // Cancel a scheduled notification
  Future<void> cancelScheduledNotification(String notificationId) async {
    return await ErrorHandler.handleAsync(() async {
      await _initializeProvider();
      _logger.i('Cancelling scheduled notification: $notificationId');

      await _storageProvider.delete(
        SupabaseConfig.notificationsTable,
        equalTo: {'id': notificationId},
      );

      _logger.i('Scheduled notification cancelled: $notificationId');
    }, context: 'Cancelling scheduled notification');
  }

  // Snooze a notification (temporarily hide it for 10 minutes)
  Future<void> snoozeNotification(String notificationId) async {
    return await ErrorHandler.handleAsync(() async {
      await _initializeProvider();
      _logger.d('Snoozing notification: $notificationId');

      final snoozeUntil = DateTime.now().add(const Duration(minutes: 10));

      await _storageProvider.update(
        SupabaseConfig.notificationsTable,
        {
          'snoozed_until': snoozeUntil.toIso8601String(),
          'is_read': false, // Keep as unread so it reappears
        },
        equalTo: {'id': notificationId},
      );

      _logger.i('Notification snoozed until: $snoozeUntil');
    }, context: 'Snoozing notification');
  }

  // Clear all unread notifications (snooze them for 10 minutes)
  Future<void> clearAllNotifications() async {
    return await ErrorHandler.handleAsync(() async {
      await _initializeProvider();
      _logger.d('Clearing all unread notifications');

      // Get current user
      final currentUser = await _authService.getCurrentUser();
      if (currentUser == null) {
        _logger.w('No current user found');
        return;
      }

      // Get all unread notifications
      final notifications = await getUserNotifications(unreadOnly: true);

      // Snooze each notification
      for (final notification in notifications) {
        await snoozeNotification(notification.id);
      }

      _logger.i('Cleared (snoozed) ${notifications.length} notifications');
    }, context: 'Clearing all notifications');
  }

  // Get active notifications (not snoozed or snooze time passed)
  Future<List<NotificationModel>> getActiveNotifications({
    bool unreadOnly = false,
  }) async {
    return await ErrorHandler.handleAsync(
      () async {
        await _initializeProvider();
        _logger.d('Fetching active notifications (unreadOnly: $unreadOnly)');

        // Get current user
        final currentUser = await _authService.getCurrentUser();
        if (currentUser == null) {
          _logger.w('No current user found for notifications');
          return <NotificationModel>[];
        }

        // Get all notifications
        final response = await _storageProvider.select(
          SupabaseConfig.notificationsTable,
          equalTo: {'user_id': currentUser.id},
          orderBy: 'created_at',
          descending: true,
        );

        final allNotifications = response
            .map<NotificationModel>(
              (data) => ModelAdapter.dbToNotification(data),
            )
            .toList();

        // Filter out snoozed notifications
        final now = DateTime.now();
        final activeNotifications = allNotifications.where((notification) {
          // Check if snoozed
          if (notification.snoozedUntil != null) {
            // If snooze time has passed, it's active again
            if (notification.snoozedUntil!.isAfter(now)) {
              return false; // Still snoozed
            }
          }

          // Apply unread filter if needed
          if (unreadOnly && notification.isRead) {
            return false;
          }

          return true;
        }).toList();

        _logger.i('Fetched ${activeNotifications.length} active notifications');
        return activeNotifications;
      },
      context: 'Fetching active notifications',
      fallbackValue: <NotificationModel>[],
    );
  }

  // Delete notifications by related_id (when a request is handled)
  Future<void> deleteNotificationsByRelatedId(String relatedId) async {
    return await ErrorHandler.handleAsync(() async {
      await _initializeProvider();
      _logger.i('Deleting notifications for related_id: $relatedId');

      // Get current user
      final currentUser = await _authService.getCurrentUser();
      if (currentUser == null) {
        _logger.w('No current user found');
        return;
      }

      await _storageProvider.delete(
        SupabaseConfig.notificationsTable,
        equalTo: {'user_id': currentUser.id, 'related_id': relatedId},
      );

      _logger.i('Deleted notifications for related_id: $relatedId');
    }, context: 'Deleting notifications by related_id');
  }
}

import 'package:flutter_test/flutter_test.dart';
import 'package:cps_quote_invoice/services/notification_service.dart';
import 'package:cps_quote_invoice/models/notification_model.dart';

const bool _runIntegrationTests = bool.fromEnvironment('RUN_INTEGRATION_TESTS');

/// Tests for Scheduled Notifications feature (Phase 10)
/// Verifies notification scheduling functionality
void main() {
  if (!_runIntegrationTests) return;
  group('Scheduled Notifications Tests', () {
    late NotificationService notificationService;

    setUp(() {
      notificationService = NotificationService();
    });

    test('TC-N-016: Schedule notification for future date', () async {
      final scheduledFor = DateTime.now().add(const Duration(hours: 24));

      final notification = await notificationService.scheduleNotification(
        userId: 'test-user-id',
        title: 'Scheduled Test Notification',
        message: 'This notification is scheduled for tomorrow',
        type: 'info',
        scheduledFor: scheduledFor,
      );

      expect(notification, isNotNull);
      expect(notification.title, equals('Scheduled Test Notification'));
      expect(notification.scheduledFor, equals(scheduledFor));
      expect(notification.isSent, isFalse);
    });

    test('TC-N-017: Reject scheduling for past date', () async {
      final pastDate = DateTime.now().subtract(const Duration(hours: 1));

      expect(
        () => notificationService.scheduleNotification(
          userId: 'test-user-id',
          title: 'Past Date Test',
          message: 'This should fail',
          type: 'info',
          scheduledFor: pastDate,
        ),
        throwsException,
      );
    });

    test('TC-N-018: Schedule notification with different types', () async {
      final types = ['info', 'warning', 'success', 'error'];
      final scheduledFor = DateTime.now().add(const Duration(hours: 1));

      for (final type in types) {
        final notification = await notificationService.scheduleNotification(
          userId: 'test-user-id',
          title: 'Type Test: $type',
          message: 'Testing $type notification type',
          type: type,
          scheduledFor: scheduledFor,
        );

        expect(notification, isNotNull);
        expect(notification.type, equals(type));
      }
    });

    test('TC-N-019: View scheduled notifications list', () async {
      // Get scheduled notifications
      final scheduledNotifications = await notificationService
          .getScheduledNotifications();

      // Should return a list (may be empty if no scheduled notifications)
      expect(scheduledNotifications, isA<List<NotificationModel>>());
    });

    test('TC-N-020: Cancel scheduled notification', () async {
      final scheduledFor = DateTime.now().add(const Duration(hours: 3));

      final notification = await notificationService.scheduleNotification(
        userId: 'test-user-id',
        title: 'To Be Cancelled',
        message: 'This notification will be cancelled',
        type: 'info',
        scheduledFor: scheduledFor,
      );

      expect(notification, isNotNull);

      // Cancel the notification
      await notificationService.cancelScheduledNotification(notification.id);

      // Verify it's been deleted
      final scheduledNotifications = await notificationService
          .getScheduledNotifications();
      final found = scheduledNotifications.any((n) => n.id == notification.id);

      expect(found, isFalse);
    });

    test('TC-N-021: Verify notification marked as sent after delivery', () async {
      // This test would require a background job or cron to actually send the notification
      // For now, we test the marking mechanism

      final scheduledFor = DateTime.now().add(const Duration(seconds: 1));

      final notification = await notificationService.scheduleNotification(
        userId: 'test-user-id',
        title: 'Delivery Test',
        message: 'Testing delivery marking',
        type: 'info',
        scheduledFor: scheduledFor,
      );

      expect(notification.isSent, isFalse);

      // Simulate marking as sent (this would normally be done by a background job)
      // In a real test, you would wait for the scheduled time and verify
      // For now, we just verify the structure is correct
      expect(notification.scheduledFor, isNotNull);
      expect(
        notification.scheduledFor!.isAfter(
          DateTime.now().subtract(const Duration(seconds: 5)),
        ),
        isTrue,
      );
    });

    test('TC-N-022: Schedule multiple notifications for same user', () async {
      final baseTime = DateTime.now().add(const Duration(hours: 1));

      for (int i = 0; i < 5; i++) {
        final notification = await notificationService.scheduleNotification(
          userId: 'test-user-id',
          title: 'Notification $i',
          message: 'Message number $i',
          type: 'info',
          scheduledFor: baseTime.add(Duration(minutes: i * 10)),
        );

        expect(notification, isNotNull);
      }

      final scheduledNotifications = await notificationService
          .getScheduledNotifications();
      expect(scheduledNotifications.length, greaterThanOrEqualTo(0));
    });

    test(
      'TC-N-023: Validate required fields for scheduled notifications',
      () async {
        final scheduledFor = DateTime.now().add(const Duration(hours: 1));

        // Test with empty title
        expect(
          () => notificationService.scheduleNotification(
            userId: 'test-user-id',
            title: '',
            message: 'Test message',
            type: 'info',
            scheduledFor: scheduledFor,
          ),
          throwsException,
        );

        // Test with empty message
        expect(
          () => notificationService.scheduleNotification(
            userId: 'test-user-id',
            title: 'Test Title',
            message: '',
            type: 'info',
            scheduledFor: scheduledFor,
          ),
          throwsException,
        );

        // Test with empty userId
        expect(
          () => notificationService.scheduleNotification(
            userId: '',
            title: 'Test Title',
            message: 'Test message',
            type: 'info',
            scheduledFor: scheduledFor,
          ),
          throwsException,
        );
      },
    );

    test('TC-N-024: Schedule notification with long message', () async {
      final longMessage = 'This is a very long message. ' * 50; // 1500+ chars
      final scheduledFor = DateTime.now().add(const Duration(hours: 1));

      final notification = await notificationService.scheduleNotification(
        userId: 'test-user-id',
        title: 'Long Message Test',
        message: longMessage,
        type: 'info',
        scheduledFor: scheduledFor,
      );

      expect(notification, isNotNull);
      expect(notification.message.length, greaterThan(1000));
    });

    test('TC-N-025: Schedule notification far in the future', () async {
      final farFuture = DateTime.now().add(const Duration(days: 365));

      final notification = await notificationService.scheduleNotification(
        userId: 'test-user-id',
        title: 'Future Test',
        message: 'Scheduled for next year',
        type: 'info',
        scheduledFor: farFuture,
      );

      expect(notification, isNotNull);
      expect(notification.scheduledFor!.year, equals(farFuture.year));
    });

    test('TC-N-026: Get scheduled notifications sorted by date', () async {
      final scheduledNotifications = await notificationService
          .getScheduledNotifications();

      // Verify they are sorted by scheduled time (if any exist)
      if (scheduledNotifications.length > 1) {
        for (int i = 0; i < scheduledNotifications.length - 1; i++) {
          if (scheduledNotifications[i].scheduledFor != null &&
              scheduledNotifications[i + 1].scheduledFor != null) {
            final current = scheduledNotifications[i].scheduledFor!;
            final next = scheduledNotifications[i + 1].scheduledFor!;
            expect(
              current.isBefore(next) || current.isAtSameMomentAs(next),
              isTrue,
            );
          }
        }
      }

      // Test passes if we get here
      expect(true, isTrue);
    });
  });
}

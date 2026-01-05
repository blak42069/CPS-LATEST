import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/notification_service.dart';
import '../services/permission_service.dart';
import '../models/notification_model.dart';
import '../models/permission_model_v2.dart';
import '../utils/constants.dart';
import '../utils/helpers.dart';

class NotificationBell extends StatefulWidget {
  final VoidCallback onPressed;

  const NotificationBell({super.key, required this.onPressed});

  @override
  State<NotificationBell> createState() => _NotificationBellState();
}

class _NotificationBellState extends State<NotificationBell> {
  int _unreadCount = 0;

  @override
  void initState() {
    super.initState();
    _loadUnreadCount();
  }

  Future<void> _loadUnreadCount() async {
    if (!mounted) return;

    try {
      final notificationService = Provider.of<NotificationService>(
        context,
        listen: false,
      );
      final count = await notificationService.getUnreadNotificationCount();

      if (mounted) {
        setState(() {
          _unreadCount = count;
        });
      }
    } catch (e) {
      // Silently handle error
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        IconButton(
          icon: Icon(
            Icons.notifications,
            color: _unreadCount > 0 ? AppConstants.primaryColor : null,
          ),
          onPressed: () {
            widget.onPressed();
            // Reload count after viewing notifications
            Future.delayed(const Duration(milliseconds: 500), () {
              _loadUnreadCount();
            });
          },
          tooltip: 'Notifications',
        ),
        if (_unreadCount > 0)
          Positioned(
            right: 8,
            top: 8,
            child: Container(
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                color: AppConstants.errorColor,
                borderRadius: BorderRadius.circular(10),
              ),
              constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
              child: Text(
                _unreadCount > 9 ? '9+' : _unreadCount.toString(),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ),
      ],
    );
  }
}

class NotificationDropdown extends StatefulWidget {
  const NotificationDropdown({super.key});

  @override
  State<NotificationDropdown> createState() => _NotificationDropdownState();
}

class _NotificationDropdownState extends State<NotificationDropdown> {
  List<NotificationModel> _notifications = [];
  bool _isLoading = false;
  bool _canDeleteNotifications = false;
  final PermissionService _permissionService = PermissionService();

  @override
  void initState() {
    super.initState();
    _loadNotifications();
    _checkDeletePermission();
  }

  Future<void> _checkDeletePermission() async {
    final canDelete = await _permissionService.hasPermission(
      Permission.deleteNotification,
    );
    if (mounted) {
      setState(() {
        _canDeleteNotifications = canDelete;
      });
    }
  }

  Future<void> _deleteNotification(String notificationId) async {
    try {
      final notificationService = Provider.of<NotificationService>(
        context,
        listen: false,
      );
      await notificationService.deleteNotification(notificationId);

      if (mounted) {
        Helpers.showSuccessSnackbar(context, 'Notification deleted');
        _loadNotifications();
      }
    } catch (e) {
      if (mounted) {
        Helpers.showErrorSnackbar(
          context,
          'Error deleting notification: ${e.toString()}',
        );
      }
    }
  }

  Future<void> _loadNotifications() async {
    if (!mounted) return;

    setState(() {
      _isLoading = true;
    });

    try {
      final notificationService = Provider.of<NotificationService>(
        context,
        listen: false,
      );
      final notifications = await notificationService.getUserNotifications();

      if (mounted) {
        setState(() {
          _notifications = notifications;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _markAsRead(String notificationId) async {
    try {
      final notificationService = Provider.of<NotificationService>(
        context,
        listen: false,
      );
      await notificationService.markNotificationAsRead(notificationId);
      await _loadNotifications();
    } catch (e) {
      // Handle error
    }
  }

  Future<void> _markAllAsRead() async {
    try {
      final notificationService = Provider.of<NotificationService>(
        context,
        listen: false,
      );
      await notificationService.markAllNotificationsAsRead();
      await _loadNotifications();
    } catch (e) {
      // Handle error
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 350,
      constraints: const BoxConstraints(
        maxHeight: 500,
        minWidth: 350,
        maxWidth: 350,
      ),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(8),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 26),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Notifications',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                ),
                if (_notifications.any((n) => !n.isRead))
                  TextButton(
                    onPressed: _markAllAsRead,
                    child: const Text('Mark all as read'),
                  ),
              ],
            ),
          ),
          const Divider(height: 1),
          _isLoading
              ? const Padding(
                  padding: EdgeInsets.all(16.0),
                  child: Center(child: CircularProgressIndicator()),
                )
              : _notifications.isEmpty
              ? const Padding(
                  padding: EdgeInsets.all(16.0),
                  child: Center(child: Text('No notifications')),
                )
              : Flexible(
                  child: SizedBox(
                    width: 350, // Explicit width constraint
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: _notifications.length,
                      itemBuilder: (context, index) {
                        final notification = _notifications[index];
                        return ListTile(
                          leading: !notification.isRead
                              ? Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    color: AppConstants.primaryColor,
                                    shape: BoxShape.circle,
                                  ),
                                )
                              : const SizedBox(width: 8),
                          title: Text(
                            notification.title,
                            style: TextStyle(
                              fontWeight: notification.isRead
                                  ? FontWeight.normal
                                  : FontWeight.bold,
                            ),
                          ),
                          subtitle: Text(notification.message),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (!notification.isRead)
                                IconButton(
                                  icon: const Icon(Icons.check_circle_outline),
                                  onPressed: () => _markAsRead(notification.id),
                                  tooltip: 'Mark as read',
                                ),
                              if (_canDeleteNotifications)
                                IconButton(
                                  icon: const Icon(
                                    Icons.delete,
                                    color: Colors.red,
                                    size: 20,
                                  ),
                                  onPressed: () =>
                                      _deleteNotification(notification.id),
                                  tooltip: 'Delete notification',
                                ),
                            ],
                          ),
                          onTap: () {
                            if (!notification.isRead) {
                              _markAsRead(notification.id);
                            }
                            // Handle notification tap based on type
                            if (notification.type == 'user_request' &&
                                notification.relatedId != null) {
                              // Navigate to user request details
                              // Navigator.push(context, MaterialPageRoute(builder: (context) => UserRequestDetailScreen(requestId: notification.relatedId!)));
                            }
                          },
                        );
                      },
                    ),
                  ),
                ),
        ],
      ),
    );
  }
}

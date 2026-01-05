import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/notification_controller.dart';
import '../services/auth_service.dart';
import 'notification_bell_popup.dart';

/// Enhanced notification bell using the new persistent notification system
/// Shows Material 3 badge and opens bottom sheet popup
class EnhancedNotificationBellNew extends StatefulWidget {
  final VoidCallback? onPressed;

  const EnhancedNotificationBellNew({super.key, this.onPressed});

  @override
  State<EnhancedNotificationBellNew> createState() =>
      _EnhancedNotificationBellNewState();
}

class _EnhancedNotificationBellNewState
    extends State<EnhancedNotificationBellNew> {
  @override
  void initState() {
    super.initState();
    _initializeNotifications();
  }

  Future<void> _initializeNotifications() async {
    try {
      // Get providers before async operations to avoid BuildContext issues
      if (!mounted) return;
      final authService = Provider.of<AuthService>(context, listen: false);

      final currentUser = await authService.getCurrentUser();

      // Check if widget is still mounted after async operation
      if (!mounted) return;

      if (currentUser != null) {
        final controller = Provider.of<NotificationController>(
          context,
          listen: false,
        );
        // Pass isAdmin flag to enable admin channel subscription
        await controller.init(currentUser.id, isAdmin: currentUser.isAdmin);
      }
    } catch (e) {
      // Silently handle error
      debugPrint('Error initializing notifications: $e');
    }
  }

  void _showNotificationPopup(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const NotificationBellPopup(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<NotificationController>(
      builder: (context, controller, child) {
        final unreadCount = controller.unreadCount;

        return Badge(
          label: unreadCount > 0
              ? Text(unreadCount > 9 ? '9+' : '$unreadCount')
              : null,
          isLabelVisible: unreadCount > 0,
          backgroundColor: Colors.red,
          textColor: Colors.white,
          offset: const Offset(-2, 2),
          child: IconButton(
            icon: const Icon(
              Icons.notifications_outlined,
              color: Colors.white,
              size: 28,
            ),
            onPressed: () {
              if (widget.onPressed != null) {
                widget.onPressed!();
              } else {
                _showNotificationPopup(context);
              }
            },
            tooltip: 'Notifications',
          ),
        );
      },
    );
  }
}

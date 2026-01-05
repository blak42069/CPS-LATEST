import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../pages/conversations_page.dart';
import '../providers/notification_controller.dart';
import '../services/auth_service.dart';
import 'notification_bell_popup.dart';

/// M3 Chat icon button to navigate to conversations
/// Similar to EnhancedNotificationBellNew but for chat
class ChatIconButton extends StatefulWidget {
  const ChatIconButton({super.key});

  @override
  State<ChatIconButton> createState() => _ChatIconButtonState();
}

class _ChatIconButtonState extends State<ChatIconButton> {
  @override
  void initState() {
    super.initState();
    _initializeNotifications();
  }

  Future<void> _initializeNotifications() async {
    try {
      if (!mounted) return;
      final authService = Provider.of<AuthService>(context, listen: false);
      final currentUser = await authService.getCurrentUser();
      if (!mounted) return;
      if (currentUser != null) {
        final controller =
            Provider.of<NotificationController>(context, listen: false);
        await controller.init(currentUser.id, isAdmin: currentUser.isAdmin);
      }
    } catch (e) {
      debugPrint('Error initializing chat notifications: $e');
    }
  }

  void _showChatPopup(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const NotificationBellPopup(chatOnly: true),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<NotificationController>(
      builder: (context, controller, child) {
        final unreadCount = controller.chatUnreadCount;
        return Badge(
          label: unreadCount > 0
              ? Text(unreadCount > 9 ? '9+' : '$unreadCount')
              : null,
          isLabelVisible: unreadCount > 0,
          backgroundColor: Colors.red,
          textColor: Colors.white,
          offset: const Offset(-2, 2),
          child: GestureDetector(
            onLongPress: () {
              Navigator.of(context).push(ConversationsPage.route());
            },
            child: IconButton(
              icon: const Icon(
                Icons.forum_outlined,
                color: Colors.white,
                size: 28,
              ),
              onPressed: () => _showChatPopup(context),
              tooltip: 'Chat',
            ),
          ),
        );
      },
    );
  }
}


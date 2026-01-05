import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../providers/notification_controller.dart';
import '../models/app_notification.dart';
import '../pages/chat_page.dart';
import '../utils/user_utils.dart';

/// Widget that listens to notifications and shows pop-ups for new chat messages
/// This should be placed at the root of the app to have access to navigator context
class NotificationPopupHandler extends StatefulWidget {
  final Widget child;

  const NotificationPopupHandler({super.key, required this.child});

  @override
  State<NotificationPopupHandler> createState() =>
      _NotificationPopupHandlerState();
}

class _NotificationPopupHandlerState extends State<NotificationPopupHandler> {
  @override
  void initState() {
    super.initState();
    // Set up the pop-up callback to show notifications
    NotificationController.setShowPopupCallback(_showNotificationPopup);
  }

  @override
  void dispose() {
    // Clear the callback when widget is disposed
    NotificationController.setShowPopupCallback((_) {});
    super.dispose();
  }

  /// Show a pop-up notification for new chat messages
  void _showNotificationPopup(AppNotification notification) {
    if (!mounted) return;

    // Only show pop-ups for chat notifications
    if (!notification.isChat) return;

    // Get the sender ID from notification meta
    final senderId = notification.meta['sender_id'] as String?;
    if (senderId == null) return;

    // Show a snackbar with action buttons
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              notification.title,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 4),
            Text(
              notification.body,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
        duration: const Duration(seconds: 5),
        backgroundColor: Colors.blue.shade700,
        action: SnackBarAction(
          label: 'Open Chat',
          textColor: Colors.white,
          onPressed: () async {
            // Fetch contact information and navigate to chat detail screen
            try {
              final supabase = Supabase.instance.client;

              if (!mounted) return;

              final profile = await supabase
                  .from('profiles')
                  .select('username')
                  .eq('id', senderId)
                  .single();
              final username = profile['username'] as String? ?? 'User';

              // Find or create conversation
              final authId = supabase.auth.currentUser!.id;
              final myUserId =
                  await resolveUsersIdFromAuthId(supabase, authId) ?? authId;

              // Check if conversation exists for current user, then filter client-side for exact pair
              final userChats = await supabase
                  .from('conversations')
                  .select()
                  .or('user1_id.eq.$myUserId,user2_id.eq.$myUserId');

              String? chatId;
              for (var chat in userChats as List) {
                final user1 = chat['user1_id'] as String;
                final user2 = chat['user2_id'] as String;
                if ((user1 == myUserId && user2 == senderId) ||
                    (user1 == senderId && user2 == myUserId)) {
                  chatId = chat['id'] as String;
                  break;
                }
              }

              // Create conversation if it doesn't exist
              if (chatId == null) {
                final newChat = await supabase
                    .from('conversations')
                    .insert({'user1_id': myUserId, 'user2_id': senderId})
                    .select()
                    .single();
                chatId = newChat['id'] as String;
              }

              if (mounted) {
                Navigator.of(context).push(
                  ChatPage.route(
                    chatId: chatId,
                    otherUserId: senderId,
                    otherUsername: username,
                  ),
                );
              }
            } catch (e) {
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Error opening chat: ${e.toString()}'),
                    backgroundColor: Colors.red,
                  ),
                );
              }
            }
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return widget.child;
  }
}

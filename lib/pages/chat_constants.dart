import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../services/presence_service.dart';
import '../utils/helpers.dart';

/// Supabase client
final supabase = Supabase.instance.client;

/// Simple preloader inside a Center widget
const preloader =
    Center(child: CircularProgressIndicator(color: Colors.orange));

/// Error message to display the user when unexpected error occurs.
const unexpectedErrorMessage = 'Unexpected error occured.';

/// Set of extension methods to easily display a snackbar
extension ShowSnackBar on BuildContext {
  /// Displays a basic snackbar
  void showSnackBar({
    required String message,
    Color backgroundColor = Colors.white,
  }) {
    ScaffoldMessenger.of(this).showSnackBar(SnackBar(
      content: Text(message),
      backgroundColor: backgroundColor,
    ));
  }

  /// Displays a red snackbar indicating error
  void showErrorSnackBar({required String message}) {
    showSnackBar(message: message, backgroundColor: Colors.red);
  }
}

class UserStatusText extends StatelessWidget {
  const UserStatusText({
    super.key,
    required this.userId,
    this.style,
    this.onlineColor,
    this.offlineColor,
  });

  final String userId;
  final TextStyle? style;
  final Color? onlineColor;
  final Color? offlineColor;

  @override
  Widget build(BuildContext context) {
    final presenceService = PresenceService();
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return StreamBuilder<Set<String>>(
      stream:
          presenceService.onlineUsersStream ??
          Stream<Set<String>>.value(presenceService.onlineUsers),
      initialData: presenceService.onlineUsers,
      builder: (context, presenceSnapshot) {
        final isOnline =
            (presenceSnapshot.data ?? const <String>{}).contains(userId);
        
        // Get last seen from presence service first (more accurate for recently offline users)
        DateTime? lastSeen = presenceService.lastSeen(userId);
        
        return StreamBuilder<List<Map<String, dynamic>>>(
          stream: supabase
              .from('users')
              .stream(primaryKey: ['id'])
              .eq('id', userId)
              .map((rows) => rows),
          builder: (context, userSnapshot) {
            // If we don't have last seen from presence service, try to get it from database
            if (lastSeen == null) {
              final rows = userSnapshot.data;
              if (rows != null && rows.isNotEmpty) {
                final row = rows.first;
                final v = row['last_seen_at'];
                if (v is String) {
                  lastSeen = DateTime.tryParse(v);
                } else if (v is DateTime) {
                  lastSeen = v;
                } else if (v is int) {
                  lastSeen = DateTime.fromMillisecondsSinceEpoch(v);
                }
              }
            }
            
            // If user is online, use current time as last seen (shows "just now" or "a moment ago")
            if (isOnline) {
              lastSeen = DateTime.now();
            }

            // Always show last seen, even when online
            final text = lastSeen != null
                ? 'Last seen ${Helpers.formatChatTimestamp(lastSeen!)}'
                : 'Offline';
            final renderStyle = (style ??
                    theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w500,
                    ))!
                .copyWith(
              color: isOnline
                  ? (onlineColor ?? colorScheme.onSurface.withValues(alpha: 0.8))
                  : (offlineColor ??
                      colorScheme.onSurface.withValues(alpha: 0.7)),
            );
            return Text(
              text,
              style: renderStyle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            );
          },
        );
      },
    );
  }
}


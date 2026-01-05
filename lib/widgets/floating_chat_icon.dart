import 'package:flutter/material.dart';
import '../utils/constants.dart';
import '../pages/conversations_page.dart';
import 'dart:async';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../utils/user_utils.dart';

/// Floating chat icon that appears when there are unread messages
/// Uses M3 Expressive design with smooth animations
class FloatingChatIcon extends StatefulWidget {
  const FloatingChatIcon({super.key});

  @override
  State<FloatingChatIcon> createState() => _FloatingChatIconState();
}

class _FloatingChatIconState extends State<FloatingChatIcon>
    with SingleTickerProviderStateMixin {
  StreamSubscription<List<Map<String, dynamic>>>? _conversationsSubscription;
  int _unreadCount = 0;
  late AnimationController _animationController;
  late Animation<double> _scaleAnimation;
  late Animation<double> _opacityAnimation;

  @override
  void initState() {
    super.initState();

    // Initialize animation controller
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );

    _scaleAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.elasticOut),
    );

    _opacityAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeInOut),
    );

    _initializeUnreadCount();
  }

  Future<void> _initializeUnreadCount() async {
    try {
      final supabase = Supabase.instance.client;
      final authId = supabase.auth.currentUser?.id;
      final myUserId = authId == null ? null : await resolveUsersIdFromAuthId(supabase, authId);
      if (myUserId == null) return;

      // Stream conversations and calculate unread count
      final conversationsStream = supabase
          .from('conversations')
          .stream(primaryKey: ['id'])
          .order('updated_at', ascending: false);

      _conversationsSubscription = conversationsStream.listen((conversations) async {
        if (!mounted) return;
        int totalUnread = 0;
        try {
          final unreadRows = await supabase
              .from('messages')
              .select('id')
              .eq('receiver_id', myUserId)
              .isFilter('read_at', null);
          totalUnread = (unreadRows as List).length;
        } catch (_) {}
        if (mounted) {
          setState(() {
            final wasVisible = _unreadCount > 0;
            _unreadCount = totalUnread;
            final isVisible = _unreadCount > 0;

            // Animate appearance/disappearance
            if (isVisible && !wasVisible) {
              _animationController.forward();
            } else if (!isVisible && wasVisible) {
              _animationController.reverse();
            }
          });
        }
      });
    } catch (e) {
      // Silently handle errors - don't show icon if service fails
      if (mounted) {
        setState(() => _unreadCount = 0);
      }
    }
  }

  void _navigateToChat() {
    Navigator.push(
      context,
      ConversationsPage.route(),
    );
  }

  @override
  void dispose() {
    _conversationsSubscription?.cancel();
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_unreadCount == 0) {
      return const SizedBox.shrink();
    }

    return AnimatedBuilder(
      animation: _animationController,
      builder: (context, child) {
        return Opacity(
          opacity: _opacityAnimation.value,
          child: Transform.scale(
            scale: _scaleAnimation.value,
            child: Positioned(
              bottom: 24,
              right: 24,
              child: Material(
                elevation: 8,
                shadowColor: AppConstants.primaryColor.withValues(alpha: 0.5),
                shape: const CircleBorder(),
                child: Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: [
                        AppConstants.primaryColor,
                        AppConstants.accentColor,
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AppConstants.primaryColor.withValues(alpha: 0.4),
                        blurRadius: 12,
                        spreadRadius: 4,
                      ),
                    ],
                  ),
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      IconButton(
                        icon: const Icon(
                          Icons.chat_bubble,
                          color: Colors.white,
                          size: 28,
                        ),
                        onPressed: _navigateToChat,
                        tooltip:
                            '$_unreadCount unread message${_unreadCount > 1 ? 's' : ''}',
                      ),
                      // Unread badge
                      if (_unreadCount > 0)
                        Positioned(
                          top: 4,
                          right: 4,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.red,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 2),
                            ),
                            constraints: const BoxConstraints(
                              minWidth: 20,
                              minHeight: 20,
                            ),
                            child: Center(
                              child: Text(
                                _unreadCount > 99 ? '99+' : '$_unreadCount',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

import 'package:flutter/material.dart';
import '../utils/constants.dart';
import 'global_chat_modal.dart';
import 'dart:async';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../utils/user_utils.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Global chat button that appears on the right bottom of all screens
/// Similar to the new chat icon on conversations screen
/// Now draggable and shows two overlapping speech bubbles
class GlobalChatButton extends StatefulWidget {
  const GlobalChatButton({super.key});

  @override
  State<GlobalChatButton> createState() => _GlobalChatButtonState();
}

class _GlobalChatButtonState extends State<GlobalChatButton> {
  StreamSubscription<List<Map<String, dynamic>>>? _conversationsSubscription;
  int _unreadCount = 0;
  Offset? _position; // Will be calculated based on screen size
  bool _isDragging = false;

  @override
  void initState() {
    super.initState();
    _loadPosition();
    _initializeUnreadCount();
  }

  Future<void> _loadPosition() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final x = prefs.getDouble('chat_button_x');
      final y = prefs.getDouble('chat_button_y');
      if (x != null && y != null && mounted) {
        setState(() {
          _position = Offset(x, y);
        });
      }
    } catch (e) {
      // Use default position if loading fails
    }
  }

  Future<void> _savePosition(Offset position) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble('chat_button_x', position.dx);
      await prefs.setDouble('chat_button_y', position.dy);
    } catch (e) {
      // Silently handle save errors
    }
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
            _unreadCount = totalUnread;
          });
        }
      });
    } catch (e) {
      // Silently handle errors
      if (mounted) {
        setState(() => _unreadCount = 0);
      }
    }
  }

  void _showChatModal(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const GlobalChatModal(),
    );
  }

  @override
  void dispose() {
    _conversationsSubscription?.cancel();
    super.dispose();
  }

  Widget _buildOverlappingChatBubbles() {
    return Stack(
      alignment: Alignment.center,
      children: [
        // First (back) speech bubble - positioned higher and to the left
        Transform.translate(
          offset: const Offset(-4, -3),
          child: Icon(
            Icons.chat_bubble,
            color: Colors.white.withValues(alpha: 0.85),
            size: 22,
          ),
        ),
        // Second (front) speech bubble - overlapping, positioned lower and to the right
        Transform.translate(
          offset: const Offset(4, 3),
          child: Icon(
            Icons.chat_bubble,
            color: Colors.white,
            size: 22,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.of(context).size;
    
    // Calculate default position (bottom-right: 24px from right, 24px from bottom)
    // Convert to top-left coordinates
    final defaultX = screenSize.width - 56 - 24;
    final defaultY = screenSize.height - 56 - 24;
    
    // Use saved position or default
    final currentPosition = _position ?? Offset(defaultX, defaultY);
    
    // Ensure position stays within screen bounds
    final clampedX = currentPosition.dx.clamp(0.0, screenSize.width - 56);
    final clampedY = currentPosition.dy.clamp(0.0, screenSize.height - 56);
    final clampedPosition = Offset(clampedX, clampedY);

    return Positioned(
      left: clampedPosition.dx,
      top: clampedPosition.dy,
      child: GestureDetector(
        onPanStart: (details) {
          setState(() {
            _isDragging = true;
          });
        },
        onPanUpdate: (details) {
          final newPosition = Offset(
            (clampedPosition.dx + details.delta.dx).clamp(0.0, screenSize.width - 56),
            (clampedPosition.dy + details.delta.dy).clamp(0.0, screenSize.height - 56),
          );
          setState(() {
            _position = newPosition;
          });
        },
        onPanEnd: (details) {
          setState(() {
            _isDragging = false;
          });
          if (_position != null) {
            _savePosition(_position!);
          }
        },
        child: Material(
          elevation: _isDragging ? 16 : 8,
          shadowColor: AppConstants.primaryColor.withValues(alpha: 0.5),
          shape: const CircleBorder(),
          child: Container(
            width: 56,
            height: 56,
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
                  blurRadius: _isDragging ? 16 : 12,
                  spreadRadius: _isDragging ? 6 : 4,
                ),
              ],
            ),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(28),
                    onTap: () => _showChatModal(context),
                    child: Center(
                      child: _buildOverlappingChatBubbles(),
                    ),
                  ),
                ),
                // Unread badge - only show chat-related notifications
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
    );
  }
}


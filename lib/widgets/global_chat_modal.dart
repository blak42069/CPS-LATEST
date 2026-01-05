import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../pages/chat_page.dart';
import '../pages/chat_constants.dart';
import '../providers/notification_controller.dart';
import '../services/presence_service.dart';
import '../utils/helpers.dart';
import '../utils/user_utils.dart';
import '../widgets/contacts_popup.dart';
import '../models/app_notification.dart';

/// Global chat modal with tabs for Conversations and Notifications
class GlobalChatModal extends StatefulWidget {
  const GlobalChatModal({super.key});

  @override
  State<GlobalChatModal> createState() => _GlobalChatModalState();
}

class _GlobalChatModalState extends State<GlobalChatModal>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final mediaQuery = MediaQuery.of(context);
    final screenHeight = mediaQuery.size.height;
    final maxHeight = screenHeight * 0.9;

    return Container(
      height: maxHeight,
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        children: [
          // Header with close button
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: colorScheme.outline.withValues(alpha: 0.2),
                  width: 1,
                ),
              ),
            ),
            child: Row(
              children: [
                Text(
                  'Chat',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Spacer(),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.of(context).pop(),
                  tooltip: 'Close',
                ),
              ],
            ),
          ),
          // Tabs
          TabBar(
            controller: _tabController,
            tabs: const [
              Tab(
                icon: Icon(Icons.chat_bubble_outline),
                text: 'Conversations',
              ),
              Tab(
                icon: Icon(Icons.notifications_outlined),
                text: 'Notifications',
              ),
            ],
          ),
          // Tab content
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                // Conversations tab
                _ConversationsTab(),
                // Notifications tab
                _NotificationsTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Conversations tab content - embeds the conversations list
class _ConversationsTab extends StatefulWidget {
  @override
  State<_ConversationsTab> createState() => _ConversationsTabState();
}

class _ConversationsTabState extends State<_ConversationsTab> {
  @override
  Widget build(BuildContext context) {
    // Use the conversations page body directly with a floating action button
    return Stack(
      children: [
        const _ConversationsList(),
        Positioned(
          bottom: 16,
          right: 16,
          child: FloatingActionButton.extended(
            onPressed: () {
              ContactsPopup.show(context);
            },
            tooltip: 'New Chat',
            icon: const Icon(Icons.person_add_rounded),
            label: const Text('New Chat'),
          ),
        ),
      ],
    );
  }
}

/// Conversations list widget extracted from ConversationsPage
class _ConversationsList extends StatefulWidget {
  const _ConversationsList();

  @override
  State<_ConversationsList> createState() => _ConversationsListState();
}

class _ConversationsListState extends State<_ConversationsList> {
  Stream<List<Map<String, dynamic>>> _conversationsStream =
      Stream<List<Map<String, dynamic>>>.value([]);
  final Map<String, String> _usernameCache = {};
  final Map<String, String?> _profilePictureCache = {};
  final Map<String, Map<String, dynamic>> _lastMessageCache = {};
  final Map<String, int> _unreadCounts = {};
  bool _isLoadingDetails = false;
  List<Map<String, dynamic>> _currentConversations = [];
  String? _myUserId;

  @override
  void initState() {
    super.initState();
    _initializeUserId();
  }

  Future<void> _initializeUserId() async {
    try {
      final authUserId = supabase.auth.currentUser!.id;
      final myUserRecord = await supabase
          .from('users')
          .select('id')
          .eq('auth_id', authUserId)
          .single();
      _myUserId = myUserRecord['id'] as String;
      _initializeStream();
    } catch (e) {
      debugPrint('Error initializing user ID in conversations list: $e');
      _myUserId = supabase.auth.currentUser!.id;
      _initializeStream();
    }
  }

  void _initializeStream() {
    if (_myUserId == null) return;

    _conversationsStream = supabase
        .from('conversations')
        .stream(primaryKey: ['id'])
        .order('updated_at', ascending: false)
        .map((maps) {
          final filtered = maps.where((map) {
            final user1Id = map['user1_id'] as String;
            final user2Id = map['user2_id'] as String;
            return user1Id == _myUserId || user2Id == _myUserId;
          }).toList();
          return filtered;
        });

    setState(() {});
  }

  Future<void> _loadConversationDetails(
    List<Map<String, dynamic>> conversations,
  ) async {
    if (_isLoadingDetails || conversations.isEmpty || _myUserId == null) return;
    _isLoadingDetails = true;
    final myUserId = _myUserId!;
    bool hasUpdates = false;
    final futures = <Future<void>>[];

    for (var conv in conversations) {
      final user1Id = conv['user1_id'] as String;
      final user2Id = conv['user2_id'] as String;
      final otherUserId = user1Id == myUserId ? user2Id : user1Id;

      if (!_usernameCache.containsKey(otherUserId)) {
        futures.add(
          supabase
              .from('profiles')
              .select('username')
              .eq('id', otherUserId)
              .single()
              .then((profile) {
                if (mounted) {
                  _usernameCache[otherUserId] = profile['username'] as String;
                  hasUpdates = true;
                }
              })
              .catchError((_) {
                if (mounted) {
                  _usernameCache[otherUserId] = 'Unknown';
                  hasUpdates = true;
                }
              }),
        );
      }

      if (!_profilePictureCache.containsKey(otherUserId)) {
        futures.add(
          supabase
              .from('users')
              .select('profile_picture')
              .eq('id', otherUserId)
              .maybeSingle()
              .then((user) {
                if (!mounted) return;
                final profilePic = user?['profile_picture'] as String?;
                _profilePictureCache[otherUserId] = profilePic;
                hasUpdates = true;
              })
              .catchError((Object e) {
                debugPrint('Error loading profile picture: $e');
              }),
        );
      }
    }

    await Future.wait(futures);

    try {
      final convIds = conversations.map((c) => c['id'] as String).toList();
      final rows = await supabase
          .from('messages')
          .select('id, chat_id')
          .eq('receiver_id', myUserId)
          .isFilter('read_at', null)
          .inFilter('chat_id', convIds);
      if (mounted) {
        final map = <String, int>{};
        for (final row in rows as List) {
          final cid = row['chat_id'] as String;
          map[cid] = (map[cid] ?? 0) + 1;
        }
        for (final cid in convIds) {
          _unreadCounts[cid] = map[cid] ?? 0;
        }
        hasUpdates = true;
      }
    } catch (_) {}

    _isLoadingDetails = false;
    if (mounted && hasUpdates) {
      setState(() {});
    }
  }

  DateTime _conversationSortTime(Map<String, dynamic> conv) {
    final convId = conv['id'] as String?;
    if (convId != null) {
      final last = _lastMessageCache[convId]?['created_at'];
      if (last is String) {
        final parsed = DateTime.tryParse(last);
        if (parsed != null) return parsed;
      }
    }
    final updatedAt = conv['updated_at'];
    if (updatedAt is String) {
      final parsed = DateTime.tryParse(updatedAt);
      if (parsed != null) return parsed;
    }
    return DateTime.fromMillisecondsSinceEpoch(0);
  }

  Future<void> _openConversation(Map<String, dynamic> convMap) async {
    if (_myUserId == null) return;
    final myUserId = _myUserId!;
    final user1Id = convMap['user1_id'] as String;
    final user2Id = convMap['user2_id'] as String;
    final otherUserId = user1Id == myUserId ? user2Id : user1Id;
    final convId = convMap['id'] as String;

    try {
      String username;
      if (_usernameCache.containsKey(otherUserId)) {
        username = _usernameCache[otherUserId]!;
      } else {
        final profile = await supabase
            .from('profiles')
            .select('username')
            .eq('id', otherUserId)
            .single();
        username = profile['username'] as String;
        _usernameCache[otherUserId] = username;
      }

      if (!mounted) return;
      
      // Close the modal first, then navigate to chat
      Navigator.of(context).pop();
      
      Navigator.of(context, rootNavigator: true)
          .push(
            ChatPage.route(
              chatId: convId,
              otherUserId: otherUserId,
              otherUsername: username,
            ),
          )
          .then((_) {
            if (mounted) {
              _loadConversationDetails(_currentConversations);
            }
          });
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error opening conversation: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final presenceService = PresenceService();

    return StreamBuilder<Set<String>>(
      stream: presenceService.onlineUsersStream ??
          Stream<Set<String>>.value(presenceService.onlineUsers),
      initialData: presenceService.onlineUsers,
      builder: (context, onlineSnapshot) {
        final onlineUsers = onlineSnapshot.data ?? const <String>{};
        return StreamBuilder<List<Map<String, dynamic>>>(
          stream: _conversationsStream,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24.0),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.error_outline_rounded,
                        color: colorScheme.error,
                        size: 64,
                      ),
                      const SizedBox(height: 24),
                      Text(
                        'Error loading conversations',
                        style: theme.textTheme.titleLarge?.copyWith(
                          color: colorScheme.onSurface,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }

            if (snapshot.hasData) {
              final conversations = snapshot.data!;
              final conversationsSorted = [...conversations]
                ..sort(
                  (a, b) => _conversationSortTime(b).compareTo(_conversationSortTime(a)),
                );

              if (conversationsSorted != _currentConversations) {
                _currentConversations = conversationsSorted;
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  _loadConversationDetails(conversationsSorted);
                });
              }

              if (conversationsSorted.isEmpty) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.chat_bubble_outline_rounded,
                          size: 80,
                          color: colorScheme.onSurface.withValues(alpha: 0.5),
                        ),
                        const SizedBox(height: 24),
                        Text(
                          'No conversations yet',
                          style: theme.textTheme.titleLarge?.copyWith(
                            color: colorScheme.onSurface,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }

              if (_myUserId == null) {
                return const Center(child: CircularProgressIndicator());
              }

              final myUserId = _myUserId!;
              return ListView.separated(
                padding: const EdgeInsets.all(8),
                itemCount: conversationsSorted.length,
                separatorBuilder: (context, index) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final conv = conversationsSorted[index];
                  final user1Id = conv['user1_id'] as String;
                  final user2Id = conv['user2_id'] as String;
                  final otherUserId = user1Id == myUserId ? user2Id : user1Id;
                  final convId = conv['id'] as String;

                  final username = _usernameCache[otherUserId] ?? 'Loading...';
                  final profilePicture = _profilePictureCache[otherUserId];
                  final avatarProvider = Helpers.getProfileImageProvider(profilePicture);
                  final unreadCount = _unreadCounts[convId] ?? 0;
                  final hasUnread = unreadCount > 0;
                  final isOnline = onlineUsers.contains(otherUserId);

                  return Card(
                    margin: EdgeInsets.zero,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: InkWell(
                      onTap: () => _openConversation(conv),
                      borderRadius: BorderRadius.circular(16),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          children: [
                            Stack(
                              clipBehavior: Clip.none,
                              children: [
                                CircleAvatar(
                                  radius: 28,
                                  backgroundColor: colorScheme.primaryContainer,
                                  backgroundImage: avatarProvider,
                                  onBackgroundImageError: avatarProvider != null
                                      ? (exception, stackTrace) {
                                          debugPrint('Error loading profile image: $exception');
                                        }
                                      : null,
                                  child: avatarProvider == null
                                      ? Text(
                                          username.length >= 2
                                              ? username.substring(0, 2).toUpperCase()
                                              : '?',
                                          style: TextStyle(
                                            color: colorScheme.onPrimaryContainer,
                                            fontWeight: FontWeight.w600,
                                            fontSize: 18,
                                          ),
                                        )
                                      : null,
                                ),
                                if (isOnline)
                                  Positioned(
                                    right: 0,
                                    bottom: 0,
                                    child: Container(
                                      width: 12,
                                      height: 12,
                                      decoration: BoxDecoration(
                                        color: colorScheme.tertiary,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: colorScheme.surface,
                                          width: 2,
                                        ),
                                      ),
                                    ),
                                  ),
                                if (hasUnread)
                                  Positioned(
                                    right: -2,
                                    top: -2,
                                    child: Badge(
                                      label: Text(
                                        unreadCount > 99 ? '99+' : '$unreadCount',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      backgroundColor: colorScheme.error,
                                      textColor: colorScheme.onError,
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          username,
                                          style: theme.textTheme.titleMedium?.copyWith(
                                            fontWeight: hasUnread
                                                ? FontWeight.w600
                                                : FontWeight.w500,
                                            color: colorScheme.onSurface,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  UserStatusText(userId: otherUserId),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              );
            } else {
              return const Center(child: CircularProgressIndicator());
            }
          },
        );
      },
    );
  }
}

/// Notifications tab content
class _NotificationsTab extends StatelessWidget {
  Future<void> _handleNotificationTap(
    BuildContext context,
    AppNotification notification,
  ) async {
    if (!notification.isChat || !notification.meta.containsKey('sender_id')) {
      return;
    }

    final senderId = notification.meta['sender_id'] as String?;
    if (senderId == null) return;

    try {
      // Mark all chat notifications from this sender as read
      final controller = Provider.of<NotificationController>(
        context,
        listen: false,
      );
      await controller.markAllChatNotificationsFromSenderAsRead(senderId);

      if (!context.mounted) return;

      // Get user data - use supabase from chat_constants
      final response = await supabase
          .from('users')
          .select()
          .eq('id', senderId)
          .single();

      if (!context.mounted) return;

      // Get username from user data
      final username =
          response['first_name'] != null && response['last_name'] != null
              ? '${response['first_name']} ${response['last_name']}'
              : (response['email'] as String? ?? 'User');

      // Find or create conversation
      final authId = supabase.auth.currentUser!.id;
      final myUserId = await resolveUsersIdFromAuthId(supabase, authId);
      if (myUserId == null) {
        if (context.mounted) {
          Helpers.showErrorSnackbar(
            context,
            'Unable to open chat. User record not found.',
          );
        }
        return;
      }

      // Check if conversation exists
      final existingChats = await supabase
          .from('conversations')
          .select()
          .or('user1_id.eq.$myUserId,user2_id.eq.$myUserId');

      String? chatId;
      for (var chat in existingChats) {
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

      // Close the modal first, then navigate to chat
      if (!context.mounted) return;
      Navigator.of(context).pop(); // Close modal

      // Navigate to chat page using root navigator
      Navigator.of(context, rootNavigator: true).push<void>(
        ChatPage.route(
          chatId: chatId,
          otherUserId: senderId,
          otherUsername: username,
        ),
      );
    } catch (e) {
      if (context.mounted) {
        Helpers.showErrorSnackbar(
          context,
          'Error opening chat: ${e.toString()}',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<NotificationController>(
      builder: (context, controller, child) {
        final chatNotifications = controller.popupChatNotifications;

        if (chatNotifications.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.notifications_none,
                  size: 64,
                  color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.5),
                ),
                const SizedBox(height: 16),
                Text(
                  'No chat notifications',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7),
                      ),
                ),
              ],
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.all(8),
          itemCount: chatNotifications.length,
          itemBuilder: (context, index) {
            final notification = chatNotifications[index];
            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: Theme.of(context).colorScheme.primaryContainer,
                  child: const Icon(Icons.chat_bubble),
                ),
                title: Text(notification.title),
                subtitle: Text(notification.body),
                trailing: notification.isRead
                    ? null
                    : Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          color: Colors.blue,
                          shape: BoxShape.circle,
                        ),
                      ),
                onTap: () => _handleNotificationTap(context, notification),
              ),
            );
          },
        );
      },
    );
  }
}


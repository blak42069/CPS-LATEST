import 'package:flutter/material.dart';
import 'chat_page.dart';
import 'chat_constants.dart';
import '../services/presence_service.dart';
import '../utils/helpers.dart';
import '../widgets/contacts_popup.dart';

/// Page to display all conversations
class ConversationsPage extends StatefulWidget {
  const ConversationsPage({super.key});

  static Route<void> route() {
    return MaterialPageRoute(builder: (context) => const ConversationsPage());
  }

  @override
  State<ConversationsPage> createState() => _ConversationsPageState();
}

class _ConversationsPageState extends State<ConversationsPage> {
  Stream<List<Map<String, dynamic>>> _conversationsStream =
      Stream<List<Map<String, dynamic>>>.value([]);
  final Map<String, String> _usernameCache = {};
  final Map<String, String?> _profilePictureCache = {};
  final Map<String, Map<String, dynamic>> _lastMessageCache = {};
  final Map<String, int> _unreadCounts = {};
  bool _isLoadingDetails = false;
  List<Map<String, dynamic>> _currentConversations = [];

  String? _myUserId; // users.id (not auth.users.id)

  @override
  void initState() {
    super.initState();
    _initializeUserId();
  }

  Future<void> _initializeUserId() async {
    try {
      // Get the current user's users.id from auth_id
      final authUserId = supabase.auth.currentUser!.id;
      final myUserRecord = await supabase
          .from('users')
          .select('id')
          .eq('auth_id', authUserId)
          .single();
      _myUserId = myUserRecord['id'] as String;

      // Now initialize the stream with the correct user ID
      _initializeStream();
    } catch (e) {
      debugPrint('Error initializing user ID in conversations page: $e');
      // Fallback: use auth user ID (might not work but won't crash)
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

    setState(() {}); // Trigger rebuild with stream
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
      final convId = conv['id'] as String;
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
                debugPrint('Loaded profile picture for $otherUserId: ${profilePic != null && profilePic.isNotEmpty ? "has image" : "no image"}');
              })
              .catchError((Object e) {
                debugPrint('Error loading profile picture for $otherUserId: $e');
              }),
        );
      }
      futures.add(
        supabase
            .from('messages')
            .select('content, created_at')
            .eq('chat_id', convId)
            .order('created_at', ascending: false)
            .limit(1)
            .maybeSingle()
            .then((lastMessage) {
              if (mounted) {
                if (lastMessage != null) {
                  _lastMessageCache[convId] = lastMessage;
                } else {
                  _lastMessageCache.remove(convId);
                }
                hasUpdates = true;
              }
            })
              .catchError((Object e) {
                debugPrint('Error loading last message for conversation $convId: $e');
              }),
      );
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
      // Get other user's username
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
      Navigator.of(context)
          .push(
            ChatPage.route(
              chatId: convId,
              otherUserId: otherUserId,
              otherUsername: username,
            ),
          )
          .then((_) {
            // Refresh unread counts when returning from chat
            if (mounted) {
              _loadConversationDetails(_currentConversations);
            }
          });
    } catch (error) {
      if (!mounted) return;
      context.showErrorSnackBar(message: unexpectedErrorMessage);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final presenceService = PresenceService();

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Conversations',
          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 22),
        ),
      ),
      body: StreamBuilder<Set<String>>(
        stream:
            presenceService.onlineUsersStream ??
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
                        const SizedBox(height: 8),
                        Text(
                          '${snapshot.error}',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colorScheme.onSurface.withValues(alpha: 0.7),
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 24),
                        FilledButton.icon(
                          onPressed: () {
                            setState(() {});
                          },
                          icon: const Icon(Icons.refresh_rounded),
                          label: const Text('Retry'),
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
                    (a, b) => _conversationSortTime(
                      b,
                    ).compareTo(_conversationSortTime(a)),
                  );

                // Update current conversations and load details
                if (conversationsSorted != _currentConversations) {
                  _currentConversations = conversationsSorted;
                  // Trigger loading of details when conversations change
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
                          const SizedBox(height: 8),
                          Text(
                            'Start a conversation with someone',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: colorScheme.onSurface.withValues(
                                alpha: 0.7,
                              ),
                            ),
                          ),
                          const SizedBox(height: 32),
                          FilledButton.icon(
                            onPressed: () {
                              ContactsPopup.show(context);
                            },
                            icon: const Icon(Icons.person_add_rounded),
                            label: const Text('Start a new chat'),
                            style: FilledButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 24,
                                vertical: 16,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                if (_myUserId == null) {
                  return preloader;
                }
                final myUserId = _myUserId!;
                return ListView.separated(
                  padding: const EdgeInsets.all(8),
                  itemCount: conversationsSorted.length,
                  separatorBuilder: (context, index) =>
                      const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final conv = conversationsSorted[index];
                    final user1Id = conv['user1_id'] as String;
                    final user2Id = conv['user2_id'] as String;
                    final otherUserId = user1Id == myUserId ? user2Id : user1Id;
                    final convId = conv['id'] as String;

                    final username =
                        _usernameCache[otherUserId] ?? 'Loading...';
                    final profilePicture = _profilePictureCache[otherUserId];
                    final avatarProvider = Helpers.getProfileImageProvider(
                      profilePicture,
                    );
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
                              // Avatar with badge
                              Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  CircleAvatar(
                                    radius: 28,
                                    backgroundColor:
                                        colorScheme.primaryContainer,
                                    backgroundImage: avatarProvider,
                                    onBackgroundImageError: avatarProvider != null
                                        ? (exception, stackTrace) {
                                            debugPrint('Error loading profile image for user $otherUserId: $exception');
                                            debugPrint('Profile picture URL was: $profilePicture');
                                          }
                                        : null,
                                    child: avatarProvider == null
                                        ? Text(
                                            username.length >= 2
                                                ? username
                                                      .substring(0, 2)
                                                      .toUpperCase()
                                                : '?',
                                            style: TextStyle(
                                              color: colorScheme
                                                  .onPrimaryContainer,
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
                                          unreadCount > 99
                                              ? '99+'
                                              : '$unreadCount',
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
                              // Content
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      username,
                                      style: theme.textTheme.titleMedium
                                          ?.copyWith(
                                            fontWeight: hasUnread
                                                ? FontWeight.w600
                                                : FontWeight.w500,
                                            color: colorScheme.onSurface,
                                          ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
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
                return preloader;
              }
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          ContactsPopup.show(context);
        },
        tooltip: 'New Chat',
        icon: const Icon(Icons.person_add_rounded),
        label: const Text('New Chat'),
      ),
    );
  }
}

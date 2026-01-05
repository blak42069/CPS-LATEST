import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/profile.dart';
import '../services/presence_service.dart';
import '../utils/constants.dart';
import '../utils/helpers.dart';
import 'chat_page.dart';
import 'chat_constants.dart';

/// Page to display all contacts and start a new chat
class ContactsPage extends StatefulWidget {
  const ContactsPage({super.key});

  static Route<void> route() {
    return MaterialPageRoute(builder: (context) => const ContactsPage());
  }

  @override
  State<ContactsPage> createState() => _ContactsPageState();
}

class _ContactsPageState extends State<ContactsPage> {
  late final Stream<List<Profile>> _contactsStream;
  final Map<String, Map<String, dynamic>> _userDetailsCache = {};
  final Set<String> _loadingUserDetails = {};

  DateTime? _parseMaybeDateTime(dynamic value) {
    if (value == null) return null;
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
    return null;
  }

  Future<void> _ensureUserDetails(String userId) async {
    if (_userDetailsCache.containsKey(userId)) return;
    if (_loadingUserDetails.contains(userId)) return;
    _loadingUserDetails.add(userId);
    try {
      final data = await supabase
          .from('users')
          .select('*')
          .eq('id', userId)
          .maybeSingle();
      if (!mounted) return;
      setState(() {
        _userDetailsCache[userId] = {
          'profilePicture': data?['profile_picture'],
          'lastSeenAt': _parseMaybeDateTime(data?['last_seen_at']),
        };
      });
    } catch (_) {
    } finally {
      _loadingUserDetails.remove(userId);
    }
  }

  @override
  void initState() {
    super.initState();
    final authUserId = supabase.auth.currentUser!.id;

    // Stream all profiles except the current user
    // Note: profiles.id = users.id, so we need to get users.id from auth_id
    _contactsStream = supabase
        .from('profiles')
        .stream(primaryKey: ['id'])
        .order('username')
        .asyncMap((maps) async {
          try {
            // Get the users.id from auth_id
            final myUserRecord = await supabase
                .from('users')
                .select('id')
                .eq('auth_id', authUserId)
                .maybeSingle();
            final myUserId = myUserRecord?['id'] as String?;

            if (myUserId == null) {
              debugPrint(
                '⚠️ ContactsPage: Could not find users.id for auth_id: $authUserId',
              );
              // Return all profiles as fallback (might include current user, but better than nothing)
              return maps.map((map) => Profile.fromMap(map)).toList();
            }

            debugPrint(
              '✅ ContactsPage: Found ${maps.length} profiles, filtering out user: $myUserId',
            );
            final filtered = maps
                .where((map) => map['id'] != myUserId)
                .map((map) => Profile.fromMap(map))
                .toList();
            debugPrint(
              '✅ ContactsPage: After filtering: ${filtered.length} contacts',
            );
            return filtered;
          } catch (e) {
            debugPrint('❌ ContactsPage: Error filtering contacts: $e');
            // Return all profiles as fallback
            return maps.map((map) => Profile.fromMap(map)).toList();
          }
        });
  }

  Future<void> _startChat(Profile contact) async {
    final authUserId = supabase.auth.currentUser!.id;

    try {
      // Get the users.id from auth_id (conversations table uses users.id, not auth.users.id)
      final myUserRecord = await supabase
          .from('users')
          .select('id')
          .eq('auth_id', authUserId)
          .single();
      final myUserId = myUserRecord['id'] as String;

      String? chatId;

      // Check if conversation already exists between these two specific users
      // Query for conversations where current user is involved, then filter for the specific contact
      final existingChats = await supabase
          .from('conversations')
          .select()
          .or('user1_id.eq.$myUserId,user2_id.eq.$myUserId');

      // Find existing conversation between these two specific users
      for (var chat in existingChats) {
        final user1 = chat['user1_id'] as String;
        final user2 = chat['user2_id'] as String;
        if ((user1 == myUserId && user2 == contact.id) ||
            (user1 == contact.id && user2 == myUserId)) {
          chatId = chat['id'] as String;
          break;
        }
      }

      // Create new conversation if it doesn't exist
      if (chatId == null) {
        try {
          final newChat = await supabase
              .from('conversations')
              .insert({'user1_id': myUserId, 'user2_id': contact.id})
              .select()
              .single();
          chatId = newChat['id'] as String;
        } on PostgrestException catch (e) {
          // Handle 409 conflict, foreign key constraint violation, or RLS policy violation
          // 42501 = RLS policy violation (might happen if conversation was created by another user)
          if (e.code == '409' ||
              e.code == '23505' ||
              e.code == '23503' ||
              e.code == '42501') {
            // Wait a bit for the conversation to be created (in case of race condition)
            await Future<void>.delayed(const Duration(milliseconds: 500));

            // Try to fetch the conversation again with a more specific query
            // Check both directions: (user1=me, user2=contact) OR (user1=contact, user2=me)
            final retryChats = await supabase
                .from('conversations')
                .select()
                .or('user1_id.eq.$myUserId,user2_id.eq.$myUserId')
                .limit(100);

            // Find the conversation with this specific contact
            Map<String, dynamic>? foundChat;
            for (var chat in retryChats) {
              final user1 = chat['user1_id'] as String;
              final user2 = chat['user2_id'] as String;
              if ((user1 == myUserId && user2 == contact.id) ||
                  (user1 == contact.id && user2 == myUserId)) {
                foundChat = chat;
                break;
              }
            }

            if (foundChat == null) {
              // If still not found, try one more time after a longer delay
              await Future<void>.delayed(const Duration(milliseconds: 1000));
              final finalRetry = await supabase
                  .from('conversations')
                  .select()
                  .or('user1_id.eq.$myUserId,user2_id.eq.$myUserId')
                  .limit(100);

              for (var chat in finalRetry) {
                final user1 = chat['user1_id'] as String;
                final user2 = chat['user2_id'] as String;
                if ((user1 == myUserId && user2 == contact.id) ||
                    (user1 == contact.id && user2 == myUserId)) {
                  foundChat = chat;
                  break;
                }
              }

              if (foundChat == null) {
                throw Exception(
                  'Failed to create or find conversation. Please try again.',
                );
              }
            }
            chatId = foundChat['id'] as String;
          } else {
            rethrow;
          }
        }
      }

      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        ChatPage.route(
          chatId: chatId,
          otherUserId: contact.id,
          otherUsername: contact.username,
        ),
      );
    } catch (error) {
      debugPrint('Error starting chat: $error');
      if (!mounted) return;
      context.showErrorSnackBar(
        message: 'Failed to start chat: ${error.toString()}',
      );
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
          'Contacts',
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
          return StreamBuilder<List<Profile>>(
            stream: _contactsStream,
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
                          'Error loading contacts',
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
                      ],
                    ),
                  ),
                );
              }

              if (snapshot.hasData) {
                final contacts = snapshot.data!;
                if (contacts.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24.0),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.people_outline_rounded,
                            size: 80,
                            color: colorScheme.onSurface.withValues(alpha: 0.5),
                          ),
                          const SizedBox(height: 24),
                          Text(
                            'No contacts available',
                            style: theme.textTheme.titleLarge?.copyWith(
                              color: colorScheme.onSurface,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'There are no other users to chat with',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: colorScheme.onSurface.withValues(
                                alpha: 0.7,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.all(8),
                  itemCount: contacts.length,
                  separatorBuilder: (context, index) =>
                      const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final contact = contacts[index];
                    _ensureUserDetails(contact.id);
                    final avatarProvider = Helpers.getProfileImageProvider(
                      _userDetailsCache[contact.id]?['profilePicture']
                          as String?,
                    );
                    final isOnline = onlineUsers.contains(contact.id);
                    final statusColor = isOnline
                        ? Colors.green
                        : AppConstants.errorColor;
                    return Card(
                      margin: EdgeInsets.zero,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: InkWell(
                        onTap: () => _startChat(contact),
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
                                    backgroundColor:
                                        colorScheme.primaryContainer,
                                    backgroundImage: avatarProvider,
                                    child: avatarProvider == null
                                        ? Text(
                                            contact.username.length >= 2
                                                ? contact.username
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
                                ],
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      contact.username,
                                      style: theme.textTheme.titleMedium
                                          ?.copyWith(
                                            fontWeight: FontWeight.w500,
                                            color: colorScheme.onSurface,
                                          ),
                                    ),
                                    const SizedBox(height: 2),
                                    UserStatusText(userId: contact.id),
                                  ],
                                ),
                              ),
                              Container(
                                width: 10,
                                height: 10,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: statusColor,
                                  border: Border.all(
                                    color: colorScheme.surface,
                                    width: 2,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Icon(
                                Icons.chevron_right_rounded,
                                color: colorScheme.onSurface.withValues(
                                  alpha: 0.5,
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
    );
  }
}

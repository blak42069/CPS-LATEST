import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/profile.dart';
import '../services/presence_service.dart';
import '../utils/constants.dart';
import '../utils/helpers.dart';
import '../pages/chat_page.dart';
import '../pages/chat_constants.dart';

/// Compact contacts popup widget positioned in bottom right corner
/// Similar to notifications popup but for contacts list
class ContactsPopup extends StatefulWidget {
  const ContactsPopup({super.key});

  static Future<void> show(BuildContext context) {
    return showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.3),
      barrierDismissible: true,
      builder: (context) => const ContactsPopup(),
    );
  }

  @override
  State<ContactsPopup> createState() => _ContactsPopupState();
}

class _ContactsPopupState extends State<ContactsPopup> {
  late final Stream<List<Profile>> _contactsStream;
  final Map<String, Map<String, dynamic>> _userDetailsCache = {};
  final Set<String> _loadingUserDetails = {};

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
              return maps.map((map) => Profile.fromMap(map)).toList();
            }

            final filtered = maps
                .where((map) => map['id'] != myUserId)
                .map((map) => Profile.fromMap(map))
                .toList();
            return filtered;
          } catch (e) {
            debugPrint('❌ ContactsPopup: Error filtering contacts: $e');
            return maps.map((map) => Profile.fromMap(map)).toList();
          }
        });
  }

  Future<void> _startChat(Profile contact) async {
    final authUserId = supabase.auth.currentUser!.id;

    try {
      // Get the users.id from auth_id
      final myUserRecord = await supabase
          .from('users')
          .select('id')
          .eq('auth_id', authUserId)
          .single();
      final myUserId = myUserRecord['id'] as String;

      String? chatId;

      // Check if conversation already exists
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
          if (e.code == '409' ||
              e.code == '23505' ||
              e.code == '23503' ||
              e.code == '42501') {
            await Future<void>.delayed(const Duration(milliseconds: 500));
            final retryChats = await supabase
                .from('conversations')
                .select()
                .or('user1_id.eq.$myUserId,user2_id.eq.$myUserId')
                .limit(100);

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
      Navigator.of(context).pop(); // Close popup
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
    final screenSize = MediaQuery.of(context).size;

    return Align(
      alignment: Alignment.bottomRight,
      child: Container(
        margin: const EdgeInsets.all(16),
        constraints: BoxConstraints(
          maxWidth: 400,
          maxHeight: screenSize.height * 0.7,
        ),
        decoration: BoxDecoration(
          color: colorScheme.surface,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.2),
              blurRadius: 20,
              spreadRadius: 5,
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Handle bar and header
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(
                    color: colorScheme.outline.withValues(alpha: 0.2),
                  ),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Contacts',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                    tooltip: 'Close',
                  ),
                ],
              ),
            ),

            // Contacts list
            Flexible(
              child: StreamBuilder<Set<String>>(
                stream: presenceService.onlineUsersStream ??
                    Stream<Set<String>>.value(
                      presenceService.onlineUsers,
                    ),
                initialData: presenceService.onlineUsers,
                builder: (context, onlineSnapshot) {
                  final onlineUsers = onlineSnapshot.data ?? const <String>{};
                  return StreamBuilder<List<Profile>>(
                    stream: _contactsStream,
                    builder: (context, snapshot) {
                      if (snapshot.hasError) {
                        return Padding(
                          padding: const EdgeInsets.all(24.0),
                          child: Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.error_outline_rounded,
                                  color: colorScheme.error,
                                  size: 48,
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  'Error loading contacts',
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: colorScheme.onSurface,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }

                      if (snapshot.hasData) {
                        final contacts = snapshot.data!;
                        if (contacts.isEmpty) {
                          return Padding(
                            padding: const EdgeInsets.all(24.0),
                            child: Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.people_outline_rounded,
                                    size: 48,
                                    color: colorScheme.onSurface
                                        .withValues(alpha: 0.5),
                                  ),
                                  const SizedBox(height: 16),
                                  Text(
                                    'No contacts available',
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      color: colorScheme.onSurface
                                          .withValues(alpha: 0.7),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }
                        return ListView.separated(
                          padding: const EdgeInsets.all(8),
                          shrinkWrap: true,
                          itemCount: contacts.length,
                          separatorBuilder: (context, index) =>
                              const SizedBox(height: 4),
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
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: InkWell(
                                onTap: () => _startChat(contact),
                                borderRadius: BorderRadius.circular(12),
                                child: Padding(
                                  padding: const EdgeInsets.all(10),
                                  child: Row(
                                    children: [
                                      CircleAvatar(
                                        radius: 20,
                                        backgroundColor:
                                            colorScheme.primaryContainer,
                                        backgroundImage: avatarProvider,
                                        onBackgroundImageError: avatarProvider != null
                                            ? (exception, stackTrace) {
                                                debugPrint(
                                                  'Error loading profile image for user ${contact.id}: $exception',
                                                );
                                              }
                                            : null,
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
                                                  fontSize: 14,
                                                ),
                                              )
                                            : null,
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              contact.username,
                                              style: theme.textTheme.bodyMedium
                                                  ?.copyWith(
                                                fontWeight: FontWeight.w500,
                                                color: colorScheme.onSurface,
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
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
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        );
                      } else {
                        return const Center(
                          child: Padding(
                            padding: EdgeInsets.all(24.0),
                            child: CircularProgressIndicator(),
                          ),
                        );
                      }
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}


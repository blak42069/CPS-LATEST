import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../providers/notification_controller.dart';
import '../models/app_notification.dart';
import '../models/quote_model.dart';
import '../utils/constants.dart';
import '../services/quote_service.dart';
import '../services/client_service.dart';
import '../screens/quote_detail_screen.dart';
import '../screens/client_detail_screen.dart';
import '../screens/admin_screen.dart';
import '../screens/user_requests_screen.dart';
import '../screens/items_screen.dart';
import '../screens/item_requests_screen.dart';
import '../pages/chat_page.dart';
import '../utils/helpers.dart';
import '../services/storage/storage_provider_factory.dart';
import '../utils/user_utils.dart';

/// Notification History Screen
/// Shows all notifications with filters: All, Unread, Read, Archived
class NotificationHistoryScreen extends StatefulWidget {
  const NotificationHistoryScreen({super.key, this.chatOnly = false});

  final bool chatOnly;

  @override
  State<NotificationHistoryScreen> createState() =>
      _NotificationHistoryScreenState();
}

class _NotificationHistoryScreenState extends State<NotificationHistoryScreen> {
  NotificationFilter _currentFilter = NotificationFilter.all;
  String? _selectedCategory; // null = all categories, or specific category name

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.chatOnly ? 'Chat Notifications' : 'Notifications'),
        actions: [
          PopupMenuButton<String>(
            onSelected: (value) {
              final controller = Provider.of<NotificationController>(
                context,
                listen: false,
              );
              switch (value) {
                case 'mark_all_read':
                  if (widget.chatOnly) {
                    controller.clearChatPopup();
                  } else {
                    controller.clearPopup();
                  }
                  break;
                case 'mark_all_unread':
                  // Mark all read notifications as unread
                  final readNotifications = controller.allNotifications
                      .where(
                        (n) =>
                            n.isRead &&
                            !n.isArchived &&
                            (widget.chatOnly ? n.isChat : !n.isChat),
                      )
                      .toList();
                  for (final n in readNotifications) {
                    controller.markAsUnread(n);
                  }
                  break;
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'mark_all_read',
                child: Row(
                  children: [
                    Icon(Icons.done_all, size: 20),
                    SizedBox(width: 8),
                    Text('Mark all as read'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'mark_all_unread',
                child: Row(
                  children: [
                    Icon(Icons.mark_email_unread, size: 20),
                    SizedBox(width: 8),
                    Text('Mark all as unread'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          // Category filters
          _buildCategoryFilters(context),

          // Status filter controls
          _buildFilterControls(context),

          // Notification list
          Expanded(
            child: Consumer<NotificationController>(
              builder: (context, controller, child) {
                final notifications = _getFilteredNotifications(controller);

                if (controller.isLoadingInitial) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (notifications.isEmpty) {
                  return _buildEmptyState(context);
                }

                return RefreshIndicator(
                  onRefresh: () => controller.refresh(),
                  child: ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: notifications.length,
                    separatorBuilder: (context, index) =>
                        const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final notification = notifications[index];
                      return _buildNotificationCard(
                        context,
                        notification,
                        controller,
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryFilters(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _buildCategoryChip(
              context,
              null,
              'All',
              Icons.notifications,
              Colors.grey,
            ),
            _buildCategoryChip(
              context,
              'permissions',
              'Permissions',
              Icons.security,
              Colors.blue,
            ),
            _buildCategoryChip(
              context,
              'inventory',
              'Inventory',
              Icons.inventory_2,
              Colors.orange,
            ),
            _buildCategoryChip(
              context,
              'workflow',
              'Workflow',
              Icons.work,
              Colors.green,
            ),
            _buildCategoryChip(
              context,
              'access_request',
              'Access Requests',
              Icons.person_add,
              Colors.purple,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCategoryChip(
    BuildContext context,
    String? category,
    String label,
    IconData icon,
    Color color,
  ) {
    final isSelected = _selectedCategory == category;
    return FilterChip(
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: isSelected ? Colors.white : color),
          const SizedBox(width: 4),
          Text(label),
        ],
      ),
      selected: isSelected,
      onSelected: (selected) {
        setState(() {
          _selectedCategory = selected ? category : null;
        });
      },
      selectedColor: color,
      checkmarkColor: Colors.white,
      labelStyle: TextStyle(
        color: isSelected ? Colors.white : null,
        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
      ),
    );
  }

  Widget _buildFilterControls(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: SegmentedButton<NotificationFilter>(
        segments: const [
          ButtonSegment(
            value: NotificationFilter.all,
            label: Text('All'),
            icon: Icon(Icons.list, size: 18),
          ),
          ButtonSegment(
            value: NotificationFilter.unread,
            label: Text('Unread'),
            icon: Icon(Icons.mark_email_unread, size: 18),
          ),
          ButtonSegment(
            value: NotificationFilter.read,
            label: Text('Read'),
            icon: Icon(Icons.done_all, size: 18),
          ),
          ButtonSegment(
            value: NotificationFilter.archived,
            label: Text('Archived'),
            icon: Icon(Icons.archive, size: 18),
          ),
        ],
        selected: {_currentFilter},
        onSelectionChanged: (Set<NotificationFilter> newSelection) {
          setState(() {
            _currentFilter = newSelection.first;
          });
        },
      ),
    );
  }

  List<AppNotification> _getFilteredNotifications(
    NotificationController controller,
  ) {
    List<AppNotification> notifications;

    // Apply status filter first
    switch (_currentFilter) {
      case NotificationFilter.all:
        notifications = controller.allNotifications;
        break;
      case NotificationFilter.unread:
        notifications = controller.allNotifications
            .where((n) => !n.isRead)
            .toList();
        break;
      case NotificationFilter.read:
        notifications = controller.allNotifications
            .where((n) => n.isRead && !n.isArchived)
            .toList();
        break;
      case NotificationFilter.archived:
        notifications = controller.archivedNotifications;
        break;
    }

    // Apply category filter if selected
    if (_selectedCategory != null) {
      notifications = notifications
          .where((n) => n.category == _selectedCategory)
          .toList();
    }

    notifications = widget.chatOnly
        ? notifications.where((n) => n.isChat).toList()
        : notifications.where((n) => !n.isChat).toList();

    return notifications;
  }

  Widget _buildEmptyState(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.notifications_none,
            size: 64,
            color: Theme.of(
              context,
            ).colorScheme.onSurface.withValues(alpha: 0.4),
          ),
          const SizedBox(height: 16),
          Text(
            'No notifications',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: Theme.of(
                context,
              ).colorScheme.onSurface.withValues(alpha: 0.6),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNotificationCard(
    BuildContext context,
    AppNotification notification,
    NotificationController controller,
  ) {
    final isUnread = !notification.isRead;
    final isArchived = notification.isArchived;

    return Card(
      elevation: isUnread ? 4 : 1,
      margin: const EdgeInsets.symmetric(horizontal: 0, vertical: 4),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      color: isUnread
          ? AppConstants.primaryColor.withValues(alpha: 0.18)
          : null,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: isUnread
              ? Border(
                  left: BorderSide(color: AppConstants.primaryColor, width: 5),
                )
              : null,
        ),
        child: ListTile(
          contentPadding: const EdgeInsets.all(16),
          leading: _buildCategoryIcon(notification),
          title: Row(
            children: [
              Expanded(
                child: Text(
                  notification.title,
                  style: TextStyle(
                    fontWeight: isUnread ? FontWeight.bold : FontWeight.normal,
                    fontSize: isUnread ? 16 : 15,
                    color: isUnread ? AppConstants.primaryColor : null,
                  ),
                ),
              ),
              if (isUnread)
                Container(
                  width: 12,
                  height: 12,
                  margin: const EdgeInsets.only(left: 8),
                  decoration: BoxDecoration(
                    color: AppConstants.primaryColor,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: AppConstants.primaryColor.withValues(alpha: 0.5),
                        blurRadius: 4,
                        spreadRadius: 1,
                      ),
                    ],
                  ),
                ),
              if (isArchived)
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: Icon(
                    Icons.archive,
                    size: 16,
                    color: Theme.of(
                      context,
                    ).colorScheme.onSurface.withValues(alpha: 0.6),
                  ),
                ),
            ],
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 4),
              Text(notification.body),
              const SizedBox(height: 8),
              // Show additional details for workflow notifications
              if (notification.isWorkflow) ...[
                _buildWorkflowDetails(context, notification),
                const SizedBox(height: 8),
              ],
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  if (notification.category != null)
                    Chip(
                      label: Text(notification.category!),
                      labelStyle: const TextStyle(fontSize: 11),
                      padding: EdgeInsets.zero,
                      visualDensity: VisualDensity.compact,
                    ),
                  if (notification.severity != null)
                    Chip(
                      label: Text(notification.severity!),
                      labelStyle: const TextStyle(fontSize: 11),
                      padding: EdgeInsets.zero,
                      visualDensity: VisualDensity.compact,
                      backgroundColor: _getSeverityColor(
                        notification.severity!,
                      ).withValues(alpha: 0.2),
                    ),
                  Text(
                    _formatTimestamp(notification.createdAt),
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: Theme.of(
                        context,
                      ).colorScheme.onSurface.withValues(alpha: 0.6),
                    ),
                  ),
                ],
              ),
              // Action buttons for chat notifications
              if (notification.isChat) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () =>
                            _handleChatButtonTap(context, notification),
                        icon: const Icon(Icons.chat, size: 18),
                        label: const Text('Chat'),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () =>
                            _handleInfoButtonTap(context, notification),
                        icon: const Icon(Icons.info_outline, size: 18),
                        label: const Text('Info'),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
          trailing: PopupMenuButton<String>(
            onSelected: (value) =>
                _handleAction(context, value, notification, controller),
            itemBuilder: (context) => [
              if (isUnread)
                const PopupMenuItem(
                  value: 'read',
                  child: Row(
                    children: [
                      Icon(Icons.check, size: 20),
                      SizedBox(width: 8),
                      Text('Mark as read'),
                    ],
                  ),
                ),
              if (!isUnread)
                const PopupMenuItem(
                  value: 'unread',
                  child: Row(
                    children: [
                      Icon(Icons.mark_email_unread, size: 20),
                      SizedBox(width: 8),
                      Text('Mark as unread'),
                    ],
                  ),
                ),
              if (!isArchived)
                const PopupMenuItem(
                  value: 'archive',
                  child: Row(
                    children: [
                      Icon(Icons.archive, size: 20),
                      SizedBox(width: 8),
                      Text('Archive'),
                    ],
                  ),
                ),
              if (isArchived)
                const PopupMenuItem(
                  value: 'unarchive',
                  child: Row(
                    children: [
                      Icon(Icons.unarchive, size: 20),
                      SizedBox(width: 8),
                      Text('Unarchive'),
                    ],
                  ),
                ),
              if (notification.muted)
                const PopupMenuItem(
                  value: 'unmute',
                  child: Row(
                    children: [
                      Icon(Icons.volume_up, size: 20),
                      SizedBox(width: 8),
                      Text('Unmute'),
                    ],
                  ),
                ),
              if (!notification.muted)
                const PopupMenuItem(
                  value: 'mute',
                  child: Row(
                    children: [
                      Icon(Icons.volume_off, size: 20),
                      SizedBox(width: 8),
                      Text('Mute'),
                    ],
                  ),
                ),
            ],
          ),
          onTap: () async {
            // Mark as read if unread
            if (isUnread) {
              controller.markAsRead(notification);
            }

            // Navigate based on notification category and meta
            await _handleNotificationTap(notification);
          },
        ),
      ),
    );
  }

  Widget _buildCategoryIcon(AppNotification notification) {
    IconData icon;
    Color color;

    // Use M3 Expressive patterns for categories
    switch (notification.category) {
      case 'permissions':
        icon = Icons.security;
        color = Colors.blue;
        break;
      case 'inventory':
        icon = Icons.inventory_2;
        color = Colors.orange;
        break;
      case 'workflow':
        icon = Icons.work;
        color = Colors.green;
        break;
      case 'access_request':
        icon = Icons.person_add;
        color = Colors.purple;
        break;
      case 'alarm':
        icon = Icons.warning;
        color = Colors.red;
        break;
      case 'system':
        icon = Icons.settings;
        color = Colors.blue;
        break;
      case 'invoice':
        icon = Icons.receipt;
        color = Colors.green;
        break;
      case 'report':
        icon = Icons.description;
        color = Colors.orange;
        break;
      default:
        icon = Icons.notifications;
        color = AppConstants.accentColor;
    }

    // Override with severity if critical/warning
    if (notification.severity == 'critical') {
      color = Colors.red;
      icon = Icons.error;
    } else if (notification.severity == 'warning') {
      color = Colors.orange;
      icon = Icons.warning;
    }

    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.2),
        shape: BoxShape.circle,
      ),
      child: Icon(icon, color: color, size: 24),
    );
  }

  Color _getSeverityColor(String severity) {
    switch (severity) {
      case 'critical':
        return Colors.red;
      case 'warning':
        return Colors.orange;
      case 'info':
        return Colors.blue;
      default:
        return Colors.grey;
    }
  }

  void _handleAction(
    BuildContext context,
    String action,
    AppNotification notification,
    NotificationController controller,
  ) {
    switch (action) {
      case 'read':
        controller.markAsRead(notification);
        break;
      case 'unread':
        controller.markAsUnread(notification);
        break;
      case 'archive':
        controller.archive(notification);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Notification archived')));
        break;
      case 'unarchive':
        controller.unarchive(notification);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Notification unarchived')),
        );
        break;
      case 'mute':
        controller.setMuted(notification, true);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Notification muted')));
        break;
      case 'unmute':
        controller.setMuted(notification, false);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Notification unmuted')));
        break;
    }
  }

  String _formatTimestamp(DateTime dateTime) {
    return Helpers.formatRelativeTimestamp(dateTime);
  }

  /// Handle navigation when notification is tapped
  Future<void> _handleNotificationTap(AppNotification notification) async {
    if (!mounted) return;

    try {
      // Workflow notifications - navigate to related entity
      if (notification.isWorkflow) {
        // Priority 1: Quote-related workflow events (check quote_id first)
        if (notification.meta.containsKey('quote_id')) {
          final quoteId = notification.meta['quote_id'] as String?;
          if (quoteId != null) {
            if (!mounted) return;
            final quoteService = Provider.of<QuoteService>(
              context,
              listen: false,
            );
            final quote = await quoteService.getQuoteById(quoteId);
            if (!mounted) return;
            if (quote == null) return;
            Navigator.push<void>(
              context,
              MaterialPageRoute<void>(
                builder: (context) => QuoteDetailScreen(quote: quote),
              ),
            );
            return;
          }
        }

        // Priority 2: Invoice-related workflow events
        if (notification.meta.containsKey('invoice_id')) {
          final invoiceId = notification.meta['invoice_id'] as String?;
          if (invoiceId != null) {
            if (!mounted) return;
            final quoteService = Provider.of<QuoteService>(
              context,
              listen: false,
            );
            final invoice = await quoteService.getQuoteById(invoiceId);
            if (!mounted) return;
            if (invoice == null) return;
            Navigator.push<void>(
              context,
              MaterialPageRoute<void>(
                builder: (context) => QuoteDetailScreen(quote: invoice),
              ),
            );
            return;
          }
        }

        // Priority 3: Try to find quote by quote_number if quote_id not available
        if (notification.meta.containsKey('quote_number')) {
          final quoteNumber = notification.meta['quote_number'] as String?;
          if (quoteNumber != null) {
            if (!mounted) return;
            final quoteService = Provider.of<QuoteService>(
              context,
              listen: false,
            );
            final quote = await quoteService.getQuoteByDocNumber(quoteNumber);
            if (!mounted) return;
            if (quote == null) return;
            Navigator.push<void>(
              context,
              MaterialPageRoute<void>(
                builder: (context) => QuoteDetailScreen(quote: quote),
              ),
            );
            return;
          }
        }

        // Priority 4: Try to find invoice by invoice_number if invoice_id not available
        if (notification.meta.containsKey('invoice_number')) {
          final invoiceNumber = notification.meta['invoice_number'] as String?;
          if (invoiceNumber != null) {
            if (!mounted) return;
            final quoteService = Provider.of<QuoteService>(
              context,
              listen: false,
            );
            final invoice = await quoteService.getQuoteByDocNumber(
              invoiceNumber,
            );
            if (!mounted) return;
            if (invoice == null) return;
            Navigator.push<void>(
              context,
              MaterialPageRoute<void>(
                builder: (context) => QuoteDetailScreen(quote: invoice),
              ),
            );
            return;
          }
        }

        // Priority 5: Client-related workflow events (only if no quote/invoice found)
        if (notification.meta.containsKey('client_id')) {
          final clientId = notification.meta['client_id'] as String?;
          if (clientId != null) {
            if (!mounted) return;
            final clientService = Provider.of<ClientService>(
              context,
              listen: false,
            );
            final client = await clientService.getClientById(clientId);
            if (!mounted) return;
            if (client == null) return;
            Navigator.push<void>(
              context,
              MaterialPageRoute<void>(
                builder: (context) => ClientDetailScreen(client: client),
              ),
            );
            return;
          }
        }
      }

      // Inventory notifications - navigate to item detail
      if (notification.isInventory) {
        if (notification.meta.containsKey('item_id')) {
          final itemId = notification.meta['item_id'] as String?;
          if (itemId != null) {
            if (!mounted) return;
            // Navigate to items screen and highlight the item
            Navigator.push<void>(
              context,
              MaterialPageRoute<void>(
                builder: (context) => const ItemsScreen(),
              ),
            );
            // Note: ItemDetailScreen would need itemId parameter - adjust based on your implementation
            return;
          }
        }
      }

      // Access request notifications - navigate to user requests screen
      if (notification.isAccessRequest) {
        if (!mounted) return;
        Navigator.push<void>(
          context,
          MaterialPageRoute<void>(
            builder: (context) => const UserRequestsScreen(),
          ),
        );
        return;
      }

      // Item request notifications - navigate to item requests screen
      // Check if this notification is for an item request
      // Old notification system uses type='item_request', new system would use category='inventory' with kind
      if (notification.meta.containsKey('item_request_id') ||
          (notification.category == 'inventory' && 
           notification.kind != null && 
           notification.kind!.contains('ITEM_REQUEST'))) {
        if (!mounted) return;
        Navigator.push<void>(
          context,
          MaterialPageRoute<void>(
            builder: (context) => const ItemRequestsScreen(),
          ),
        );
        return;
      }

      // Permissions notifications - navigate to admin screen (users tab)
      if (notification.isPermissionsChange) {
        if (!mounted) return;
        Navigator.push<void>(
          context,
          MaterialPageRoute<void>(builder: (context) => const AdminScreen()),
        );
        return;
      }

      // Chat notifications - navigate to chat detail screen
      if (notification.isChat && notification.meta.containsKey('sender_id')) {
        final senderId = notification.meta['sender_id'] as String?;
        if (senderId != null) {
          try {
            // Mark all chat notifications from this sender as read
            final controller = Provider.of<NotificationController>(
              context,
              listen: false,
            );
            await controller.markAllChatNotificationsFromSenderAsRead(senderId);

            if (!mounted) return;
            final supabase = Supabase.instance.client;

            // Get user data from Supabase
            final response = await supabase
                .from('users')
                .select()
                .eq('id', senderId)
                .single();

            if (!mounted) return;

            // Get username from user data
            final username =
                response['first_name'] != null && response['last_name'] != null
                ? '${response['first_name']} ${response['last_name']}'
                : (response['email'] as String? ?? 'User');

            // Find or create conversation
            final authId = supabase.auth.currentUser!.id;
            final myUserId = await resolveUsersIdFromAuthId(supabase, authId);
            if (myUserId == null) {
              if (!mounted) return;
              Helpers.showErrorSnackbar(
                context,
                'Unable to open chat. User record not found.',
              );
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

            // Navigate to chat page
            if (!mounted) return;
            Navigator.push<void>(
              context,
              ChatPage.route(
                chatId: chatId,
                otherUserId: senderId,
                otherUsername: username,
              ),
            );
            return;
          } catch (e) {
            if (!mounted) return;
            Helpers.showErrorSnackbar(
              context,
              'Error opening chat: ${e.toString()}',
            );
          }
        }
      }
    } catch (e) {
      if (!mounted) return;
      Helpers.showErrorSnackbar(context, 'Error navigating: ${e.toString()}');
    }
  }

  /// Handle chat button tap for chat notifications
  Future<void> _handleChatButtonTap(
    BuildContext context,
    AppNotification notification,
  ) async {
    if (!mounted) return;

    // Mark as read if unread
    final controller = Provider.of<NotificationController>(
      context,
      listen: false,
    );
    if (!notification.isRead) {
      controller.markAsRead(notification);
    }

    // Navigate to chat
    await _handleNotificationTap(notification);
  }

  /// Handle info button tap for chat notifications
  void _handleInfoButtonTap(
    BuildContext context,
    AppNotification notification,
  ) {
    if (!mounted) return;

    // Show notification details in a dialog
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Notification Details'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Title: ${notification.title}'),
            const SizedBox(height: 8),
            Text('Body: ${notification.body}'),
            const SizedBox(height: 8),
            Text('Category: ${notification.category ?? 'N/A'}'),
            const SizedBox(height: 8),
            Text('Created: ${_formatTimestamp(notification.createdAt)}'),
            if (notification.meta.isNotEmpty) ...[
              const SizedBox(height: 8),
              const Text('Metadata:'),
              const SizedBox(height: 4),
              Text(
                notification.meta.toString(),
                style: const TextStyle(fontSize: 12),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  /// Build additional details for workflow notifications
  Widget _buildWorkflowDetails(
    BuildContext context,
    AppNotification notification,
  ) {
    // For quote-related notifications, show additional details
    if (notification.meta.containsKey('quote_id') ||
        notification.meta.containsKey('quote_number')) {
      return FutureBuilder<Map<String, dynamic>?>(
        future: _fetchQuoteDetails(notification),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const SizedBox(
              height: 20,
              child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
            );
          }

          final details = snapshot.data;
          if (details == null) return const SizedBox.shrink();

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  if (details['total'] != null)
                    _buildDetailChip(
                      context,
                      Icons.payments,
                      'R ${(details['total'] as num).toStringAsFixed(2)}',
                      AppConstants.primaryColor,
                    ),
                  if (details['item_count'] != null)
                    _buildDetailChip(
                      context,
                      Icons.shopping_cart,
                      '${details['item_count']} ${(details['item_count'] as int) == 1 ? 'item' : 'items'}',
                      Colors.blue,
                    ),
                  if (details['document_type'] != null)
                    _buildDetailChip(
                      context,
                      Icons.description,
                      details['document_type'] as String,
                      Colors.green,
                    ),
                  if (details['quote_date'] != null)
                    _buildDetailChip(
                      context,
                      Icons.calendar_today,
                      DateFormat(
                        'MMM dd, yyyy',
                      ).format(details['quote_date'] as DateTime),
                      Colors.orange,
                    ),
                ],
              ),
              if (details['client_contact'] != null &&
                  (details['client_contact'] as String).isNotEmpty) ...[
                const SizedBox(height: 6),
                Row(
                  children: [
                    Icon(
                      Icons.person,
                      size: 14,
                      color: Theme.of(
                        context,
                      ).colorScheme.onSurface.withValues(alpha: 0.7),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        details['client_contact'] as String,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: Theme.of(
                            context,
                          ).colorScheme.onSurface.withValues(alpha: 0.7),
                          fontSize: 11,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          );
        },
      );
    }

    // For client-related notifications, show client details
    if (notification.meta.containsKey('client_id') ||
        notification.meta.containsKey('client_name')) {
      return FutureBuilder<Map<String, dynamic>?>(
        future: _fetchClientDetails(notification),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const SizedBox.shrink();
          }

          final details = snapshot.data;
          if (details == null) return const SizedBox.shrink();

          return Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              if (details['location'] != null &&
                  (details['location'] as String).isNotEmpty)
                _buildDetailChip(
                  context,
                  Icons.location_on,
                  details['location'] as String,
                  Colors.blue,
                ),
              if (details['contact'] != null &&
                  (details['contact'] as String).isNotEmpty)
                _buildDetailChip(
                  context,
                  Icons.phone,
                  details['contact'] as String,
                  Colors.green,
                ),
            ],
          );
        },
      );
    }

    return const SizedBox.shrink();
  }

  /// Fetch quote details for display in notification
  Future<Map<String, dynamic>?> _fetchQuoteDetails(
    AppNotification notification,
  ) async {
    try {
      // First, try to use metadata if available (from edge function)
      final meta = notification.meta;
      if (meta.containsKey('quote_total') || meta.containsKey('item_count')) {
        final total = (meta['quote_total'] as num?)?.toDouble();
        final itemCount = meta['item_count'] as int?;
        final documentType = meta['document_type'] as String? ?? 'Quote';
        final clientContact = meta['client_contact'] as String?;

        DateTime? quoteDate;
        if (meta['quote_date'] != null) {
          quoteDate = DateTime.tryParse(meta['quote_date'] as String);
        }

        return {
          'total': total,
          'item_count': itemCount,
          'document_type': documentType,
          'quote_date': quoteDate,
          'client_contact': clientContact,
        };
      }

      // Fallback: fetch from storage if metadata not available
      final quoteId = meta['quote_id'] as String?;
      final quoteNumber = meta['quote_number'] as String?;
      final invoiceId = meta['invoice_id'] as String?;
      final invoiceNumber = meta['invoice_number'] as String?;

      // Try to find the document by ID or number
      String? documentId;
      String? documentNumber;

      if (quoteId != null) {
        documentId = quoteId;
      } else if (invoiceId != null) {
        documentId = invoiceId;
      } else if (quoteNumber != null) {
        documentNumber = quoteNumber;
      } else if (invoiceNumber != null) {
        documentNumber = invoiceNumber;
      }

      if (documentId == null && documentNumber == null) return null;

      // Try to fetch using QuoteService which properly loads items from quote_items table
      QuoteModel? quote;
      try {
        final quoteService = QuoteService();
        if (documentId != null) {
          quote = await quoteService.getQuoteById(documentId);
        } else if (documentNumber != null) {
          quote = await quoteService.getQuoteByDocNumber(documentNumber);
        }
      } catch (e) {
        // If QuoteService fails, fall back to direct storage access
      }

      // If QuoteService worked, use the quote model
      if (quote != null) {
        final itemCount = quote.items.length;
        final total = quote.total;
        final documentType = quote.documentType;
        final quoteDate = quote.date;

        // Extract client contact info
        String? clientContact;
        final contactFirstName = quote.clientContactFirstName;
        final contactLastName = quote.clientContactLastName;
        final contactPhone = quote.clientContactPhone;
        final contactEmail = quote.clientContactEmail;

        if (contactFirstName.isNotEmpty || contactLastName.isNotEmpty) {
          final name = '$contactFirstName $contactLastName'.trim();
          if (contactPhone.isNotEmpty) {
            clientContact = '$name • $contactPhone';
          } else if (contactEmail.isNotEmpty) {
            clientContact = '$name • $contactEmail';
          } else {
            clientContact = name;
          }
        } else if (contactPhone.isNotEmpty) {
          clientContact = contactPhone;
        } else if (contactEmail.isNotEmpty) {
          clientContact = contactEmail;
        }

        return {
          'total': total,
          'item_count': itemCount,
          'document_type': documentType,
          'quote_date': quoteDate,
          'client_contact': clientContact,
        };
      }

      // Fallback: try direct storage access if QuoteService didn't work
      final factory = StorageProviderFactory();
      final storageProvider = await factory.getCurrentProvider();
      await storageProvider.initialize();

      Map<String, dynamic>? quoteData;

      if (documentId != null) {
        quoteData = await storageProvider.selectSingle(
          'quotes',
          equalTo: {'id': documentId},
        );
      } else if (documentNumber != null) {
        quoteData = await storageProvider.selectSingle(
          'quotes',
          equalTo: {'doc_number': documentNumber},
        );
      }

      if (quoteData == null) return null;

      // Try to get items from quote_items table
      int itemCount = 0;
      List<Map<String, dynamic>> items = [];
      try {
        items = await storageProvider.select(
          'quote_items',
          equalTo: {'quote_id': quoteData['id']},
        );
        itemCount = items.length;
      } catch (e) {
        // If quote_items table doesn't exist or query fails, try items field
        final itemsRaw = quoteData['items'];
        if (itemsRaw != null) {
          if (itemsRaw is List) {
            itemCount = itemsRaw.length;
          } else if (itemsRaw is String) {
            try {
              final parsed = jsonDecode(itemsRaw) as List;
              itemCount = parsed.length;
            } catch (e) {
              itemCount = 0;
            }
          }
        }
      }

      // Extract total - prefer total field, then calculate from subtotal or items
      double total = 0.0;
      if (quoteData['total'] != null) {
        total = (quoteData['total'] as num).toDouble();
      } else if (quoteData['sub_total'] != null) {
        final subtotal = (quoteData['sub_total'] as num).toDouble();
        final discount = (quoteData['discount'] as num?)?.toDouble() ?? 0.0;
        final vat = (subtotal - discount) * AppConstants.vatRate;
        total = subtotal - discount + vat;
      } else if (items.isNotEmpty) {
        // Calculate from items if neither total nor subtotal available
        total = items.fold<double>(0.0, (sum, item) {
          final itemTotal =
              (item['total'] as num?)?.toDouble() ??
              (item['item_total'] as num?)?.toDouble() ??
              (item['line_total'] as num?)?.toDouble() ??
              0.0;
          return sum + itemTotal;
        });
        final discount = (quoteData['discount'] as num?)?.toDouble() ?? 0.0;
        final vat = (total - discount) * AppConstants.vatRate;
        total = total - discount + vat;
      }

      // Round to 2 decimal places
      total = Helpers.roundCurrency(total);

      // Extract document type
      final documentType = quoteData['document_type'] as String? ?? 'Quote';

      // Extract date
      DateTime? quoteDate;
      if (quoteData['date'] != null) {
        if (quoteData['date'] is int) {
          quoteDate = DateTime.fromMillisecondsSinceEpoch(
            quoteData['date'] as int,
          );
        } else if (quoteData['date'] is String) {
          quoteDate = DateTime.tryParse(quoteData['date'] as String);
        }
      }

      // Extract client contact info
      String? clientContact;
      final contactFirstName =
          quoteData['client_contact_first_name'] as String? ?? '';
      final contactLastName =
          quoteData['client_contact_last_name'] as String? ?? '';
      final contactPhone = quoteData['client_contact_phone'] as String? ?? '';
      final contactEmail = quoteData['client_contact_email'] as String? ?? '';

      if (contactFirstName.isNotEmpty || contactLastName.isNotEmpty) {
        final name = '$contactFirstName $contactLastName'.trim();
        if (contactPhone.isNotEmpty) {
          clientContact = '$name • $contactPhone';
        } else if (contactEmail.isNotEmpty) {
          clientContact = '$name • $contactEmail';
        } else {
          clientContact = name;
        }
      } else if (contactPhone.isNotEmpty) {
        clientContact = contactPhone;
      } else if (contactEmail.isNotEmpty) {
        clientContact = contactEmail;
      }

      return {
        'total': total,
        'item_count': itemCount,
        'document_type': documentType,
        'quote_date': quoteDate,
        'client_contact': clientContact,
      };
    } catch (e) {
      // Silently fail - don't show details if fetch fails
      return null;
    }
  }

  /// Fetch client details for display in notification
  Future<Map<String, dynamic>?> _fetchClientDetails(
    AppNotification notification,
  ) async {
    try {
      final clientId = notification.meta['client_id'] as String?;
      if (clientId == null) return null;

      final factory = StorageProviderFactory();
      final storageProvider = await factory.getCurrentProvider();
      await storageProvider.initialize();

      final clientData = await storageProvider.selectSingle(
        'clients',
        equalTo: {'id': clientId},
      );

      if (clientData == null) return null;

      final location = clientData['location'] as String? ?? '';
      final phone = clientData['phone'] as String? ?? '';
      final email = clientData['email'] as String? ?? '';

      String? contact;
      if (phone.isNotEmpty) {
        contact = phone;
      } else if (email.isNotEmpty) {
        contact = email;
      }

      return {'location': location, 'contact': contact};
    } catch (e) {
      return null;
    }
  }

  /// Build a detail chip widget
  Widget _buildDetailChip(
    BuildContext context,
    IconData icon,
    String label,
    Color color,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3), width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              color: color,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../providers/notification_controller.dart';
import '../services/storage/storage_provider_factory.dart';
import '../models/app_notification.dart';
import '../models/quote_model.dart';
import '../utils/constants.dart';
import '../screens/notification_history_screen.dart';
import '../services/quote_service.dart';
import '../services/client_service.dart';
import '../screens/quote_detail_screen.dart';
import '../screens/client_detail_screen.dart';
import '../screens/admin_screen.dart';
import '../screens/user_requests_screen.dart';
import '../screens/items_screen.dart';
import '../pages/chat_page.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../utils/helpers.dart';
import '../utils/user_utils.dart';

/// Material 3 bottom sheet popup for notifications
/// Shows unread, unarchived, not muted, not snoozed notifications
class NotificationBellPopup extends StatelessWidget {
  const NotificationBellPopup({super.key, this.chatOnly = false});

  final bool chatOnly;

  @override
  Widget build(BuildContext context) {
    return Consumer<NotificationController>(
      builder: (context, controller, child) {
        final popupNotifications = chatOnly
            ? controller.popupChatNotifications
            : controller.popupNotifications;

        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.7,
          ),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Handle bar
              Container(
                margin: const EdgeInsets.only(top: 12),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Theme.of(
                    context,
                  ).colorScheme.onSurface.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),

              // Header
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      chatOnly ? 'Chat' : 'Notifications',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (popupNotifications.isNotEmpty)
                      TextButton(
                        onPressed: () => chatOnly
                            ? controller.clearChatPopup()
                            : controller.clearPopup(),
                        child: const Text('Clear'),
                      ),
                  ],
                ),
              ),

              // Notifications list (grouped by category)
              Flexible(
                child: popupNotifications.isEmpty
                    ? _buildEmptyState(context)
                    : _buildGroupedNotifications(
                        context,
                        popupNotifications,
                        controller,
                      ),
              ),

              // Footer
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(
                      color: Theme.of(
                        context,
                      ).colorScheme.outline.withValues(alpha: 0.2),
                    ),
                  ),
                ),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () {
                      Navigator.pop(context);
                      Navigator.push<void>(
                        context,
                        MaterialPageRoute<void>(
                          builder: (context) =>
                              NotificationHistoryScreen(chatOnly: chatOnly),
                        ),
                      );
                    },
                    child: Text(
                      chatOnly
                          ? 'View All Chat Notifications'
                          : 'View All Notifications',
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(48.0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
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
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
              color: Theme.of(
                context,
              ).colorScheme.onSurface.withValues(alpha: 0.6),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNotificationTile(
    BuildContext context,
    AppNotification notification,
    NotificationController controller,
  ) {
    final isUnread = !notification.isRead;

    return Card(
      elevation: isUnread ? 3 : 0,
      margin: EdgeInsets.zero,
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
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 8,
          ),
          leading: _buildCategoryIcon(notification),
          title: Row(
            children: [
              Expanded(
                child: Text(
                  notification.title,
                  style: TextStyle(
                    fontWeight: isUnread ? FontWeight.bold : FontWeight.normal,
                    fontSize: isUnread ? 15 : 14,
                    color: isUnread ? AppConstants.primaryColor : null,
                  ),
                ),
              ),
              if (isUnread)
                Container(
                  width: 12,
                  height: 12,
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
            ],
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 4),
              Text(notification.body),
              const SizedBox(height: 4),
              // Show additional details for workflow notifications
              if (notification.isWorkflow) ...[
                _buildWorkflowDetails(context, notification),
                const SizedBox(height: 4),
              ],
              Text(
                _formatTimestamp(notification.createdAt),
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: Theme.of(
                    context,
                  ).colorScheme.onSurface.withValues(alpha: 0.6),
                ),
              ),
              // Action buttons for chat notifications
              if (notification.isChat) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          if (!context.mounted) return;

                          // Get root navigator before closing popup to ensure navigation works
                          final rootNavigator = Navigator.of(
                            context,
                            rootNavigator: true,
                          );

                          if (!context.mounted) return;
                          Navigator.pop(context);

                          // Wait a frame to ensure popup is closed, then navigate
                          await Future<void>.delayed(
                            const Duration(milliseconds: 100),
                          );

                          // Navigate FIRST - only mark as read after successful navigation
                          final navigationSuccess =
                              await _handleNotificationTapWithNavigator(
                                rootNavigator,
                                notification,
                              );

                          // Only mark as read AFTER successful navigation
                          if (navigationSuccess &&
                              notification.isChat &&
                              notification.meta.containsKey('sender_id')) {
                            final senderId =
                                notification.meta['sender_id'] as String?;
                            if (senderId != null) {
                              await controller
                                  .markAllChatNotificationsFromSenderAsRead(
                                    senderId,
                                  );
                            }
                          }
                        },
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
                        onPressed: () {
                          _showNotificationInfo(context, notification);
                        },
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
              const PopupMenuItem(
                value: 'snooze',
                child: Row(
                  children: [
                    Icon(Icons.snooze, size: 20),
                    SizedBox(width: 8),
                    Text('Snooze (4h)'),
                  ],
                ),
              ),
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
            ],
          ),
          onTap: () async {
            if (!context.mounted) return;

            // Get root navigator before closing popup to ensure navigation works
            final rootNavigator = Navigator.of(context, rootNavigator: true);

            if (!context.mounted) return;

            // Close popup first
            Navigator.pop(context);

            // Wait a frame to ensure popup is closed, then navigate
            await Future<void>.delayed(const Duration(milliseconds: 100));

            // Navigate FIRST - only mark as read after successful navigation
            final navigationSuccess = await _handleNotificationTapWithNavigator(
              rootNavigator,
              notification,
            );

            // Only mark as read AFTER successful navigation
            if (navigationSuccess) {
              if (notification.isChat &&
                  notification.meta.containsKey('sender_id')) {
                final senderId = notification.meta['sender_id'] as String?;
                if (senderId != null) {
                  await controller.markAllChatNotificationsFromSenderAsRead(
                    senderId,
                  );
                }
              } else if (isUnread) {
                // For other notifications, just mark this one as read
                controller.markAsRead(notification);
              }
            }
          },
        ),
      ),
    );
  }

  Widget _buildGroupedNotifications(
    BuildContext context,
    List<AppNotification> notifications,
    NotificationController controller,
  ) {
    // Group notifications by category
    final Map<String?, List<AppNotification>> grouped = {};
    for (final notification in notifications) {
      final category = notification.category ?? 'other';
      grouped.putIfAbsent(category, () => []).add(notification);
    }

    // Sort categories: permissions, inventory, workflow, access_request, other
    final categoryOrder = [
      'permissions',
      'inventory',
      'workflow',
      'access_request',
      'other',
    ];
    final sortedCategories = grouped.keys.toList()
      ..sort((a, b) {
        final aIndex = categoryOrder.indexOf(a ?? 'other');
        final bIndex = categoryOrder.indexOf(b ?? 'other');
        if (aIndex == -1 && bIndex == -1) return (a ?? '').compareTo(b ?? '');
        if (aIndex == -1) return 1;
        if (bIndex == -1) return -1;
        return aIndex.compareTo(bIndex);
      });

    return ListView.builder(
      shrinkWrap: true,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      itemCount: sortedCategories.length,
      itemBuilder: (context, categoryIndex) {
        final category = sortedCategories[categoryIndex];
        final categoryNotifications = grouped[category]!;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Category header
            if (sortedCategories.length > 1)
              Padding(
                padding: const EdgeInsets.only(top: 16, bottom: 8),
                child: Row(
                  children: [
                    Icon(
                      _getCategoryIcon(category),
                      size: 16,
                      color: _getCategoryColor(category),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _getCategoryLabel(category),
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: _getCategoryColor(category),
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: _getCategoryColor(
                          category,
                        ).withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '${categoryNotifications.length}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: _getCategoryColor(category),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

            // Notifications in this category
            ...categoryNotifications.map(
              (notification) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _buildNotificationTile(
                  context,
                  notification,
                  controller,
                ),
              ),
            ),

            // Divider between categories (except last)
            if (categoryIndex < sortedCategories.length - 1)
              const Divider(height: 24),
          ],
        );
      },
    );
  }

  IconData _getCategoryIcon(String? category) {
    switch (category) {
      case 'permissions':
        return Icons.security;
      case 'inventory':
        return Icons.inventory_2;
      case 'workflow':
        return Icons.work;
      case 'access_request':
        return Icons.person_add;
      default:
        return Icons.notifications;
    }
  }

  Color _getCategoryColor(String? category) {
    switch (category) {
      case 'permissions':
        return Colors.blue;
      case 'inventory':
        return Colors.orange;
      case 'workflow':
        return Colors.green;
      case 'access_request':
        return Colors.purple;
      default:
        return AppConstants.accentColor;
    }
  }

  String _getCategoryLabel(String? category) {
    switch (category) {
      case 'permissions':
        return 'Permissions';
      case 'inventory':
        return 'Inventory';
      case 'workflow':
        return 'Workflow';
      case 'access_request':
        return 'Access Requests';
      default:
        return 'Other';
    }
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

    if (notification.severity == 'critical') {
      color = Colors.red;
      icon = Icons.error;
    } else if (notification.severity == 'warning') {
      color = Colors.orange;
      icon = Icons.warning;
    }

    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.2),
        shape: BoxShape.circle,
      ),
      child: Icon(icon, color: color, size: 20),
    );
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
      case 'snooze':
        controller.snooze(notification, const Duration(hours: 4));
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Notification snoozed for 4 hours')),
        );
        break;
      case 'mute':
        controller.setMuted(notification, true);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Notification muted')));
        break;
      case 'archive':
        controller.archive(notification);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Notification archived')));
        break;
    }
  }

  String _formatTimestamp(DateTime dateTime) {
    return Helpers.formatRelativeTimestamp(dateTime);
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
            return const SizedBox.shrink();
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
                  // Always show total and item count, even if 0
                  _buildDetailChip(
                    context,
                    Icons.payments,
                    'R ${((details['total'] as num?) ?? 0.0).toStringAsFixed(2)}',
                    AppConstants.primaryColor,
                  ),
                  _buildDetailChip(
                    context,
                    Icons.shopping_cart,
                    '${details['item_count'] ?? 0} ${((details['item_count'] as int?) ?? 0) == 1 ? 'item' : 'items'}',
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
                const SizedBox(height: 4),
                Text(
                  'Contact: ${details['client_contact']}',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: Theme.of(
                      context,
                    ).colorScheme.onSurface.withValues(alpha: 0.7),
                    fontSize: 11,
                  ),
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
      // But only if values are actually present and not null
      final meta = notification.meta;
      final metaTotal = meta['quote_total'];
      final metaItemCount = meta['item_count'];

      // Use metadata only if both values are present and valid
      if (metaTotal != null && metaItemCount != null) {
        final total = (metaTotal as num?)?.toDouble();
        final itemCount = metaItemCount as int?;

        // Only use metadata if we have valid values
        if (total != null && itemCount != null) {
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

      if (quoteData == null) {
        // Document not found in storage - return null to hide chips
        return null;
      }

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
        // Use the total field directly (even if it's 0)
        total = (quoteData['total'] as num).toDouble();
      } else if (quoteData['sub_total'] != null) {
        // Calculate from subtotal if total not available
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

  /// Handle navigation when notification is tapped using a Navigator
  /// This method is used when we need to navigate after closing a popup
  /// Returns true if navigation was successful, false otherwise
  Future<bool> _handleNotificationTapWithNavigator(
    NavigatorState navigator,
    AppNotification notification,
  ) async {
    // Use the navigator's context to handle navigation
    // This ensures we have access to Providers and can navigate properly
    final context = navigator.context;
    if (!context.mounted) return false;

    // For chat notifications, we need special handling with root navigator
    if (notification.isChat && notification.meta.containsKey('sender_id')) {
      final senderId = notification.meta['sender_id'] as String?;
      if (senderId != null) {
        try {
          // Use storage provider (works offline)
          final factory = StorageProviderFactory();
          final storageProvider = await factory.getCurrentProvider();
          await storageProvider.initialize();

          // Get user data from storage (works offline with local storage)
          final response = await storageProvider.selectSingle(
            'users',
            equalTo: {'id': senderId},
          );

          if (response == null) {
            if (context.mounted) {
              Helpers.showErrorSnackbar(
                context,
                'User not found. Please check your connection.',
              );
            }
            return false;
          }

          if (!context.mounted) return false;

          // Get username from user data
          final username =
              response['first_name'] != null && response['last_name'] != null
              ? '${response['first_name']} ${response['last_name']}'
              : (response['email'] as String? ?? 'User');

          // Find or create conversation
          final supabase = Supabase.instance.client;
          final authId = supabase.auth.currentUser!.id;
          final myUserId = await resolveUsersIdFromAuthId(supabase, authId);
          if (myUserId == null) {
            if (context.mounted) {
              Helpers.showErrorSnackbar(
                context,
                'Unable to open chat. User record not found.',
              );
            }
            return false;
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

          // Navigate to chat page using the root navigator
          await navigator.push<void>(
            ChatPage.route(
              chatId: chatId,
              otherUserId: senderId,
              otherUsername: username,
            ),
          );
          return true; // Navigation successful
        } catch (e) {
          if (context.mounted) {
            Helpers.showErrorSnackbar(
              context,
              'Error opening chat: ${e.toString()}',
            );
          }
          return false; // Navigation failed
        }
      }
    } else {
      // For other notification types, use the standard handler
      try {
        await _handleNotificationTap(context, notification);
        return true; // Navigation successful
      } catch (e) {
        return false; // Navigation failed
      }
    }

    return false; // No navigation performed
  }

  /// Handle navigation when notification is tapped
  Future<void> _handleNotificationTap(
    BuildContext context,
    AppNotification notification,
  ) async {
    if (!context.mounted) return;

    try {
      // Workflow notifications - navigate to related entity
      if (notification.isWorkflow) {
        // Priority 1: Quote-related workflow events (check quote_id first)
        if (notification.meta.containsKey('quote_id')) {
          final quoteId = notification.meta['quote_id'] as String?;
          if (quoteId != null && context.mounted) {
            final quoteService = Provider.of<QuoteService>(
              context,
              listen: false,
            );
            final quote = await quoteService.getQuoteById(quoteId);
            if (quote != null && context.mounted) {
              Navigator.push<void>(
                context,
                MaterialPageRoute<void>(
                  builder: (context) => QuoteDetailScreen(quote: quote),
                ),
              );
              return;
            }
          }
        }

        // Priority 2: Invoice-related workflow events
        if (notification.meta.containsKey('invoice_id')) {
          final invoiceId = notification.meta['invoice_id'] as String?;
          if (invoiceId != null && context.mounted) {
            final quoteService = Provider.of<QuoteService>(
              context,
              listen: false,
            );
            final invoice = await quoteService.getQuoteById(invoiceId);
            if (invoice != null && context.mounted) {
              Navigator.push<void>(
                context,
                MaterialPageRoute<void>(
                  builder: (context) => QuoteDetailScreen(quote: invoice),
                ),
              );
              return;
            }
          }
        }

        // Priority 3: Try to find quote by quote_number if quote_id not available
        if (notification.meta.containsKey('quote_number')) {
          final quoteNumber = notification.meta['quote_number'] as String?;
          if (quoteNumber != null && context.mounted) {
            final quoteService = Provider.of<QuoteService>(
              context,
              listen: false,
            );
            final quote = await quoteService.getQuoteByDocNumber(quoteNumber);
            if (quote != null && context.mounted) {
              Navigator.push<void>(
                context,
                MaterialPageRoute<void>(
                  builder: (context) => QuoteDetailScreen(quote: quote),
                ),
              );
              return;
            }
          }
        }

        // Priority 4: Try to find invoice by invoice_number if invoice_id not available
        if (notification.meta.containsKey('invoice_number')) {
          final invoiceNumber = notification.meta['invoice_number'] as String?;
          if (invoiceNumber != null && context.mounted) {
            final quoteService = Provider.of<QuoteService>(
              context,
              listen: false,
            );
            final invoice = await quoteService.getQuoteByDocNumber(
              invoiceNumber,
            );
            if (invoice != null && context.mounted) {
              Navigator.push<void>(
                context,
                MaterialPageRoute<void>(
                  builder: (context) => QuoteDetailScreen(quote: invoice),
                ),
              );
              return;
            }
          }
        }

        // Priority 5: Client-related workflow events (only if no quote/invoice found)
        if (notification.meta.containsKey('client_id')) {
          final clientId = notification.meta['client_id'] as String?;
          if (clientId != null && context.mounted) {
            final clientService = Provider.of<ClientService>(
              context,
              listen: false,
            );
            final client = await clientService.getClientById(clientId);
            if (client != null && context.mounted) {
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
      }

      // Inventory notifications - navigate to items screen
      if (notification.isInventory) {
        if (notification.meta.containsKey('item_id') && context.mounted) {
          Navigator.push<void>(
            context,
            MaterialPageRoute<void>(builder: (context) => const ItemsScreen()),
          );
          return;
        }
      }

      // Access request notifications - navigate to user requests screen
      if (notification.isAccessRequest && context.mounted) {
        Navigator.push<void>(
          context,
          MaterialPageRoute<void>(
            builder: (context) => const UserRequestsScreen(),
          ),
        );
        return;
      }

      // Permissions notifications - navigate to admin screen (users tab)
      if (notification.isPermissionsChange && context.mounted) {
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
            // Use storage provider (works offline)
            final factory = StorageProviderFactory();
            final storageProvider = await factory.getCurrentProvider();
            await storageProvider.initialize();

            // Get user data from storage (works offline with local storage)
            final response = await storageProvider.selectSingle(
              'users',
              equalTo: {'id': senderId},
            );

            if (response == null) {
              if (context.mounted) {
                Helpers.showErrorSnackbar(
                  context,
                  'User not found. Please check your connection.',
                );
              }
              return;
            }

            // Check if context is still mounted before navigation
            if (!context.mounted) return;

            // Get username from user data
            final username =
                response['first_name'] != null && response['last_name'] != null
                ? '${response['first_name']} ${response['last_name']}'
                : (response['email'] as String? ?? 'User');

            // Find or create conversation
            final supabase = Supabase.instance.client;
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

            // Check if context is still mounted before navigation
            if (!context.mounted) return;

            // Use root navigator to ensure navigation works after popup closes
            Navigator.of(context, rootNavigator: true).push<void>(
              ChatPage.route(
                chatId: chatId,
                otherUserId: senderId,
                otherUsername: username,
              ),
            );
            return;
          } catch (e) {
            if (context.mounted) {
              Helpers.showErrorSnackbar(
                context,
                'Error opening chat: ${e.toString()}',
              );
            }
          }
        }
      }
    } catch (e) {
      if (context.mounted) {
        Helpers.showErrorSnackbar(context, 'Error navigating: ${e.toString()}');
      }
    }
  }

  /// Show notification info dialog
  void _showNotificationInfo(
    BuildContext context,
    AppNotification notification,
  ) {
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
}

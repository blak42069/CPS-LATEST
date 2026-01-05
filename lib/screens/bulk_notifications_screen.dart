import 'package:flutter/material.dart';
import '../models/user_model.dart';
import '../services/notification_service.dart';
import '../services/auth_service.dart';
import '../services/permission_service.dart';
import '../models/permission_model_v2.dart';
import '../utils/constants.dart';
import '../utils/helpers.dart';
import '../widgets/custom_button.dart';
import '../widgets/custom_card.dart';
import '../widgets/custom_text_field.dart';
import '../widgets/loading_indicator.dart';

/// Bulk Notifications Screen
/// Allows sending notifications to multiple users at once
class BulkNotificationsScreen extends StatefulWidget {
  const BulkNotificationsScreen({super.key});

  @override
  State<BulkNotificationsScreen> createState() =>
      _BulkNotificationsScreenState();
}

class _BulkNotificationsScreenState extends State<BulkNotificationsScreen> {
  final NotificationService _notificationService = NotificationService();
  final AuthService _authService = AuthService();
  final PermissionService _permissionService = PermissionService();

  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _messageController = TextEditingController();

  bool _isLoading = false;
  bool _isSending = false;
  List<UserModel> _allUsers = [];
  List<String> _selectedUserIds = [];
  String _recipientType = 'all'; // 'all', 'selected'
  String _notificationType = 'info';

  @override
  void initState() {
    super.initState();
    _checkPermissionsAndLoadUsers();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _checkPermissionsAndLoadUsers() async {
    setState(() => _isLoading = true);

    try {
      final canSendBulk = await _permissionService.hasPermission(
        Permission.sendBulkNotifications,
      );

      if (!canSendBulk) {
        if (mounted) {
          Helpers.showErrorSnackbar(
            context,
            'No permission to send bulk notifications',
          );
          Navigator.pop(context);
        }
        return;
      }

      final users = await _authService.getAllUsers();

      if (mounted) {
        setState(() {
          _allUsers = users;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        Helpers.showErrorSnackbar(context, 'Error loading users: $e');
      }
    }
  }

  Future<void> _sendBulkNotifications() async {
    if (!_formKey.currentState!.validate()) return;

    // Determine recipient list
    List<String> recipientIds;
    if (_recipientType == 'all') {
      recipientIds = _allUsers.map((u) => u.id).toList();
    } else {
      recipientIds = _selectedUserIds;
    }

    if (recipientIds.isEmpty) {
      Helpers.showErrorSnackbar(
        context,
        'Please select at least one recipient',
      );
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirm Bulk Send'),
        content: Text('Send notification to ${recipientIds.length} user(s)?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(
              backgroundColor: AppConstants.primaryColor,
            ),
            child: const Text('Send', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => _isSending = true);

    try {
      await _notificationService.sendBulkNotifications(
        userIds: recipientIds,
        title: _titleController.text.trim(),
        message: _messageController.text.trim(),
        type: _notificationType,
      );

      if (mounted) {
        Helpers.showSuccessSnackbar(
          context,
          'Notifications sent to ${recipientIds.length} users',
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        Helpers.showErrorSnackbar(context, 'Error sending notifications: $e');
      }
    } finally {
      if (mounted) {
        setState(() => _isSending = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Bulk Notifications'),
        backgroundColor: AppConstants.primaryColor,
      ),
      body: _isLoading
          ? const Center(child: LoadingIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    CustomCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Recipients',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 16),
                          RadioGroup<String>(
                            groupValue: _recipientType,
                            onChanged: (String? value) {
                              setState(() {
                                _recipientType = value!;
                              });
                            },
                            child: Column(
                              children: [
                                RadioListTile<String>(
                                  title: Text(
                                    'All Users (${_allUsers.length})',
                                  ),
                                  value: 'all',
                                ),
                                RadioListTile<String>(
                                  title: Text(
                                    'Selected Users (${_selectedUserIds.length})',
                                  ),
                                  value: 'selected',
                                ),
                              ],
                            ),
                          ),
                          if (_recipientType == 'selected') ...[
                            const SizedBox(height: 8),
                            ElevatedButton.icon(
                              onPressed: _showUserSelector,
                              icon: const Icon(Icons.people),
                              label: const Text('Select Users'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppConstants.primaryColor,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    CustomCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Notification Details',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 16),
                          DropdownButtonFormField<String>(
                            initialValue: _notificationType,
                            decoration: const InputDecoration(
                              labelText: 'Type',
                              border: OutlineInputBorder(),
                            ),
                            items: const [
                              DropdownMenuItem(
                                value: 'info',
                                child: Text('Info'),
                              ),
                              DropdownMenuItem(
                                value: 'warning',
                                child: Text('Warning'),
                              ),
                              DropdownMenuItem(
                                value: 'success',
                                child: Text('Success'),
                              ),
                              DropdownMenuItem(
                                value: 'error',
                                child: Text('Error'),
                              ),
                            ],
                            onChanged: (value) {
                              setState(() => _notificationType = value!);
                            },
                          ),
                          const SizedBox(height: 16),
                          CustomTextField(
                            label: 'Title',
                            controller: _titleController,
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return 'Please enter a title';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 16),
                          CustomTextField(
                            label: 'Message',
                            controller: _messageController,
                            maxLines: 5,
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return 'Please enter a message';
                              }
                              return null;
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    CustomButton(
                      text: _isSending ? 'Sending...' : 'Send Notifications',
                      onPressed: _isSending
                          ? () {}
                          : () {
                              _sendBulkNotifications();
                            },
                      isLoading: _isSending,
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  Future<void> _showUserSelector() async {
    final selected = await showDialog<List<String>>(
      context: context,
      builder: (context) => _UserSelectorDialog(
        allUsers: _allUsers,
        selectedIds: _selectedUserIds,
      ),
    );

    if (selected != null) {
      setState(() => _selectedUserIds = selected);
    }
  }
}

class _UserSelectorDialog extends StatefulWidget {
  final List<UserModel> allUsers;
  final List<String> selectedIds;

  const _UserSelectorDialog({
    required this.allUsers,
    required this.selectedIds,
  });

  @override
  State<_UserSelectorDialog> createState() => _UserSelectorDialogState();
}

class _UserSelectorDialogState extends State<_UserSelectorDialog> {
  late List<String> _selected;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _selected = List.from(widget.selectedIds);
  }

  List<UserModel> get _filteredUsers {
    if (_searchQuery.isEmpty) return widget.allUsers;
    return widget.allUsers.where((user) {
      return user.fullName.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          (user.email?.toLowerCase().contains(_searchQuery.toLowerCase()) ??
              false);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Select Users'),
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              decoration: const InputDecoration(
                hintText: 'Search users...',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: (value) {
                setState(() => _searchQuery = value);
              },
            ),
            const SizedBox(height: 16),
            Expanded(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: _filteredUsers.length,
                itemBuilder: (context, index) {
                  final user = _filteredUsers[index];
                  final isSelected = _selected.contains(user.id);

                  return CheckboxListTile(
                    title: Text(user.fullName),
                    subtitle: Text(user.email ?? ''),
                    value: isSelected,
                    onChanged: (value) {
                      setState(() {
                        if (value == true) {
                          _selected.add(user.id);
                        } else {
                          _selected.remove(user.id);
                        }
                      });
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, _selected),
          child: const Text('Done'),
        ),
      ],
    );
  }
}

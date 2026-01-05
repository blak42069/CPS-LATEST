import 'package:flutter/material.dart';
import '../models/notification_template_model.dart';
import '../services/notification_template_service.dart';
import '../services/notification_service.dart';
import '../services/auth_service.dart';
import '../utils/constants.dart';
import 'package:uuid/uuid.dart';

class TemplateEditorDialogNotification extends StatefulWidget {
  final NotificationTemplateModel? template;
  final String currentUserId;

  const TemplateEditorDialogNotification({
    super.key,
    this.template,
    required this.currentUserId,
  });

  @override
  State<TemplateEditorDialogNotification> createState() =>
      _TemplateEditorDialogNotificationState();
}

class _TemplateEditorDialogNotificationState
    extends State<TemplateEditorDialogNotification>
    with SingleTickerProviderStateMixin {
  final NotificationTemplateService _templateService =
      NotificationTemplateService();
  final NotificationService _notificationService = NotificationService();
  final AuthService _authService = AuthService();

  late TabController _tabController;
  final _formKey = GlobalKey<FormState>();

  // Form controllers
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _bodyController = TextEditingController();
  final TextEditingController _actionUrlController = TextEditingController();

  String _selectedCategory = 'custom';
  String _selectedTriggerEvent = 'custom_event';
  bool _isActive = true;
  bool _isSaving = false;

  final List<String> _categories = [
    'quote',
    'invoice',
    'user',
    'system',
    'custom',
  ];

  final Map<String, List<String>> _triggerEvents = {
    'quote': [
      'quote_created',
      'quote_updated',
      'quote_approved',
      'quote_rejected',
      'quote_sent',
    ],
    'invoice': [
      'invoice_created',
      'invoice_sent',
      'invoice_paid',
      'invoice_overdue',
    ],
    'user': [
      'user_registered',
      'user_approved',
      'user_rejected',
      'user_role_changed',
    ],
    'system': [
      'system_maintenance',
      'system_update',
      'backup_completed',
      'error_occurred',
    ],
    'custom': ['custom_event'],
  };

  // Available variables by category
  final Map<String, Map<String, String>> _availableVariables = {
    'quote': {
      'quote_number': 'The quote document number',
      'client_name': 'Client/company name',
      'total_amount': 'Total quote amount',
      'created_by': 'User who created the quote',
      'created_date': 'Date quote was created',
      'status': 'Quote status',
    },
    'invoice': {
      'invoice_number': 'The invoice document number',
      'client_name': 'Client/company name',
      'total_amount': 'Total invoice amount',
      'due_date': 'Payment due date',
      'status': 'Invoice status',
    },
    'user': {
      'user_name': 'User full name',
      'user_email': 'User email address',
      'role_name': 'User role',
      'action_by': 'Admin who performed action',
    },
    'system': {
      'system_name': 'System/application name',
      'event_time': 'Time of event',
      'error_message': 'Error description',
      'admin_name': 'Administrator name',
    },
    'custom': {
      'custom_value': 'Custom value',
      'user_name': 'User name',
      'event_name': 'Event name',
    },
  };

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);

    if (widget.template != null) {
      _loadTemplateData();
    }
  }

  void _loadTemplateData() {
    final template = widget.template!;
    _nameController.text = template.name;
    _descriptionController.text = template.description;
    _titleController.text = template.title;
    _bodyController.text = template.body;
    _actionUrlController.text = template.actionUrl ?? '';
    _selectedCategory = template.category;
    _selectedTriggerEvent = template.triggerEvent;
    _isActive = template.isActive;
  }

  @override
  void dispose() {
    _tabController.dispose();
    _nameController.dispose();
    _descriptionController.dispose();
    _titleController.dispose();
    _bodyController.dispose();
    _actionUrlController.dispose();
    super.dispose();
  }

  Future<void> _saveTemplate() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() => _isSaving = true);

    try {
      final template = NotificationTemplateModel(
        id: widget.template?.id ?? const Uuid().v4(),
        name: _nameController.text.trim(),
        description: _descriptionController.text.trim(),
        category: _selectedCategory,
        triggerEvent: _selectedTriggerEvent,
        title: _titleController.text.trim(),
        body: _bodyController.text.trim(),
        actionUrl: _actionUrlController.text.trim().isEmpty
            ? null
            : _actionUrlController.text.trim(),
        variables: _availableVariables[_selectedCategory],
        isActive: _isActive,
        isSystemTemplate: widget.template?.isSystemTemplate ?? false,
        createdBy: widget.template?.createdBy ?? widget.currentUserId,
        createdAt: widget.template?.createdAt ?? DateTime.now(),
        updatedAt: DateTime.now(),
      );

      if (widget.template == null) {
        await _templateService.createTemplate(template);
      } else {
        await _templateService.updateTemplate(template);
      }

      if (mounted) {
        Navigator.pop(context, template);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error saving template: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  Future<void> _sendTestNotification() async {
    if (_titleController.text.isEmpty || _bodyController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please fill in title and body first'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    try {
      // Create sample data for variables
      final sampleData = _getSampleData();

      // Replace variables in title and body
      String testTitle = _titleController.text;
      String testBody = _bodyController.text;

      for (final entry in sampleData.entries) {
        testTitle = testTitle.replaceAll('{{${entry.key}}}', entry.value);
        testBody = testBody.replaceAll('{{${entry.key}}}', entry.value);
      }

      // Send test notification to current user
      final currentUser = await _authService.getCurrentUser();
      if (currentUser != null) {
        await _notificationService.createNotification(
          userId: currentUser.id,
          title: '[TEST] $testTitle',
          message: testBody,
          type: 'test',
        );

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Test notification sent successfully!'),
              backgroundColor: Colors.green,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error sending test notification: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Map<String, String> _getSampleData() {
    switch (_selectedCategory) {
      case 'quote':
        return {
          'quote_number': 'QT:0042-(15-11-25)_JO0003',
          'client_name': 'John Doe',
          'total_amount': 'R 15,000.00',
          'created_by': 'Admin User',
          'created_date': DateTime.now().toString().split(' ')[0],
          'status': 'Pending',
        };
      case 'invoice':
        return {
          'invoice_number': 'INV#0042-(15-11-25)_JO0003',
          'client_name': 'John Doe',
          'total_amount': 'R 15,000.00',
          'due_date': DateTime.now()
              .add(const Duration(days: 30))
              .toString()
              .split(' ')[0],
          'status': 'Unpaid',
        };
      case 'user':
        return {
          'user_name': 'John Doe',
          'user_email': 'john@example.com',
          'role_name': 'Sales Rep',
          'action_by': 'Admin User',
        };
      case 'system':
        return {
          'system_name': 'CPS Smart Central',
          'event_time': DateTime.now().toString(),
          'error_message': 'Sample error message',
          'admin_name': 'Admin User',
        };
      default:
        return {
          'custom_value': 'Sample Value',
          'user_name': 'John Doe',
          'event_name': 'Custom Event',
        };
    }
  }

  void _insertVariable(String variable) {
    final controller = _tabController.index == 1
        ? _titleController
        : _bodyController;

    final text = controller.text;
    final selection = controller.selection;
    final newText = text.replaceRange(
      selection.start,
      selection.end,
      '{{$variable}}',
    );

    controller.value = controller.value.copyWith(
      text: newText,
      selection: TextSelection.collapsed(
        offset: selection.start + variable.length + 4,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.grey[900],
      child: Container(
        width: 700,
        height: 600,
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            // Header
            Row(
              children: [
                Icon(
                  Icons.notifications_active,
                  color: AppConstants.primaryColor,
                  size: 28,
                ),
                const SizedBox(width: 12),
                Text(
                  widget.template == null ? 'Create Template' : 'Edit Template',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Spacer(),
                IconButton(
                  icon: const Icon(Icons.close, color: Colors.white),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 16),
            // Tab Bar
            TabBar(
              controller: _tabController,
              labelColor: AppConstants.primaryColor,
              unselectedLabelColor: Colors.white54,
              indicatorColor: AppConstants.primaryColor,
              tabs: const [
                Tab(text: 'Basic Info'),
                Tab(text: 'Title & Body'),
                Tab(text: 'Variables'),
                Tab(text: 'Test'),
              ],
            ),
            const SizedBox(height: 16),
            // Tab Views
            Expanded(
              child: Form(
                key: _formKey,
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    _buildBasicInfoTab(),
                    _buildTitleBodyTab(),
                    _buildVariablesTab(),
                    _buildTestTab(),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            // Action Buttons
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
                const SizedBox(width: 12),
                ElevatedButton(
                  onPressed: _isSaving ? null : _saveTemplate,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppConstants.primaryColor,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 12,
                    ),
                  ),
                  child: _isSaving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Save Template'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBasicInfoTab() {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Name
          TextFormField(
            controller: _nameController,
            decoration: InputDecoration(
              labelText: 'Template Name *',
              labelStyle: const TextStyle(color: Colors.white70),
              filled: true,
              fillColor: Colors.grey[800],
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            style: const TextStyle(color: Colors.white),
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return 'Please enter a template name';
              }
              return null;
            },
          ),
          const SizedBox(height: 16),
          // Description
          TextFormField(
            controller: _descriptionController,
            decoration: InputDecoration(
              labelText: 'Description *',
              labelStyle: const TextStyle(color: Colors.white70),
              filled: true,
              fillColor: Colors.grey[800],
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            style: const TextStyle(color: Colors.white),
            maxLines: 2,
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return 'Please enter a description';
              }
              return null;
            },
          ),
          const SizedBox(height: 16),
          // Category
          DropdownButtonFormField<String>(
            initialValue: _selectedCategory,
            decoration: InputDecoration(
              labelText: 'Category *',
              labelStyle: const TextStyle(color: Colors.white70),
              filled: true,
              fillColor: Colors.grey[800],
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            dropdownColor: Colors.grey[800],
            style: const TextStyle(color: Colors.white),
            items: _categories.map((category) {
              return DropdownMenuItem(
                value: category,
                child: Text(category.toUpperCase()),
              );
            }).toList(),
            onChanged: (value) {
              setState(() {
                _selectedCategory = value!;
                // Reset trigger event when category changes
                _selectedTriggerEvent = _triggerEvents[value]!.first;
              });
            },
          ),
          const SizedBox(height: 16),
          // Trigger Event
          DropdownButtonFormField<String>(
            initialValue: _selectedTriggerEvent,
            decoration: InputDecoration(
              labelText: 'Trigger Event *',
              labelStyle: const TextStyle(color: Colors.white70),
              filled: true,
              fillColor: Colors.grey[800],
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            dropdownColor: Colors.grey[800],
            style: const TextStyle(color: Colors.white),
            items: _triggerEvents[_selectedCategory]!.map((event) {
              return DropdownMenuItem(
                value: event,
                child: Text(event.replaceAll('_', ' ').toUpperCase()),
              );
            }).toList(),
            onChanged: (value) {
              setState(() => _selectedTriggerEvent = value!);
            },
          ),
          const SizedBox(height: 16),
          // Active Toggle
          SwitchListTile(
            title: const Text('Active', style: TextStyle(color: Colors.white)),
            subtitle: const Text(
              'Enable this template',
              style: TextStyle(color: Colors.white54),
            ),
            value: _isActive,
            onChanged: (value) {
              setState(() => _isActive = value);
            },
            activeThumbColor: AppConstants.primaryColor,
          ),
        ],
      ),
    );
  }

  Widget _buildTitleBodyTab() {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Title
          TextFormField(
            controller: _titleController,
            decoration: InputDecoration(
              labelText: 'Notification Title *',
              labelStyle: const TextStyle(color: Colors.white70),
              hintText: 'Use {{variable_name}} for dynamic content',
              hintStyle: const TextStyle(color: Colors.white38),
              filled: true,
              fillColor: Colors.grey[800],
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            style: const TextStyle(color: Colors.white),
            maxLines: 2,
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return 'Please enter a notification title';
              }
              return null;
            },
          ),
          const SizedBox(height: 16),
          // Body
          TextFormField(
            controller: _bodyController,
            decoration: InputDecoration(
              labelText: 'Notification Body *',
              labelStyle: const TextStyle(color: Colors.white70),
              hintText: 'Use {{variable_name}} for dynamic content',
              hintStyle: const TextStyle(color: Colors.white38),
              filled: true,
              fillColor: Colors.grey[800],
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            style: const TextStyle(color: Colors.white),
            maxLines: 5,
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return 'Please enter a notification body';
              }
              return null;
            },
          ),
          const SizedBox(height: 16),
          // Action URL (Optional)
          TextFormField(
            controller: _actionUrlController,
            decoration: InputDecoration(
              labelText: 'Action URL (Optional)',
              labelStyle: const TextStyle(color: Colors.white70),
              hintText: '/quotes/123',
              hintStyle: const TextStyle(color: Colors.white38),
              filled: true,
              fillColor: Colors.grey[800],
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            style: const TextStyle(color: Colors.white),
          ),
        ],
      ),
    );
  }

  Widget _buildVariablesTab() {
    final variables = _availableVariables[_selectedCategory] ?? {};

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.blue.withValues(alpha: 0.1 * 255),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: Colors.blue.withValues(alpha: 0.3 * 255),
              ),
            ),
            child: const Row(
              children: [
                Icon(Icons.info_outline, color: Colors.blue, size: 20),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Click on a variable to insert it into your template',
                    style: TextStyle(color: Colors.blue, fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Available Variables',
            style: TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          ...variables.entries.map((entry) {
            return Card(
              color: Colors.grey[800],
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: const Icon(Icons.code, color: Colors.orange),
                title: Text(
                  '{{${entry.key}}}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontFamily: 'monospace',
                    fontWeight: FontWeight.bold,
                  ),
                ),
                subtitle: Text(
                  entry.value,
                  style: const TextStyle(color: Colors.white70),
                ),
                trailing: IconButton(
                  icon: const Icon(
                    Icons.add_circle_outline,
                    color: Colors.blue,
                  ),
                  onPressed: () => _insertVariable(entry.key),
                  tooltip: 'Insert variable',
                ),
                onTap: () => _insertVariable(entry.key),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildTestTab() {
    final sampleData = _getSampleData();

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Preview with Sample Data',
            style: TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),
          // Preview Card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.grey[800],
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white24),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.notifications, color: AppConstants.primaryColor),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _renderText(_titleController.text, sampleData),
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  _renderText(_bodyController.text, sampleData),
                  style: const TextStyle(color: Colors.white70),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          // Sample Data
          const Text(
            'Sample Data Used',
            style: TextStyle(
              color: Colors.white70,
              fontSize: 14,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          ...sampleData.entries.map((entry) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                children: [
                  Text(
                    '{{${entry.key}}}',
                    style: const TextStyle(
                      color: Colors.orange,
                      fontFamily: 'monospace',
                      fontSize: 12,
                    ),
                  ),
                  const Text(' = ', style: TextStyle(color: Colors.white54)),
                  Text(
                    entry.value,
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ],
              ),
            );
          }),
          const SizedBox(height: 24),
          // Send Test Button
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _sendTestNotification,
              icon: const Icon(Icons.send),
              label: const Text('Send Test Notification'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green,
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _renderText(String template, Map<String, String> data) {
    String result = template;
    for (final entry in data.entries) {
      result = result.replaceAll('{{${entry.key}}}', entry.value);
    }
    return result.isEmpty ? 'No content' : result;
  }
}

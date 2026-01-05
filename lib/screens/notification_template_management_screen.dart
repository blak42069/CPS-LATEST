import 'package:flutter/material.dart';
import '../models/notification_template_model.dart';
import '../models/user_model.dart';
import '../services/notification_template_service.dart';
import '../services/permission_service.dart';
import '../services/auth_service.dart';
import '../models/permission_model_v2.dart';
import '../utils/constants.dart';
import '../widgets/template_editor_dialog_notification.dart';
import '../widgets/cps_loading_screen.dart';

class NotificationTemplateManagementScreen extends StatefulWidget {
  final UserModel? currentUser;

  const NotificationTemplateManagementScreen({super.key, this.currentUser});

  @override
  State<NotificationTemplateManagementScreen> createState() =>
      _NotificationTemplateManagementScreenState();
}

class _NotificationTemplateManagementScreenState
    extends State<NotificationTemplateManagementScreen> {
  final NotificationTemplateService _templateService =
      NotificationTemplateService();
  final PermissionService _permissionService = PermissionService();
  final AuthService _authService = AuthService();

  List<NotificationTemplateModel> _templates = [];
  List<NotificationTemplateModel> _filteredTemplates = [];
  bool _isLoading = true;
  String _selectedCategory = 'all';
  String _searchQuery = '';

  final List<String> _categories = [
    'all',
    'quote',
    'invoice',
    'user',
    'system',
    'custom',
  ];

  @override
  void initState() {
    super.initState();
    _checkPermissionAndLoad();
  }

  Future<void> _checkPermissionAndLoad() async {
    final hasPermission = await _permissionService.hasPermission(
      Permission.manageNotificationTemplates,
    );

    if (!hasPermission) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'You do not have permission to manage notification templates',
            ),
            backgroundColor: Colors.red,
          ),
        );
        Navigator.pop(context);
      }
      return;
    }

    await _loadTemplates();
  }

  Future<void> _loadTemplates() async {
    setState(() => _isLoading = true);

    try {
      final templates = await _templateService.getAllTemplates();
      if (mounted) {
        setState(() {
          _templates = templates;
          _filterTemplates();
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading templates: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _filterTemplates() {
    setState(() {
      _filteredTemplates = _templates.where((template) {
        final matchesCategory =
            _selectedCategory == 'all' ||
            template.category == _selectedCategory;
        final matchesSearch =
            _searchQuery.isEmpty ||
            template.name.toLowerCase().contains(_searchQuery.toLowerCase()) ||
            template.description.toLowerCase().contains(
              _searchQuery.toLowerCase(),
            );
        return matchesCategory && matchesSearch;
      }).toList();
    });
  }

  Future<void> _createTemplate() async {
    final currentUser = await _authService.getCurrentUser();

    if (!mounted) return;

    if (currentUser == null) return;

    final result = await showDialog<NotificationTemplateModel>(
      context: context,
      builder: (context) =>
          TemplateEditorDialogNotification(currentUserId: currentUser.id),
    );

    if (result != null) {
      await _loadTemplates();
    }
  }

  Future<void> _editTemplate(NotificationTemplateModel template) async {
    if (template.isSystemTemplate) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('System templates cannot be edited'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    final result = await showDialog<NotificationTemplateModel>(
      context: context,
      builder: (context) => TemplateEditorDialogNotification(
        template: template,
        currentUserId: widget.currentUser?.id ?? '',
      ),
    );

    if (result != null) {
      await _loadTemplates();
    }
  }

  Future<void> _deleteTemplate(NotificationTemplateModel template) async {
    if (template.isSystemTemplate) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('System templates cannot be deleted'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.grey[900],
        title: const Text(
          'Delete Template',
          style: TextStyle(color: Colors.white),
        ),
        content: Text(
          'Are you sure you want to delete "${template.name}"?',
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        await _templateService.deleteTemplate(template.id);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Template deleted successfully'),
              backgroundColor: Colors.green,
            ),
          );
          await _loadTemplates();
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error deleting template: $e'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  Future<void> _toggleTemplateStatus(NotificationTemplateModel template) async {
    try {
      await _templateService.toggleTemplateStatus(
        template.id,
        !template.isActive,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Template ${template.isActive ? 'deactivated' : 'activated'} successfully',
            ),
            backgroundColor: Colors.green,
          ),
        );
        await _loadTemplates();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error toggling template status: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[900],
      appBar: AppBar(
        title: const Text('Notification Templates'),
        backgroundColor: Colors.grey[850],
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadTemplates,
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: Column(
        children: [
          // Search and Filter Bar
          Container(
            padding: const EdgeInsets.all(16),
            color: Colors.grey[850],
            child: Column(
              children: [
                // Search Bar
                TextField(
                  decoration: InputDecoration(
                    hintText: 'Search templates...',
                    hintStyle: const TextStyle(color: Colors.white54),
                    prefixIcon: const Icon(Icons.search, color: Colors.white54),
                    filled: true,
                    fillColor: Colors.grey[800],
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide.none,
                    ),
                  ),
                  style: const TextStyle(color: Colors.white),
                  onChanged: (value) {
                    setState(() {
                      _searchQuery = value;
                      _filterTemplates();
                    });
                  },
                ),
                const SizedBox(height: 12),
                // Category Filter
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: _categories.map((category) {
                      final isSelected = _selectedCategory == category;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: FilterChip(
                          label: Text(
                            category.toUpperCase(),
                            style: TextStyle(
                              color: isSelected ? Colors.white : Colors.white70,
                              fontWeight: isSelected
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                            ),
                          ),
                          selected: isSelected,
                          onSelected: (selected) {
                            setState(() {
                              _selectedCategory = category;
                              _filterTemplates();
                            });
                          },
                          backgroundColor: Colors.grey[800],
                          selectedColor: AppConstants.primaryColor,
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ),
          // Templates List
          Expanded(
            child: _isLoading
                ? const CPSLoadingScreen()
                : _filteredTemplates.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.notifications_none,
                          size: 64,
                          color: Colors.white24,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'No templates found',
                          style: TextStyle(color: Colors.white54, fontSize: 18),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _filteredTemplates.length,
                    itemBuilder: (context, index) {
                      final template = _filteredTemplates[index];
                      return _buildTemplateCard(template);
                    },
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _createTemplate,
        backgroundColor: AppConstants.primaryColor,
        icon: const Icon(Icons.add),
        label: const Text('New Template'),
      ),
    );
  }

  Widget _buildTemplateCard(NotificationTemplateModel template) {
    return Card(
      color: Colors.grey[850],
      margin: const EdgeInsets.only(bottom: 12),
      child: ExpansionTile(
        leading: Icon(
          _getCategoryIcon(template.category),
          color: _getCategoryColor(template.category),
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(
                template.name,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            if (template.isSystemTemplate)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.blue.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: Colors.blue),
                ),
                child: const Text(
                  'SYSTEM',
                  style: TextStyle(
                    color: Colors.blue,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: template.isActive
                    ? Colors.green.withValues(alpha: 0.2)
                    : Colors.red.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(4),
                border: Border.all(
                  color: template.isActive ? Colors.green : Colors.red,
                ),
              ),
              child: Text(
                template.isActive ? 'ACTIVE' : 'INACTIVE',
                style: TextStyle(
                  color: template.isActive ? Colors.green : Colors.red,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            Text(
              template.description,
              style: const TextStyle(color: Colors.white70),
            ),
            const SizedBox(height: 4),
            Text(
              'Trigger: ${template.triggerEvent}',
              style: const TextStyle(color: Colors.white54, fontSize: 12),
            ),
          ],
        ),
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildInfoRow('Title', template.title),
                const SizedBox(height: 8),
                _buildInfoRow('Body', template.body),
                if (template.actionUrl != null) ...[
                  const SizedBox(height: 8),
                  _buildInfoRow('Action URL', template.actionUrl!),
                ],
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton.icon(
                      onPressed: () => _toggleTemplateStatus(template),
                      icon: Icon(
                        template.isActive
                            ? Icons.visibility_off
                            : Icons.visibility,
                        size: 18,
                      ),
                      label: Text(
                        template.isActive ? 'Deactivate' : 'Activate',
                      ),
                      style: TextButton.styleFrom(
                        foregroundColor: template.isActive
                            ? Colors.orange
                            : Colors.green,
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (!template.isSystemTemplate) ...[
                      TextButton.icon(
                        onPressed: () => _editTemplate(template),
                        icon: const Icon(Icons.edit, size: 18),
                        label: const Text('Edit'),
                        style: TextButton.styleFrom(
                          foregroundColor: AppConstants.primaryColor,
                        ),
                      ),
                      const SizedBox(width: 8),
                      TextButton.icon(
                        onPressed: () => _deleteTemplate(template),
                        icon: const Icon(Icons.delete, size: 18),
                        label: const Text('Delete'),
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.red,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Colors.white54,
            fontSize: 12,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 4),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.grey[800],
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(value, style: const TextStyle(color: Colors.white)),
        ),
      ],
    );
  }

  IconData _getCategoryIcon(String category) {
    switch (category) {
      case 'quote':
        return Icons.description;
      case 'invoice':
        return Icons.receipt;
      case 'user':
        return Icons.person;
      case 'system':
        return Icons.settings;
      case 'custom':
        return Icons.star;
      default:
        return Icons.notifications;
    }
  }

  Color _getCategoryColor(String category) {
    switch (category) {
      case 'quote':
        return Colors.orange;
      case 'invoice':
        return Colors.deepOrange;
      case 'user':
        return Colors.blue;
      case 'system':
        return Colors.red;
      case 'custom':
        return Colors.purple;
      default:
        return Colors.grey;
    }
  }
}

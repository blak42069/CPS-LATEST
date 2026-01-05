import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/integration_setting_model.dart';
import '../models/permission_model_v2.dart';
import '../services/integration_settings_service.dart';
import '../services/auth_service.dart';
import '../services/permission_service.dart';
import '../widgets/cps_loading_screen.dart';

class IntegrationSettingsScreen extends StatefulWidget {
  const IntegrationSettingsScreen({super.key});

  @override
  State<IntegrationSettingsScreen> createState() =>
      _IntegrationSettingsScreenState();
}

class _IntegrationSettingsScreenState extends State<IntegrationSettingsScreen> {
  final IntegrationSettingsService _service = IntegrationSettingsService();
  final AuthService _authService = AuthService();
  final PermissionService _permissionService = PermissionService();

  List<IntegrationSetting> _settings = [];
  bool _isLoading = true;
  String? _selectedCategory;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _checkAccessAndLoad();
  }

  Future<void> _checkAccessAndLoad() async {
    final currentUser = await _authService.getCurrentUser();

    if (!mounted) return;

    if (currentUser == null) {
      _showError('Not authenticated');
      Navigator.pop(context);
      return;
    }

    // Check permission using the permission system
    final hasPermission = await _permissionService.hasPermission(
      Permission.viewIntegrationSettings,
    );

    if (!mounted) return;

    if (!hasPermission) {
      _showError('You do not have permission to view integration settings');
      Navigator.pop(context);
      return;
    }

    await _loadSettings();
  }

  Future<void> _loadSettings() async {
    setState(() => _isLoading = true);
    try {
      await _service.ensureTableExists();
      final settings = await _service.getAllSettings();
      setState(() {
        _settings = settings;
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
      _showError('Failed to load integration settings: $e');
    }
  }

  List<IntegrationSetting> get _filteredSettings {
    var filtered = _settings;

    if (_selectedCategory != null) {
      filtered = filtered
          .where((s) => s.category == _selectedCategory)
          .toList();
    }

    if (_searchQuery.isNotEmpty) {
      filtered = filtered
          .where(
            (s) =>
                s.name.toLowerCase().contains(_searchQuery.toLowerCase()) ||
                s.provider.toLowerCase().contains(_searchQuery.toLowerCase()) ||
                s.description.toLowerCase().contains(
                  _searchQuery.toLowerCase(),
                ),
          )
          .toList();
    }

    return filtered;
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red),
    );
  }

  void _showSuccess(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.green),
    );
  }

  Future<void> _showAddEditDialog({IntegrationSetting? setting}) async {
    final currentUser = await _authService.getCurrentUser();
    if (currentUser == null) return;

    // Check edit permission
    final hasEditPermission = await _permissionService.hasPermission(
      Permission.editIntegrationSettings,
    );

    if (!mounted) return;

    if (!hasEditPermission) {
      _showError('You do not have permission to edit integration settings');
      return;
    }

    final result = await showDialog<bool>(
      context: context,
      builder: (context) => _IntegrationDialog(
        setting: setting,
        service: _service,
        userId: currentUser.id,
      ),
    );

    if (result == true) {
      await _loadSettings();
    }
  }

  Future<void> _deleteSetting(IntegrationSetting setting) async {
    final currentUser = await _authService.getCurrentUser();

    if (!mounted) return;

    if (currentUser == null) return;

    final hasEditPermission = await _permissionService.hasPermission(
      Permission.editIntegrationSettings,
    );

    if (!mounted) return;

    if (!hasEditPermission) {
      _showError('You do not have permission to delete integration settings');
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Integration'),
        content: Text('Are you sure you want to delete "${setting.name}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await _service.deleteSetting(setting.id);
        _showSuccess('Integration deleted successfully');
        await _loadSettings();
      } catch (e) {
        _showError('Failed to delete integration: $e');
      }
    }
  }

  Future<void> _testConnection(IntegrationSetting setting) async {
    if (!mounted) return;

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(child: CircularProgressIndicator()),
    );

    try {
      final result = await _service.testConnection(
        provider: setting.provider,
        config: setting.config,
      );

      if (!mounted) return;

      Navigator.pop(context); // Close loading dialog

      await _service.updateTestResult(
        id: setting.id,
        success: (result['success'] as bool?) ?? false,
        message: (result['message'] as String?) ?? 'Unknown error',
      );

      await _loadSettings();

      if (!mounted) return;

      final success = (result['success'] as bool?) ?? false;
      final message = (result['message'] as String?) ?? 'Unknown result';

      showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: Row(
            children: [
              Icon(
                success ? Icons.check_circle : Icons.error,
                color: success ? Colors.green : Colors.red,
              ),
              const SizedBox(width: 8),
              Text(success ? 'Success' : 'Failed'),
            ],
          ),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('OK'),
            ),
          ],
        ),
      );
    } catch (e) {
      Navigator.pop(context); // Close loading dialog
      _showError('Test failed: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Integration Settings'),
        backgroundColor: Colors.grey[900],
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadSettings,
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: _isLoading
          ? const CPSLoadingScreen()
          : Column(
              children: [
                _buildHeader(),
                Expanded(child: _buildSettingsList()),
              ],
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddEditDialog(),
        icon: const Icon(Icons.add),
        label: const Text('Add Integration'),
        backgroundColor: Colors.orange,
      ),
    );
  }

  Widget _buildHeader() {
    final categories = IntegrationProviders.getCategories();

    return Container(
      padding: const EdgeInsets.all(16),
      color: Colors.grey[900],
      child: Column(
        children: [
          const SizedBox(height: 16),
          // Search bar
          TextField(
            decoration: InputDecoration(
              hintText: 'Search integrations...',
              prefixIcon: const Icon(Icons.search),
              filled: true,
              fillColor: Colors.grey[800],
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide.none,
              ),
            ),
            onChanged: (value) => setState(() => _searchQuery = value),
          ),
          const SizedBox(height: 12),
          // Category filter
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                FilterChip(
                  label: const Text('All'),
                  selected: _selectedCategory == null,
                  onSelected: (selected) {
                    setState(() => _selectedCategory = null);
                  },
                ),
                const SizedBox(width: 8),
                ...categories.map(
                  (category) => Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      label: Text(category.toUpperCase()),
                      selected: _selectedCategory == category,
                      onSelected: (selected) {
                        setState(
                          () => _selectedCategory = selected ? category : null,
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSettingsList() {
    final filtered = _filteredSettings;

    if (filtered.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.integration_instructions,
              size: 64,
              color: Colors.grey[600],
            ),
            const SizedBox(height: 16),
            Text(
              _settings.isEmpty
                  ? 'No integrations configured'
                  : 'No integrations match your filters',
              style: TextStyle(color: Colors.grey[600], fontSize: 16),
            ),
            const SizedBox(height: 8),
            if (_settings.isEmpty)
              ElevatedButton.icon(
                onPressed: () => _showAddEditDialog(),
                icon: const Icon(Icons.add),
                label: const Text('Add Your First Integration'),
                style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
              ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: filtered.length,
      itemBuilder: (context, index) => _buildSettingCard(filtered[index]),
    );
  }

  Widget _buildSettingCard(IntegrationSetting setting) {
    final provider = IntegrationProviders.getProvider(setting.provider);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      color: Colors.grey[850],
      child: ExpansionTile(
        leading: _getCategoryIcon(setting.category),
        title: Row(
          children: [
            Expanded(
              child: Text(
                setting.name,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            if (!setting.isActive)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.grey[700],
                  borderRadius: BorderRadius.circular(4),
                ),
                child: const Text(
                  'INACTIVE',
                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold),
                ),
              ),
          ],
        ),
        subtitle: Text(setting.description),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (setting.lastTestResult != null)
              Icon(
                setting.lastTestResult == 'success'
                    ? Icons.check_circle
                    : Icons.error,
                color: setting.lastTestResult == 'success'
                    ? Colors.green
                    : Colors.red,
                size: 20,
              ),
            const SizedBox(width: 8),
            const Icon(Icons.expand_more),
          ],
        ),
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Provider info
                _buildInfoRow('Provider', setting.provider.toUpperCase()),
                _buildInfoRow('Category', setting.category.toUpperCase()),
                if (setting.lastTestedAt != null)
                  _buildInfoRow(
                    'Last Tested',
                    DateTime.parse(setting.lastTestedAt!).toLocal().toString(),
                  ),
                if (setting.lastTestMessage != null)
                  _buildInfoRow('Test Result', setting.lastTestMessage!),

                const Divider(height: 24),

                // Configuration (masked)
                const Text(
                  'Configuration:',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                ...setting.config.entries.map((entry) {
                  final isSensitive =
                      _service.getMaskedValue(entry.value.toString()) !=
                      entry.value.toString();
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: Text(
                            entry.key,
                            style: TextStyle(color: Colors.grey[400]),
                          ),
                        ),
                        Expanded(
                          flex: 3,
                          child: Text(
                            isSensitive
                                ? _service.getMaskedValue(
                                    entry.value.toString(),
                                  )
                                : entry.value.toString(),
                            style: const TextStyle(fontFamily: 'monospace'),
                          ),
                        ),
                      ],
                    ),
                  );
                }),

                const SizedBox(height: 16),

                // Actions
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ElevatedButton.icon(
                      onPressed: () => _testConnection(setting),
                      icon: const Icon(Icons.wifi_tethering, size: 18),
                      label: const Text('Test Connection'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.blue,
                      ),
                    ),
                    ElevatedButton.icon(
                      onPressed: () => _showAddEditDialog(setting: setting),
                      icon: const Icon(Icons.edit, size: 18),
                      label: const Text('Edit'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.orange,
                      ),
                    ),
                    ElevatedButton.icon(
                      onPressed: () => _deleteSetting(setting),
                      icon: const Icon(Icons.delete, size: 18),
                      label: const Text('Delete'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.red,
                      ),
                    ),
                    if (provider?.documentationUrl != null)
                      OutlinedButton.icon(
                        onPressed: () {
                          // Copy URL to clipboard
                          Clipboard.setData(
                            ClipboardData(text: provider!.documentationUrl!),
                          );
                          _showSuccess('Documentation URL copied to clipboard');
                        },
                        icon: const Icon(Icons.description, size: 18),
                        label: const Text('Docs'),
                      ),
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
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text('$label:', style: TextStyle(color: Colors.grey[400])),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }

  Icon _getCategoryIcon(String category) {
    switch (category) {
      case 'payment':
        return const Icon(Icons.payment, color: Colors.green);
      case 'email':
        return const Icon(Icons.email, color: Colors.blue);
      case 'automation':
        return const Icon(Icons.auto_awesome, color: Colors.purple);
      case 'accounting':
        return const Icon(Icons.account_balance, color: Colors.orange);
      case 'webhook':
        return const Icon(Icons.webhook, color: Colors.teal);
      case 'sms':
        return const Icon(Icons.sms, color: Colors.pink);
      default:
        return const Icon(Icons.integration_instructions, color: Colors.grey);
    }
  }
}

// Integration Dialog
class _IntegrationDialog extends StatefulWidget {
  final IntegrationSetting? setting;
  final IntegrationSettingsService service;
  final String userId;

  const _IntegrationDialog({
    this.setting,
    required this.service,
    required this.userId,
  });

  @override
  State<_IntegrationDialog> createState() => _IntegrationDialogState();
}

class _IntegrationDialogState extends State<_IntegrationDialog> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameController;
  late TextEditingController _descriptionController;
  String? _selectedProvider;
  bool _isActive = true;
  final Map<String, TextEditingController> _configControllers = {};
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.setting?.name ?? '');
    _descriptionController = TextEditingController(
      text: widget.setting?.description ?? '',
    );
    _selectedProvider = widget.setting?.provider;
    _isActive = widget.setting?.isActive ?? true;

    if (widget.setting != null) {
      for (final entry in widget.setting!.config.entries) {
        _configControllers[entry.key] = TextEditingController(
          text: entry.value.toString(),
        );
      }
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    for (final controller in _configControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedProvider == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Please select a provider')));
      return;
    }

    setState(() => _isSaving = true);

    try {
      final config = <String, dynamic>{};
      for (final entry in _configControllers.entries) {
        config[entry.key] = entry.value.text.trim();
      }

      // Validate config
      final errors = widget.service.validateConfig(
        provider: _selectedProvider!,
        config: config,
      );

      if (errors.isNotEmpty) {
        setState(() => _isSaving = false);
        showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Validation Errors'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: errors.entries
                  .map((e) => Text('• ${e.value}'))
                  .toList(),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('OK'),
              ),
            ],
          ),
        );
        return;
      }

      final provider = IntegrationProviders.getProvider(_selectedProvider!)!;

      if (widget.setting == null) {
        // Create new
        await widget.service.createSetting(
          name: _nameController.text.trim(),
          category: provider.category,
          provider: _selectedProvider!,
          description: _descriptionController.text.trim(),
          config: config,
          userId: widget.userId,
          isActive: _isActive,
        );
      } else {
        // Update existing
        await widget.service.updateSetting(
          id: widget.setting!.id,
          name: _nameController.text.trim(),
          description: _descriptionController.text.trim(),
          config: config,
          isActive: _isActive,
          userId: widget.userId,
        );
      }

      if (mounted) {
        Navigator.pop(context, true);
      }
    } catch (e) {
      setState(() => _isSaving = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = _selectedProvider != null
        ? IntegrationProviders.getProvider(_selectedProvider!)
        : null;

    return AlertDialog(
      title: Text(
        widget.setting == null ? 'Add Integration' : 'Edit Integration',
      ),
      content: SizedBox(
        width: 600,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Provider selection (only for new integrations)
                if (widget.setting == null)
                  DropdownButtonFormField<String>(
                    initialValue: _selectedProvider,
                    decoration: const InputDecoration(
                      labelText: 'Provider *',
                      border: OutlineInputBorder(),
                    ),
                    items: IntegrationProviders.providers.map((p) {
                      return DropdownMenuItem(
                        value: p.id,
                        child: Row(
                          children: [
                            Text(p.name),
                            const SizedBox(width: 8),
                            Text(
                              '(${p.category})',
                              style: TextStyle(
                                color: Colors.grey[400],
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                    onChanged: (value) {
                      setState(() {
                        _selectedProvider = value;
                        _configControllers.clear();
                        if (value != null) {
                          final p = IntegrationProviders.getProvider(value)!;
                          for (final field in p.fields) {
                            _configControllers[field.key] =
                                TextEditingController();
                          }
                        }
                      });
                    },
                    validator: (value) => value == null ? 'Required' : null,
                  ),

                if (provider != null) ...[
                  const SizedBox(height: 16),
                  Text(
                    provider.description,
                    style: TextStyle(color: Colors.grey[400], fontSize: 12),
                  ),
                ],

                const SizedBox(height: 16),

                // Name
                TextFormField(
                  controller: _nameController,
                  decoration: const InputDecoration(
                    labelText: 'Name *',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) =>
                      value?.trim().isEmpty ?? true ? 'Required' : null,
                ),

                const SizedBox(height: 16),

                // Description
                TextFormField(
                  controller: _descriptionController,
                  decoration: const InputDecoration(
                    labelText: 'Description',
                    border: OutlineInputBorder(),
                  ),
                  maxLines: 2,
                ),

                const SizedBox(height: 16),

                // Active toggle
                SwitchListTile(
                  title: const Text('Active'),
                  value: _isActive,
                  onChanged: (value) => setState(() => _isActive = value),
                ),

                if (provider != null) ...[
                  const Divider(height: 32),
                  const Text(
                    'Configuration',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 16),

                  // Configuration fields
                  ...provider.fields.map((field) {
                    final controller = _configControllers[field.key]!;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TextFormField(
                            controller: controller,
                            decoration: InputDecoration(
                              labelText:
                                  '${field.label}${field.required ? ' *' : ''}',
                              hintText: field.placeholder,
                              helperText: field.helpText,
                              border: const OutlineInputBorder(),
                            ),
                            obscureText: field.type == 'password',
                            validator: field.required
                                ? (value) => value?.trim().isEmpty ?? true
                                      ? 'Required'
                                      : null
                                : null,
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSaving ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _isSaving ? null : _save,
          style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
          child: _isSaving
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Save'),
        ),
      ],
    );
  }
}

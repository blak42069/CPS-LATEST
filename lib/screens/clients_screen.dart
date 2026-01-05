import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/client_model.dart';
import '../models/user_model.dart';
import '../services/auth_service.dart';
import '../services/client_service.dart';
import '../services/excel_service.dart';
import '../services/user_preferences_service.dart';
import '../services/permission_service.dart';
import '../services/bulk_edit_service.dart';
import '../services/client_merge_service.dart';
import '../models/permission_model_v2.dart';
import '../utils/constants.dart';
import '../utils/helpers.dart';
import '../widgets/app_drawer.dart';
import '../widgets/custom_card.dart';
import '../widgets/loading_indicator.dart';
import '../widgets/navigation_app_bar.dart';
import '../widgets/permission_tooltip.dart';
import 'client_detail_screen.dart';
import '../widgets/confirmation_dialog.dart';
import 'add_client_screen.dart';

class ClientsScreen extends StatefulWidget {
  final void Function(ClientModel)? onClientSelected;

  const ClientsScreen({super.key, this.onClientSelected});

  @override
  State<ClientsScreen> createState() => _ClientsScreenState();
}

class _ClientsScreenState extends State<ClientsScreen> {
  bool _isLoading = true;
  List<ClientModel> _clients = [];
  List<ClientModel> _filteredClients = [];
  String _searchQuery = '';
  UserModel? _currentUser;
  String? _errorMessage;
  int _itemsPerPage = 20; // Default value

  // Multi-select state
  bool _isMultiSelectMode = false;
  final Set<String> _selectedClientIds = {};

  // View mode state
  bool _isGridView = true;

  // Sort mode state
  String _sortMode = 'cc_asc'; // Options: 'cc_asc', 'cc_desc', 'name_asc'

  // Debounce timer for search
  Timer? _searchDebounceTimer;

  @override
  void initState() {
    super.initState();
    _loadData();
    _loadItemsPerPage();
  }

  @override
  void dispose() {
    _searchDebounceTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadItemsPerPage() async {
    try {
      final authService = Provider.of<AuthService>(context, listen: false);
      final currentUser = await authService.getCurrentUser();

      if (currentUser != null) {
        final preferencesService = UserPreferencesService();
        final preferences = await preferencesService.getOrCreatePreferences(
          currentUser.id,
        );

        setState(() {
          _itemsPerPage = preferences.itemsPerPage;
        });
      }
    } catch (e) {
      // If loading preferences fails, keep the default 20
    }
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final authService = Provider.of<AuthService>(context, listen: false);
      final clientService = Provider.of<ClientService>(context, listen: false);

      // Load current user
      final user = await authService.getCurrentUser();

      // Load clients
      final clients = await clientService.getAllClients();

      setState(() {
        _currentUser = user;
        _clients = clients;
        _filteredClients = clients;
        _isLoading = false;
      });

      // Apply initial sorting
      _applySorting();
    } catch (e) {
      setState(() {
        _errorMessage = e.toString();
        _isLoading = false;
      });
    }
  }

  void _filterClients(String query) {
    // Cancel previous timer
    _searchDebounceTimer?.cancel();

    // Update search query immediately for UI feedback
    setState(() {
      _searchQuery = query;
    });

    // Debounce the actual filtering
    _searchDebounceTimer = Timer(const Duration(milliseconds: 300), () {
      if (!mounted) return;

      // Perform filtering without mutating original list
      List<ClientModel> filtered;
      if (query.isEmpty) {
        filtered = List.from(_clients);
      } else {
        final queryLower = query.toLowerCase();
        filtered = _clients.where((client) {
          return client.name.toLowerCase().contains(queryLower) ||
              client.clientCode.toLowerCase().contains(queryLower) ||
              client.address.toLowerCase().contains(queryLower) ||
              client.vatNumber.toLowerCase().contains(queryLower) ||
              client.contactFirstName.toLowerCase().contains(queryLower) ||
              client.contactPhone.toLowerCase().contains(queryLower) ||
              client.contactEmail.toLowerCase().contains(queryLower);
        }).toList();
      }

      // Apply sorting to filtered list (create new sorted list)
      final sorted = _applySortingToList(filtered);

      if (mounted) {
        setState(() {
          _filteredClients = sorted;
        });
      }
    });
  }

  List<ClientModel> _applySortingToList(List<ClientModel> list) {
    // Create a new sorted list instead of mutating
    final sorted = List<ClientModel>.from(list);
    switch (_sortMode) {
      case 'cc_asc':
        sorted.sort((a, b) => a.clientCode.compareTo(b.clientCode));
        break;
      case 'cc_desc':
        sorted.sort((a, b) => b.clientCode.compareTo(a.clientCode));
        break;
      case 'name_asc':
        sorted.sort(
          (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
        );
        break;
    }
    return sorted;
  }

  void _applySorting() {
    if (!mounted) return;
    setState(() {
      _filteredClients = _applySortingToList(_filteredClients);
    });
  }

  void _changeSortMode(String mode) {
    setState(() {
      _sortMode = mode;
      _applySorting();
    });
  }

  Future<void> _importClientsFromExcel() async {
    // Check permission
    final permissionService = PermissionService();
    final canImport = await permissionService.hasPermission(
      Permission.importClients,
    );
    if (!canImport) {
      if (mounted) {
        Helpers.showErrorSnackbar(context, 'No permission to import clients');
      }
      return;
    }

    if (!mounted) return;

    try {
      // Show confirmation dialog
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          backgroundColor: Colors.grey[900],
          title: const Row(
            children: [
              Icon(Icons.upload_file, color: Colors.orange),
              SizedBox(width: 12),
              Text('Import Clients', style: TextStyle(color: Colors.white)),
            ],
          ),
          content: const Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Import clients from Excel/CSV file',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              SizedBox(height: 16),
              Text(
                'Required columns:',
                style: TextStyle(color: Colors.white70),
              ),
              Text(
                '• Company Name (required)',
                style: TextStyle(color: Colors.white70),
              ),
              Text(
                '• Location/Address (required)',
                style: TextStyle(color: Colors.white70),
              ),
              Text('• VAT Number', style: TextStyle(color: Colors.white70)),
              Text('• Contact Person', style: TextStyle(color: Colors.white70)),
              Text('• Mobile No', style: TextStyle(color: Colors.white70)),
              Text('• Email Address', style: TextStyle(color: Colors.white70)),
              Text('• Credit Limit', style: TextStyle(color: Colors.white70)),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(context).pop(true),
              style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
              child: const Text('Select File'),
            ),
          ],
        ),
      );

      if (confirmed != true) return;

      // Import clients
      final importedClients = await ExcelService.importClientsFromExcel();

      if (importedClients.isEmpty) {
        if (mounted) {
          Helpers.showErrorSnackbar(context, 'No valid clients found in file');
        }
        return;
      }

      if (!mounted) return;

      // Save clients to database
      final clientService = Provider.of<ClientService>(context, listen: false);
      int successCount = 0;
      int failCount = 0;

      for (final client in importedClients) {
        try {
          await clientService.addClient(client);
          successCount++;
        } catch (e) {
          failCount++;
        }
      }

      // Reload data
      await _loadData();

      if (mounted) {
        if (failCount == 0) {
          Helpers.showSuccessSnackbar(
            context,
            'Successfully imported $successCount clients',
          );
        } else {
          Helpers.showSuccessSnackbar(
            context,
            'Imported $successCount clients ($failCount failed)',
          );
        }
      }
    } catch (e) {
      if (mounted) {
        Helpers.showErrorSnackbar(
          context,
          'Error importing clients: ${e.toString()}',
        );
      }
    }
  }

  Future<void> _exportClientsToExcel() async {
    // Check permission
    final permissionService = PermissionService();
    final canExport = await permissionService.hasPermission(
      Permission.exportClients,
    );
    if (!canExport) {
      if (mounted) {
        Helpers.showErrorSnackbar(context, 'No permission to export clients');
      }
      return;
    }

    if (!mounted) return;

    try {
      if (_filteredClients.isEmpty) {
        Helpers.showErrorSnackbar(context, 'No clients to export');
        return;
      }

      await ExcelService.exportClientsToExcel(_filteredClients);

      if (mounted) {
        Helpers.showSuccessSnackbar(context, 'Clients exported successfully');
      }
    } catch (e) {
      if (mounted) {
        Helpers.showErrorSnackbar(
          context,
          'Error exporting clients: ${e.toString()}',
        );
      }
    }
  }

  void _toggleMultiSelectMode() {
    setState(() {
      _isMultiSelectMode = !_isMultiSelectMode;
      if (!_isMultiSelectMode) {
        _selectedClientIds.clear();
      }
    });
  }

  void _toggleClientSelection(String clientId) {
    setState(() {
      if (_selectedClientIds.contains(clientId)) {
        _selectedClientIds.remove(clientId);
      } else {
        _selectedClientIds.add(clientId);
      }
    });
  }

  Future<void> _bulkDeleteClients() async {
    // Check permission - bulk delete clients permission was removed
    // Users can still delete individual clients with deleteClient permission
    final permissionService = PermissionService();
    final canDelete = await permissionService.hasPermission(
      Permission.deleteClient,
    );
    if (!canDelete) {
      if (mounted) {
        Helpers.showErrorSnackbar(
          context,
          'No permission to delete clients',
        );
      }
      return;
    }

    if (!mounted) return;

    if (_selectedClientIds.isEmpty) {
      Helpers.showErrorSnackbar(context, 'No clients selected');
      return;
    }

    final confirmed = await ConfirmationDialog.show(
      context,
      title: 'Delete Clients',
      message:
          'Are you sure you want to delete ${_selectedClientIds.length} selected client(s)? This action cannot be undone.',
      confirmText: 'Delete',
      cancelText: 'Cancel',
      isDangerous: true,
      icon: Icons.delete_forever,
    );

    if (!confirmed) return;

    if (!mounted) return;
    final clientService = Provider.of<ClientService>(context, listen: false);

    try {
      final result = await clientService.bulkDeleteClients(
        _selectedClientIds.toList(),
      );
      final successCount = result['success'] ?? 0;
      final failCount = result['failed'] ?? 0;

      setState(() {
        _clients.removeWhere(
          (client) => _selectedClientIds.contains(client.id),
        );
        _filterClients(_searchQuery);
        _selectedClientIds.clear();
        _isMultiSelectMode = false;
      });

      if (mounted) {
        if (failCount == 0) {
          Helpers.showSuccessSnackbar(
            context,
            'Successfully deleted $successCount client(s)',
          );
        } else {
          Helpers.showErrorSnackbar(
            context,
            'Deleted $successCount client(s), failed to delete $failCount client(s)',
          );
        }
      }
    } catch (e) {
      if (mounted) {
        Helpers.showErrorSnackbar(
          context,
          'Error deleting clients: ${e.toString()}',
        );
      }
    }
  }

  Future<void> _bulkEditClients() async {
    // Check permission - bulk edit clients permission was removed
    // Users can still edit individual clients with editClient permission
    final permissionService = PermissionService();
    final canEdit = await permissionService.hasPermission(
      Permission.editClient,
    );
    if (!canEdit) {
      if (mounted) {
        Helpers.showErrorSnackbar(
          context,
          'No permission to edit clients',
        );
      }
      return;
    }

    if (!mounted) return;

    if (_selectedClientIds.isEmpty) {
      Helpers.showErrorSnackbar(context, 'No clients selected');
      return;
    }

    await _showBulkEditClientsDialog();
  }

  Future<void> _showBulkEditClientsDialog() async {
    final formKey = GlobalKey<FormState>();
    final textController = TextEditingController();
    String? selectedField;
    bool showPreview = false;
    List<ClientModel> previewClients = [];

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: Colors.grey[900],
          title: Row(
            children: [
              const Icon(Icons.edit, color: Colors.orange),
              const SizedBox(width: 12),
              Text(
                'Bulk Edit ${_selectedClientIds.length} Clients',
                style: const TextStyle(color: Colors.white),
              ),
            ],
          ),
          content: SizedBox(
            width: 600,
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Field Selection
                    const Text(
                      'Select field to edit:',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: selectedField,
                      dropdownColor: Colors.grey[850],
                      style: const TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: Colors.grey[850],
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide.none,
                        ),
                        hintText: 'Choose field',
                        hintStyle: TextStyle(color: Colors.grey[400]),
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'contact_person',
                          child: Text('Contact Person'),
                        ),
                        DropdownMenuItem(value: 'email', child: Text('Email')),
                        DropdownMenuItem(value: 'phone', child: Text('Phone')),
                        DropdownMenuItem(
                          value: 'address',
                          child: Text('Address'),
                        ),
                        DropdownMenuItem(value: 'city', child: Text('City')),
                        DropdownMenuItem(
                          value: 'province',
                          child: Text('Province'),
                        ),
                        DropdownMenuItem(
                          value: 'postal_code',
                          child: Text('Postal Code'),
                        ),
                        DropdownMenuItem(
                          value: 'credit_limit',
                          child: Text('Credit Limit'),
                        ),
                        DropdownMenuItem(
                          value: 'credit_limit_enabled',
                          child: Text('Enable/Disable Credit Limit'),
                        ),
                        DropdownMenuItem(
                          value: 'is_active',
                          child: Text('Active Status'),
                        ),
                      ],
                      onChanged: (value) {
                        setDialogState(() {
                          selectedField = value;
                          textController.clear();
                          showPreview = false;
                        });
                      },
                      validator: (value) {
                        if (value == null) {
                          return 'Please select a field';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 20),

                    // Value Input
                    if (selectedField != null) ...[
                      if (selectedField == 'credit_limit_enabled' ||
                          selectedField == 'is_active') ...[
                        const Text(
                          'Select Value:',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 12),
                        DropdownButtonFormField<String>(
                          dropdownColor: Colors.grey[850],
                          style: const TextStyle(color: Colors.white),
                          decoration: InputDecoration(
                            filled: true,
                            fillColor: Colors.grey[850],
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: BorderSide.none,
                            ),
                            hintText: 'Choose value',
                            hintStyle: TextStyle(color: Colors.grey[400]),
                          ),
                          items: const [
                            DropdownMenuItem(
                              value: 'true',
                              child: Text('Yes / Enabled / Active'),
                            ),
                            DropdownMenuItem(
                              value: 'false',
                              child: Text('No / Disabled / Inactive'),
                            ),
                          ],
                          onChanged: (value) {
                            textController.text = value ?? '';
                          },
                          validator: (value) {
                            if (value == null) {
                              return 'Please select a value';
                            }
                            return null;
                          },
                        ),
                      ] else ...[
                        TextFormField(
                          controller: textController,
                          style: const TextStyle(color: Colors.white),
                          keyboardType: selectedField == 'credit_limit'
                              ? TextInputType.number
                              : selectedField == 'email'
                              ? TextInputType.emailAddress
                              : selectedField == 'phone'
                              ? TextInputType.phone
                              : TextInputType.text,
                          decoration: InputDecoration(
                            labelText: _getFieldLabel(selectedField ?? ''),
                            labelStyle: const TextStyle(color: Colors.white70),
                            hintText: _getFieldHint(selectedField ?? ''),
                            hintStyle: TextStyle(color: Colors.grey[400]),
                            filled: true,
                            fillColor: Colors.grey[850],
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: BorderSide.none,
                            ),
                          ),
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'Please enter a value';
                            }
                            // Validate credit limit
                            if (selectedField == 'credit_limit') {
                              if (double.tryParse(value) == null) {
                                return 'Please enter a valid number';
                              }
                              if (double.parse(value) < 0) {
                                return 'Credit limit cannot be negative';
                              }
                            }
                            // Validate email
                            if (selectedField == 'email' &&
                                !value.contains('@')) {
                              return 'Please enter a valid email';
                            }
                            return null;
                          },
                        ),
                      ],
                      const SizedBox(height: 16),

                      // Preview Button
                      ElevatedButton.icon(
                        onPressed: () {
                          if (!formKey.currentState!.validate()) return;

                          setDialogState(() {
                            showPreview = true;
                            previewClients = _clients
                                .where((c) => _selectedClientIds.contains(c.id))
                                .take(10)
                                .toList();
                          });
                        },
                        icon: const Icon(Icons.preview),
                        label: const Text('Preview Changes'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.blue[700],
                          foregroundColor: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],

                    // Preview Section
                    if (showPreview && previewClients.isNotEmpty) ...[
                      const Divider(color: Colors.white24),
                      const SizedBox(height: 12),
                      const Text(
                        'Preview:',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        constraints: const BoxConstraints(maxHeight: 300),
                        decoration: BoxDecoration(
                          color: Colors.grey[850],
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: SingleChildScrollView(
                          child: Column(
                            children: previewClients.map((client) {
                              String currentValue = _getCurrentFieldValue(
                                client,
                                selectedField!,
                              );
                              String newValue = _getNewFieldValue(
                                selectedField!,
                                textController.text,
                              );

                              return Container(
                                padding: const EdgeInsets.all(12),
                                margin: const EdgeInsets.only(bottom: 8),
                                decoration: BoxDecoration(
                                  color: Colors.grey[800],
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      flex: 2,
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            client.name,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontWeight: FontWeight.bold,
                                              fontSize: 13,
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          Text(
                                            client.clientCode,
                                            style: const TextStyle(
                                              color: Colors.white54,
                                              fontSize: 11,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      flex: 3,
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              const Text(
                                                'Current: ',
                                                style: TextStyle(
                                                  color: Colors.white54,
                                                  fontSize: 11,
                                                ),
                                              ),
                                              Expanded(
                                                child: Text(
                                                  currentValue,
                                                  style: const TextStyle(
                                                    color: Colors.white70,
                                                    fontSize: 11,
                                                  ),
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 4),
                                          Row(
                                            children: [
                                              const Text(
                                                'New: ',
                                                style: TextStyle(
                                                  color: Colors.white54,
                                                  fontSize: 11,
                                                ),
                                              ),
                                              Expanded(
                                                child: Text(
                                                  newValue,
                                                  style: const TextStyle(
                                                    color: Colors.green,
                                                    fontSize: 11,
                                                  ),
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ),
                      if (_selectedClientIds.length > 10)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            'Showing 10 of ${_selectedClientIds.length} clients',
                            style: const TextStyle(
                              color: Colors.white54,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      const SizedBox(height: 12),
                    ],
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text(
                'Cancel',
                style: TextStyle(color: Colors.white70),
              ),
            ),
            ElevatedButton(
              onPressed: () {
                if (formKey.currentState!.validate()) {
                  Navigator.pop(context, {
                    'field': selectedField,
                    'value': textController.text,
                  });
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppConstants.primaryColor,
                foregroundColor: Colors.white,
              ),
              child: const Text('Apply Changes'),
            ),
          ],
        ),
      ),
    );

    if (result == null || !mounted) return;

    // Apply changes using BulkEditService
    await _applyBulkEditClients(result);
  }

  Future<void> _applyBulkEditClients(Map<String, dynamic> result) async {
    final field = result['field'] as String;
    final value = result['value'] as String;
    final bulkEditService = BulkEditService();

    try {
      // Show progress indicator
      if (mounted) {
        showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (context) => const Center(
            child: Card(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 16),
                    Text('Updating clients...'),
                  ],
                ),
              ),
            ),
          ),
        );
      }

      Map<String, int> updateResult;

      // Build update parameters based on field
      switch (field) {
        case 'contact_person':
          updateResult = await bulkEditService.bulkEditClients(
            clientIds: _selectedClientIds.toList(),
            contactPerson: value,
          );
          break;
        case 'email':
          updateResult = await bulkEditService.bulkEditClients(
            clientIds: _selectedClientIds.toList(),
            email: value,
          );
          break;
        case 'phone':
          updateResult = await bulkEditService.bulkEditClients(
            clientIds: _selectedClientIds.toList(),
            phone: value,
          );
          break;
        case 'address':
          updateResult = await bulkEditService.bulkEditClients(
            clientIds: _selectedClientIds.toList(),
            address: value,
          );
          break;
        case 'city':
          updateResult = await bulkEditService.bulkEditClients(
            clientIds: _selectedClientIds.toList(),
            city: value,
          );
          break;
        case 'province':
          updateResult = await bulkEditService.bulkEditClients(
            clientIds: _selectedClientIds.toList(),
            province: value,
          );
          break;
        case 'postal_code':
          updateResult = await bulkEditService.bulkEditClients(
            clientIds: _selectedClientIds.toList(),
            postalCode: value,
          );
          break;
        case 'credit_limit':
          updateResult = await bulkEditService.bulkEditClients(
            clientIds: _selectedClientIds.toList(),
            creditLimit: double.parse(value),
          );
          break;
        case 'credit_limit_enabled':
          updateResult = await bulkEditService.bulkEditClients(
            clientIds: _selectedClientIds.toList(),
            creditLimitEnabled: value == 'true',
          );
          break;
        case 'is_active':
          updateResult = await bulkEditService.bulkEditClients(
            clientIds: _selectedClientIds.toList(),
            isActive: value == 'true',
          );
          break;
        default:
          throw Exception('Unknown field: $field');
      }

      // Close progress dialog
      if (mounted) {
        Navigator.pop(context);
      }

      final successCount = updateResult['success'] ?? 0;
      final failCount = updateResult['failed'] ?? 0;

      // Reload data
      await _loadData();

      setState(() {
        _selectedClientIds.clear();
        _isMultiSelectMode = false;
      });

      if (mounted) {
        if (failCount == 0) {
          Helpers.showSuccessSnackbar(
            context,
            'Successfully updated $successCount client(s)',
          );
        } else {
          Helpers.showErrorSnackbar(
            context,
            'Updated $successCount client(s), failed to update $failCount client(s)',
          );
        }
      }
    } catch (e) {
      // Close progress dialog if open
      if (mounted && Navigator.canPop(context)) {
        Navigator.pop(context);
      }

      if (mounted) {
        Helpers.showErrorSnackbar(
          context,
          'Error updating clients: ${e.toString()}',
        );
      }
    }
  }

  String _getCurrentFieldValue(ClientModel client, String field) {
    switch (field) {
      case 'contact_person':
        return '${client.contactFirstName} ${client.contactLastName}'.trim();
      case 'email':
        return client.contactEmail;
      case 'phone':
        return client.contactPhone;
      case 'address':
        return client.address;
      case 'city':
        return client.city.isEmpty ? 'Not set' : client.city;
      case 'province':
        return client.province.isEmpty ? 'Not set' : client.province;
      case 'postal_code':
        return client.postalCode.isEmpty ? 'Not set' : client.postalCode;
      case 'credit_limit':
        return 'R${client.creditLimit.toStringAsFixed(2)}';
      case 'credit_limit_enabled':
        return client.creditLimitEnabled ? 'Enabled' : 'Disabled';
      case 'is_active':
        return client.isActive ? 'Active' : 'Inactive';
      default:
        return 'N/A';
    }
  }

  String _getNewFieldValue(String field, String value) {
    if (field == 'credit_limit') {
      return 'R${double.parse(value).toStringAsFixed(2)}';
    } else if (field == 'credit_limit_enabled' || field == 'is_active') {
      return value == 'true' ? 'Enabled/Active' : 'Disabled/Inactive';
    }
    return value;
  }

  String _getFieldHint(String field) {
    switch (field) {
      case 'contact_person':
        return 'Enter contact person name';
      case 'email':
        return 'Enter email address';
      case 'phone':
        return 'Enter phone number';
      case 'address':
        return 'Enter address';
      case 'city':
        return 'Enter city';
      case 'province':
        return 'Enter province';
      case 'postal_code':
        return 'Enter postal code';
      case 'credit_limit':
        return 'Enter credit limit (e.g., 50000)';
      default:
        return 'Enter value';
    }
  }

  String _getFieldLabel(String field) {
    switch (field) {
      case 'address':
        return 'Location/Address';
      case 'vat_number':
        return 'VAT Number';
      case 'credit_limit':
        return 'Credit Limit';
      case 'contact_phone':
        return 'Contact Phone';
      case 'contact_email':
        return 'Contact Email';
      default:
        return 'Value';
    }
  }

  Future<void> _mergeClients() async {
    // Check permission
    final permissionService = PermissionService();
    final canMerge = await permissionService.hasPermission(
      Permission.mergeClients,
    );

    if (!mounted) return;

    if (!canMerge) {
      Helpers.showErrorSnackbar(context, 'No permission to merge clients');
      return;
    }

    if (_selectedClientIds.length < 2) {
      Helpers.showErrorSnackbar(
        context,
        'Please select at least 2 clients to merge',
      );
      return;
    }

    // Get selected clients
    final selectedClients = _clients
        .where((c) => _selectedClientIds.contains(c.id))
        .toList();

    // Show merge dialog to select primary client
    final primaryClient = await showDialog<ClientModel>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.grey[900],
        title: const Text(
          'Merge Clients',
          style: TextStyle(color: Colors.white),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Select the primary client to keep:',
                style: TextStyle(color: Colors.white70, fontSize: 14),
              ),
              const SizedBox(height: 16),
              const Text(
                'All other selected clients will be merged into this one and then deleted.',
                style: TextStyle(color: Colors.orange, fontSize: 12),
              ),
              const SizedBox(height: 16),
              ...selectedClients.map(
                (client) => Card(
                  color: Colors.grey[850],
                  child: ListTile(
                    title: Text(
                      client.name,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    subtitle: Text(
                      'CC: ${client.clientCode}\n${client.address}',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                      ),
                    ),
                    trailing: const Icon(
                      Icons.arrow_forward,
                      color: Colors.white,
                    ),
                    onTap: () => Navigator.pop(context, client),
                  ),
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
        ],
      ),
    );

    if (primaryClient == null || !mounted) return;

    // Confirm merge
    final confirmed = await ConfirmationDialog.show(
      context,
      title: 'Confirm Merge',
      message:
          'Are you sure you want to merge ${_selectedClientIds.length - 1} client(s) into "${primaryClient.name}"?\n\nThis will:\n• Keep "${primaryClient.name}"\n• Delete the other selected clients\n• This action cannot be undone',
      confirmText: 'Merge',
      cancelText: 'Cancel',
      isDangerous: true,
      icon: Icons.merge,
    );

    if (!confirmed || !mounted) return;

    setState(() {
      _isLoading = true;
    });

    final mergeService = ClientMergeService();

    try {
      // Get IDs of clients to merge (all except primary)
      final clientsToMerge = _selectedClientIds
          .where((id) => id != primaryClient.id)
          .toList();

      int successCount = 0;
      int failCount = 0;
      ClientModel? mergedClient = primaryClient;

      // Merge each client into the primary client sequentially
      for (final clientId in clientsToMerge) {
        try {
          mergedClient = await mergeService.mergeClients(
            primaryClientId: mergedClient!.id,
            secondaryClientId: clientId,
            fieldPreferences: null, // Use primary client's fields by default
          );
          successCount++;
        } catch (e) {
          failCount++;
          debugPrint('Error merging client $clientId: $e');
        }
      }

      // Reload clients list
      await _loadData();

      setState(() {
        _selectedClientIds.clear();
        _isMultiSelectMode = false;
        _isLoading = false;
      });

      if (mounted) {
        if (failCount == 0) {
          Helpers.showSuccessSnackbar(
            context,
            'Successfully merged $successCount client(s) into "${primaryClient.name}"',
          );
        } else {
          Helpers.showErrorSnackbar(
            context,
            'Merged $successCount client(s), failed to merge $failCount client(s)',
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
        Helpers.showErrorSnackbar(
          context,
          'Error merging clients: ${e.toString()}',
        );
      }
    }
  }

  Future<void> _deleteClient(ClientModel client) async {
    // Check permission
    final permissionService = PermissionService();
    final canDelete = await permissionService.hasPermission(
      Permission.deleteClient,
    );

    if (!mounted) return;

    if (!canDelete) {
      Helpers.showErrorSnackbar(context, 'No permission to delete clients');
      return;
    }

    try {
      final clientService = Provider.of<ClientService>(context, listen: false);
      await clientService.deleteClient(client.id);

      setState(() {
        _clients.removeWhere((c) => c.id == client.id);
        _filterClients(_searchQuery); // Refresh filtered list
      });

      if (mounted) {
        Helpers.showSuccessSnackbar(context, 'Client deleted successfully');
      }
    } catch (e) {
      if (mounted) {
        Helpers.showErrorSnackbar(
          context,
          'Error deleting client: ${e.toString()}',
        );
      }
    }
  }

  Future<void> _showDeleteConfirmation(ClientModel client) async {
    final confirmed = await ConfirmationDialog.showDeleteConfirmation(
      context,
      itemName: client.name,
      additionalMessage:
          'Are you sure you want to delete "${client.name}"? This action cannot be undone.',
    );

    if (confirmed && mounted) {
      _deleteClient(client);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: LoadingIndicator(message: 'Loading clients...'),
      );
    }

    return Scaffold(
      appBar: NavigationAppBar(
        title: 'Clients',
        currentScreen: 'clients',
        actions: [
          // Refresh button
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white),
            onPressed: () async {
              // Force reload by clearing cache
              await _loadData();
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Clients refreshed'),
                  duration: Duration(seconds: 1),
                ),
              );
            },
            tooltip: 'Refresh Clients',
          ),
          // Sort menu
          PopupMenuButton<String>(
            icon: const Icon(Icons.sort, color: Colors.white),
            tooltip: 'Sort Clients',
            onSelected: _changeSortMode,
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 'cc_asc',
                child: Row(
                  children: [
                    Icon(
                      Icons.arrow_upward,
                      size: 18,
                      color: _sortMode == 'cc_asc'
                          ? AppConstants.primaryColor
                          : Colors.white70,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'CC Number (Low to High)',
                      style: TextStyle(
                        color: _sortMode == 'cc_asc'
                            ? AppConstants.primaryColor
                            : Colors.white,
                        fontWeight: _sortMode == 'cc_asc'
                            ? FontWeight.bold
                            : FontWeight.normal,
                      ),
                    ),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'cc_desc',
                child: Row(
                  children: [
                    Icon(
                      Icons.arrow_downward,
                      size: 18,
                      color: _sortMode == 'cc_desc'
                          ? AppConstants.primaryColor
                          : Colors.white70,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'CC Number (High to Low)',
                      style: TextStyle(
                        color: _sortMode == 'cc_desc'
                            ? AppConstants.primaryColor
                            : Colors.white,
                        fontWeight: _sortMode == 'cc_desc'
                            ? FontWeight.bold
                            : FontWeight.normal,
                      ),
                    ),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'name_asc',
                child: Row(
                  children: [
                    Icon(
                      Icons.sort_by_alpha,
                      size: 18,
                      color: _sortMode == 'name_asc'
                          ? AppConstants.primaryColor
                          : Colors.white70,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Name (A to Z)',
                      style: TextStyle(
                        color: _sortMode == 'name_asc'
                            ? AppConstants.primaryColor
                            : Colors.white,
                        fontWeight: _sortMode == 'name_asc'
                            ? FontWeight.bold
                            : FontWeight.normal,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (_isMultiSelectMode) ...[
            IconButton(
              icon: const Icon(Icons.merge, color: Colors.white),
              onPressed: _selectedClientIds.length >= 2 ? _mergeClients : null,
              tooltip: 'Merge Selected (${_selectedClientIds.length})',
            ),
            IconButton(
              icon: const Icon(Icons.edit, color: Colors.white),
              onPressed: _bulkEditClients,
              tooltip: 'Edit Selected (${_selectedClientIds.length})',
            ),
            IconButton(
              icon: const Icon(Icons.delete, color: Colors.white),
              onPressed: _bulkDeleteClients,
              tooltip: 'Delete Selected (${_selectedClientIds.length})',
            ),
            IconButton(
              icon: const Icon(Icons.close, color: Colors.white),
              onPressed: _toggleMultiSelectMode,
              tooltip: 'Cancel Selection',
            ),
          ] else ...[
            IconButton(
              icon: Icon(
                _isGridView ? Icons.view_list : Icons.grid_view,
                color: Colors.white,
              ),
              onPressed: () {
                setState(() {
                  _isGridView = !_isGridView;
                });
              },
              tooltip: _isGridView
                  ? 'Switch to List View'
                  : 'Switch to Grid View',
            ),
            IconButton(
              icon: const Icon(Icons.checklist, color: Colors.white),
              onPressed: _toggleMultiSelectMode,
              tooltip: 'Multi-Select Mode',
            ),
          ],
        ],
      ),
      drawer: AppDrawer(currentUser: _currentUser, currentScreen: 'clients'),
      floatingActionButton: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          PermissionTooltip(
            userId: _currentUser?.id,
            requiredPermission: Permission.importClients,
            child: FloatingActionButton(
              heroTag: 'import_clients',
              onPressed: _importClientsFromExcel,
              tooltip: 'Import Clients from Excel',
              backgroundColor: const Color(0xFFFF9800), // Orange color
              child: const Icon(Icons.upload),
            ),
          ),
          const SizedBox(height: 16),
          PermissionTooltip(
            userId: _currentUser?.id,
            requiredPermission: Permission.exportClients,
            child: FloatingActionButton(
              heroTag: 'export_clients',
              onPressed: _exportClientsToExcel,
              tooltip: 'Export Clients to Excel',
              backgroundColor: const Color(0xFF4CAF50), // Green color
              child: const Icon(Icons.download),
            ),
          ),
          const SizedBox(height: 16),
          PermissionTooltip(
            userId: _currentUser?.id,
            requiredPermission: Permission.createClient,
            child: FloatingActionButton(
              heroTag: 'add_client',
              onPressed: () async {
                final result = await Navigator.push<ClientModel>(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const AddClientScreen(),
                  ),
                );

                if (result != null) {
                  // Reload all clients from database to get the complete data with generated client code
                  await _loadData();
                }
              },
              backgroundColor: AppConstants.primaryColor,
              tooltip: 'Add New Client',
              child: const Icon(Icons.add),
            ),
          ),
        ],
      ),
      body: Stack(
        children: [
          SizedBox.expand(
            child: Container(
              decoration: BoxDecoration(
                image: DecorationImage(
                  image: AssetImage(AppConstants.coverPath),
                  fit: BoxFit.cover,
                  colorFilter: ColorFilter.mode(
                    Colors.black.withValues(
                      alpha: 150,
                    ), // Match login screen darkness
                    BlendMode.darken,
                  ),
                ),
              ),
            ),
          ),
          Column(
            children: [
              // Search Bar
              Padding(
                padding: const EdgeInsets.fromLTRB(16.0, 60, 16.0, 16.0),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.15 * 255),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.2 * 255),
                          width: 1.5,
                        ),
                      ),
                      child: TextField(
                        decoration: InputDecoration(
                          hintText: 'Search clients...',
                          hintStyle: TextStyle(
                            color: Colors.white.withValues(alpha: 0.7 * 255),
                          ),
                          prefixIcon: const Icon(
                            Icons.search,
                            color: Colors.white,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide.none,
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            vertical: 16,
                            horizontal: 16,
                          ),
                        ),
                        style: const TextStyle(color: Colors.white),
                        onChanged: _filterClients,
                      ),
                    ),
                  ),
                ),
              ),

              // Error Message
              if (_errorMessage != null)
                Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.red.withValues(alpha: 0.2 * 255),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: Colors.red.withValues(alpha: 0.5 * 255),
                      ),
                    ),
                    child: Text(
                      _errorMessage!,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),

              // Clients List
              Expanded(
                child: _filteredClients.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.people_outline,
                              size: 64,
                              color: Colors.white.withValues(alpha: 0.6 * 255),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'No clients found',
                              style: TextStyle(
                                fontSize: 18,
                                color: Colors.white.withValues(
                                  alpha: 0.8 * 255,
                                ),
                              ),
                            ),
                          ],
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: _loadData,
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            // Determine if we should use grid layout
                            final useGridLayout = constraints.maxWidth >= 900;

                            // Limit clients based on user preference
                            final displayedClients = _filteredClients
                                .take(_itemsPerPage)
                                .toList();
                            final hasMore =
                                _filteredClients.length > _itemsPerPage;

                            if (useGridLayout && _isGridView) {
                              // Grid layout for larger screens
                              return Column(
                                children: [
                                  if (hasMore)
                                    Padding(
                                      padding: const EdgeInsets.all(16),
                                      child: Text(
                                        'Showing ${displayedClients.length} of ${_filteredClients.length} clients',
                                        style: const TextStyle(
                                          color: Colors.white70,
                                          fontSize: 14,
                                        ),
                                      ),
                                    ),
                                  Expanded(
                                    child: GridView.builder(
                                      padding: const EdgeInsets.all(16),
                                      gridDelegate:
                                          SliverGridDelegateWithMaxCrossAxisExtent(
                                            maxCrossAxisExtent: 450,
                                            crossAxisSpacing: 16,
                                            mainAxisSpacing: 16,
                                            childAspectRatio:
                                                2.0, // Reduced from 2.5 to 2.0 to give more height
                                          ),
                                      itemCount: displayedClients.length,
                                      itemBuilder: (context, index) {
                                        final client = displayedClients[index];
                                        return CustomCard(
                                          useGlassmorphism: true,
                                          padding: const EdgeInsets.all(10),
                                          onTap: widget.onClientSelected != null
                                              ? () {
                                                  widget.onClientSelected!(
                                                    client,
                                                  );
                                                  Navigator.pop(
                                                    context,
                                                    client,
                                                  );
                                                }
                                              : () async {
                                                  final result =
                                                      await Navigator.push<
                                                        dynamic
                                                      >(
                                                        context,
                                                        MaterialPageRoute<
                                                          dynamic
                                                        >(
                                                          builder: (context) =>
                                                              ClientDetailScreen(
                                                                client: client,
                                                              ),
                                                        ),
                                                      );

                                                  // If client was edited, reload all clients
                                                  if (result != null &&
                                                      mounted) {
                                                    await _loadData();
                                                  }
                                                },
                                          child: _buildClientCard(client),
                                        );
                                      },
                                    ),
                                  ),
                                ],
                              );
                            } else {
                              // List layout for smaller screens
                              return Column(
                                children: [
                                  if (hasMore)
                                    Padding(
                                      padding: const EdgeInsets.all(16),
                                      child: Text(
                                        'Showing ${displayedClients.length} of ${_filteredClients.length} clients',
                                        style: const TextStyle(
                                          color: Colors.white70,
                                          fontSize: 14,
                                        ),
                                      ),
                                    ),
                                  Expanded(
                                    child: ListView.builder(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 16,
                                        vertical: 12,
                                      ),
                                      itemCount: displayedClients.length,
                                      itemBuilder: (context, index) {
                                        final client = displayedClients[index];
                                        final isSelected = _selectedClientIds
                                            .contains(client.id);
                                        return Align(
                                          alignment: Alignment.center,
                                          child: GestureDetector(
                                            onTap: _isMultiSelectMode
                                                ? () => _toggleClientSelection(
                                                    client.id,
                                                  )
                                                : (widget.onClientSelected !=
                                                          null
                                                      ? () {
                                                          widget
                                                              .onClientSelected!(
                                                            client,
                                                          );
                                                          Navigator.pop(
                                                            context,
                                                            client,
                                                          );
                                                        }
                                                      : () async {
                                                          final result =
                                                              await Navigator.push<
                                                                dynamic
                                                              >(
                                                                context,
                                                                MaterialPageRoute<
                                                                  dynamic
                                                                >(
                                                                  builder:
                                                                      (
                                                                        context,
                                                                      ) => ClientDetailScreen(
                                                                        client:
                                                                            client,
                                                                      ),
                                                                ),
                                                              );

                                                          // If client was edited, reload all clients
                                                          if (result != null &&
                                                              mounted) {
                                                            await _loadData();
                                                          }
                                                        }),
                                            child: CustomCard(
                                              useGlassmorphism: true,
                                              margin: const EdgeInsets.only(
                                                bottom: 30,
                                              ),
                                              padding: const EdgeInsets.all(12),
                                              width: 1200,
                                              height: 225,
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Row(
                                                    children: [
                                                      if (_isMultiSelectMode)
                                                        Padding(
                                                          padding:
                                                              const EdgeInsets.only(
                                                                right: 8,
                                                              ),
                                                          child: Checkbox(
                                                            value: isSelected,
                                                            onChanged: (_) =>
                                                                _toggleClientSelection(
                                                                  client.id,
                                                                ),
                                                            activeColor:
                                                                AppConstants
                                                                    .primaryColor,
                                                          ),
                                                        ),
                                                      CircleAvatar(
                                                        radius: 18,
                                                        backgroundColor:
                                                            AppConstants
                                                                .primaryColor,
                                                        child: const Icon(
                                                          Icons.business,
                                                          color: Colors.white,
                                                          size: 18,
                                                        ),
                                                      ),
                                                      const SizedBox(width: 12),
                                                      Expanded(
                                                        child: Row(
                                                          children: [
                                                            Flexible(
                                                              child: Text(
                                                                client.name,
                                                                style: const TextStyle(
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .bold,
                                                                  fontSize: 15,
                                                                  color: Colors
                                                                      .white,
                                                                ),
                                                                maxLines: 1,
                                                                overflow:
                                                                    TextOverflow
                                                                        .ellipsis,
                                                              ),
                                                            ),
                                                            if (client
                                                                .clientCode
                                                                .isNotEmpty) ...[
                                                              const SizedBox(
                                                                width: 8,
                                                              ),
                                                              Container(
                                                                padding:
                                                                    const EdgeInsets.symmetric(
                                                                      horizontal:
                                                                          8,
                                                                      vertical:
                                                                          2,
                                                                    ),
                                                                decoration: BoxDecoration(
                                                                  color: AppConstants
                                                                      .primaryColor
                                                                      .withValues(
                                                                        alpha:
                                                                            0.25 *
                                                                            255,
                                                                      ),
                                                                  borderRadius:
                                                                      BorderRadius.circular(
                                                                        4,
                                                                      ),
                                                                  border: Border.all(
                                                                    color: AppConstants
                                                                        .primaryColor,
                                                                    width: 1,
                                                                  ),
                                                                ),
                                                                child: Text(
                                                                  client
                                                                      .clientCode,
                                                                  style: const TextStyle(
                                                                    color: Colors
                                                                        .white,
                                                                    fontSize:
                                                                        11,
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .bold,
                                                                  ),
                                                                ),
                                                              ),
                                                            ],
                                                          ],
                                                        ),
                                                      ),
                                                      if (widget
                                                              .onClientSelected ==
                                                          null)
                                                        IconButton(
                                                          icon: const Icon(
                                                            Icons.delete,
                                                          ),
                                                          color: Colors.red,
                                                          onPressed: () =>
                                                              _showDeleteConfirmation(
                                                                client,
                                                              ),
                                                        ),
                                                    ],
                                                  ),
                                                  const SizedBox(height: 8),
                                                  Divider(
                                                    color: Colors.white
                                                        .withValues(
                                                          alpha: 0.2 * 255,
                                                        ),
                                                    thickness: 0.5,
                                                    height: 1,
                                                  ),
                                                  const SizedBox(height: 8),
                                                  // Location
                                                  if (client
                                                      .address
                                                      .isNotEmpty) ...[
                                                    Row(
                                                      crossAxisAlignment:
                                                          CrossAxisAlignment
                                                              .start,
                                                      children: [
                                                        Icon(
                                                          Icons.location_on,
                                                          size: 14,
                                                          color: AppConstants
                                                              .primaryColor,
                                                        ),
                                                        const SizedBox(
                                                          width: 8,
                                                        ),
                                                        Expanded(
                                                          child: Text(
                                                            client.address,
                                                            style: TextStyle(
                                                              fontSize: 12,
                                                              color: Colors
                                                                  .white
                                                                  .withValues(
                                                                    alpha:
                                                                        0.85 *
                                                                        255,
                                                                  ),
                                                              height: 1.3,
                                                            ),
                                                            maxLines: 1,
                                                            overflow:
                                                                TextOverflow
                                                                    .ellipsis,
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                    const SizedBox(height: 6),
                                                  ],
                                                  // VAT Number
                                                  if (client
                                                      .vatNumber
                                                      .isNotEmpty) ...[
                                                    Row(
                                                      children: [
                                                        Icon(
                                                          Icons.receipt_long,
                                                          size: 14,
                                                          color: AppConstants
                                                              .primaryColor,
                                                        ),
                                                        const SizedBox(
                                                          width: 8,
                                                        ),
                                                        Text(
                                                          'VAT: ${client.vatNumber}',
                                                          style: TextStyle(
                                                            fontSize: 12,
                                                            color: Colors.white
                                                                .withValues(
                                                                  alpha:
                                                                      0.85 *
                                                                      255,
                                                                ),
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                    const SizedBox(height: 6),
                                                  ],
                                                  // Contact Person
                                                  if (client
                                                      .contactFirstName
                                                      .isNotEmpty) ...[
                                                    Row(
                                                      children: [
                                                        Icon(
                                                          Icons.person_outline,
                                                          size: 14,
                                                          color: AppConstants
                                                              .primaryColor,
                                                        ),
                                                        const SizedBox(
                                                          width: 8,
                                                        ),
                                                        Text(
                                                          client
                                                              .contactFirstName,
                                                          style: TextStyle(
                                                            fontSize: 12,
                                                            color: Colors.white
                                                                .withValues(
                                                                  alpha:
                                                                      0.85 *
                                                                      255,
                                                                ),
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                    const SizedBox(height: 6),
                                                  ],
                                                  // Mobile No
                                                  if (client
                                                      .contactPhone
                                                      .isNotEmpty) ...[
                                                    Row(
                                                      children: [
                                                        Icon(
                                                          Icons.phone_outlined,
                                                          size: 14,
                                                          color: AppConstants
                                                              .primaryColor,
                                                        ),
                                                        const SizedBox(
                                                          width: 8,
                                                        ),
                                                        Text(
                                                          client.contactPhone,
                                                          style: TextStyle(
                                                            fontSize: 12,
                                                            color: Colors.white
                                                                .withValues(
                                                                  alpha:
                                                                      0.85 *
                                                                      255,
                                                                ),
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                    const SizedBox(height: 6),
                                                  ],
                                                  // Email Address
                                                  if (client
                                                      .contactEmail
                                                      .isNotEmpty)
                                                    Row(
                                                      children: [
                                                        Icon(
                                                          Icons.email_outlined,
                                                          size: 14,
                                                          color: AppConstants
                                                              .primaryColor,
                                                        ),
                                                        const SizedBox(
                                                          width: 8,
                                                        ),
                                                        Expanded(
                                                          child: Text(
                                                            client.contactEmail,
                                                            style: TextStyle(
                                                              fontSize: 12,
                                                              color: Colors
                                                                  .white
                                                                  .withValues(
                                                                    alpha:
                                                                        0.85 *
                                                                        255,
                                                                  ),
                                                            ),
                                                            maxLines: 1,
                                                            overflow:
                                                                TextOverflow
                                                                    .ellipsis,
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                ],
                              );
                            }
                          },
                        ),
                      ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildClientCard(ClientModel client) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            CircleAvatar(
              backgroundColor: AppConstants.primaryColor,
              child: const Icon(Icons.business, color: Colors.white),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Row(
                children: [
                  Flexible(
                    child: Text(
                      client.name,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                        color: Colors.white,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (client.clientCode.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: AppConstants.primaryColor.withValues(
                          alpha: 0.3 * 255,
                        ),
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(
                          color: AppConstants.primaryColor,
                          width: 1,
                        ),
                      ),
                      child: Text(
                        client.clientCode,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (widget.onClientSelected == null)
              IconButton(
                icon: const Icon(Icons.delete),
                color: Colors.red,
                onPressed: () => _showDeleteConfirmation(client),
              ),
          ],
        ),
        const SizedBox(height: 4),
        Divider(color: Colors.white.withValues(alpha: 0.3 * 255), height: 8),
        const SizedBox(height: 4),
        // Location
        if (client.address.isNotEmpty) ...[
          Row(
            children: [
              Icon(
                Icons.location_on,
                size: 16,
                color: AppConstants.primaryColor,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  client.address,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.white.withValues(alpha: 0.9 * 255),
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
        ],
        // VAT Number
        if (client.vatNumber.isNotEmpty) ...[
          Row(
            children: [
              Icon(Icons.receipt, size: 16, color: AppConstants.primaryColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'VAT No: ${client.vatNumber}',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.white.withValues(alpha: 0.9 * 255),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
        ],
        // Contact Person
        if (client.contactFirstName.isNotEmpty) ...[
          Row(
            children: [
              Icon(Icons.person, size: 16, color: AppConstants.primaryColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  client.contactFirstName,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.white.withValues(alpha: 0.9 * 255),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
        ],
        // Mobile No
        if (client.contactPhone.isNotEmpty) ...[
          Row(
            children: [
              Icon(Icons.phone, size: 16, color: AppConstants.primaryColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  client.contactPhone,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.white.withValues(alpha: 0.9 * 255),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
        ],
        // Email Address
        if (client.contactEmail.isNotEmpty)
          Row(
            children: [
              Icon(Icons.email, size: 16, color: AppConstants.primaryColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  client.contactEmail,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.white.withValues(alpha: 0.9 * 255),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
      ],
    );
  }
}

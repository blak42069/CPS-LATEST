import 'package:flutter/material.dart';
import '../models/custom_role_model.dart';
import '../models/permission_model_v2.dart';
import '../services/custom_role_service.dart';
import '../services/auth_service.dart';
import '../services/permission_service.dart';
import '../utils/constants.dart';
import '../utils/helpers.dart';
import '../widgets/app_drawer.dart';
import '../widgets/loading_indicator.dart';
import '../widgets/confirmation_dialog.dart';
import 'package:uuid/uuid.dart';

class CustomRoleManagementScreen extends StatefulWidget {
  const CustomRoleManagementScreen({super.key});

  @override
  State<CustomRoleManagementScreen> createState() =>
      _CustomRoleManagementScreenState();
}

class _CustomRoleManagementScreenState
    extends State<CustomRoleManagementScreen> {
  final CustomRoleService _roleService = CustomRoleService();
  final AuthService _authService = AuthService();
  final PermissionService _permissionService = PermissionService();

  bool _isLoading = true;
  List<CustomRoleModel> _roles = [];
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _checkPermissionsAndLoadData();
  }

  Future<void> _checkPermissionsAndLoadData() async {
    // Check if user has permission to manage roles
    final canManageRoles = await _permissionService.hasPermission(
      Permission.createCustomRoles,
    );

    if (!canManageRoles) {
      if (mounted) {
        Helpers.showErrorSnackbar(
          context,
          'You do not have permission to manage custom roles',
        );
        Navigator.pop(context);
      }
      return;
    }

    await _loadRoles();
  }

  Future<void> _loadRoles() async {
    setState(() => _isLoading = true);

    try {
      final roles = await _roleService.getAllRoles();

      if (mounted) {
        setState(() {
          _roles = roles;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        Helpers.showErrorSnackbar(
          context,
          'Error loading roles: ${e.toString()}',
        );
      }
    }
  }

  List<CustomRoleModel> get _filteredRoles {
    if (_searchQuery.isEmpty) return _roles;

    return _roles.where((role) {
      return role.name.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          role.description.toLowerCase().contains(_searchQuery.toLowerCase());
    }).toList();
  }

  Future<void> _showRoleDialog({CustomRoleModel? role}) async {
    final isEdit = role != null;
    final currentUser = await _authService.getCurrentUser();

    if (!mounted) return;

    if (currentUser == null) {
      Helpers.showErrorSnackbar(context, 'User not found');
      return;
    }

    // Check if role can be edited
    if (isEdit && role.isSystemRole) {
      Helpers.showErrorSnackbar(context, 'System roles cannot be edited');
      return;
    }

    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) =>
          RoleFormDialog(role: role, currentUserId: currentUser.id),
    );

    if (result == true) {
      await _loadRoles();
    }
  }

  Future<void> _deleteRole(CustomRoleModel role) async {
    if (role.isSystemRole) {
      Helpers.showErrorSnackbar(context, 'System roles cannot be deleted');
      return;
    }

    if (role.userCount > 0) {
      Helpers.showErrorSnackbar(
        context,
        'Cannot delete role with ${role.userCount} assigned user(s). Please reassign users first.',
      );
      return;
    }

    final confirmed = await ConfirmationDialog.showDeleteConfirmation(
      context,
      itemName: role.name,
      additionalMessage:
          'Are you sure you want to delete this role? This action cannot be undone.',
    );

    if (!confirmed || !mounted) return;

    try {
      await _roleService.deleteRole(role.id);
      await _loadRoles();

      if (mounted) {
        Helpers.showSuccessSnackbar(context, 'Role deleted successfully');
      }
    } catch (e) {
      if (mounted) {
        Helpers.showErrorSnackbar(
          context,
          'Error deleting role: ${e.toString()}',
        );
      }
    }
  }

  Future<void> _toggleRoleStatus(CustomRoleModel role) async {
    if (role.isSystemRole) {
      Helpers.showErrorSnackbar(
        context,
        'System role status cannot be changed',
      );
      return;
    }

    try {
      await _roleService.toggleRoleStatus(role.id, !role.isActive);
      await _loadRoles();

      if (mounted) {
        Helpers.showSuccessSnackbar(
          context,
          'Role ${role.isActive ? 'deactivated' : 'activated'} successfully',
        );
      }
    } catch (e) {
      if (mounted) {
        Helpers.showErrorSnackbar(
          context,
          'Error updating role status: ${e.toString()}',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[900],
      appBar: AppBar(
        title: const Text('Custom Role Management'),
        backgroundColor: Colors.black,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.add_rounded),
            onPressed: () => _showRoleDialog(),
            tooltip: 'Create New Role',
          ),
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _loadRoles,
            tooltip: 'Refresh',
          ),
        ],
      ),
      drawer: AppDrawer(currentUser: null, currentScreen: 'custom_roles'),
      body: _isLoading
          ? const LoadingIndicator()
          : Column(
              children: [
                // Search bar
                Container(
                  padding: const EdgeInsets.all(16),
                  color: Colors.black,
                  child: TextField(
                    onChanged: (value) => setState(() => _searchQuery = value),
                    style: const TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      hintText: 'Search roles...',
                      hintStyle: TextStyle(color: Colors.grey[400]),
                      prefixIcon: const Icon(
                        Icons.search,
                        color: AppConstants.primaryColor,
                      ),
                      filled: true,
                      fillColor: Colors.grey[850],
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),

                // Roles list
                Expanded(
                  child: _filteredRoles.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.admin_panel_settings_rounded,
                                size: 64,
                                color: Colors.grey[600],
                              ),
                              const SizedBox(height: 16),
                              Text(
                                _searchQuery.isEmpty
                                    ? 'No roles found'
                                    : 'No roles match your search',
                                style: TextStyle(
                                  color: Colors.grey[400],
                                  fontSize: 16,
                                ),
                              ),
                            ],
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.all(16),
                          itemCount: _filteredRoles.length,
                          itemBuilder: (context, index) {
                            final role = _filteredRoles[index];
                            return _RoleCard(
                              role: role,
                              onEdit: () => _showRoleDialog(role: role),
                              onDelete: () => _deleteRole(role),
                              onToggleStatus: () => _toggleRoleStatus(role),
                            );
                          },
                        ),
                ),
              ],
            ),
    );
  }
}

class _RoleCard extends StatelessWidget {
  final CustomRoleModel role;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onToggleStatus;

  const _RoleCard({
    required this.role,
    required this.onEdit,
    required this.onDelete,
    required this.onToggleStatus,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Colors.grey[850],
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: role.isSystemRole
              ? AppConstants.primaryColor.withValues(alpha: 0.3)
              : Colors.grey[700]!,
          width: 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                // Role icon
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: role.isSystemRole
                        ? AppConstants.primaryColor.withValues(alpha: 0.2)
                        : AppConstants.accentColor.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    role.isSystemRole
                        ? Icons.verified_user_rounded
                        : Icons.admin_panel_settings_rounded,
                    color: role.isSystemRole
                        ? AppConstants.primaryColor
                        : AppConstants.accentColor,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),

                // Role name and status
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              role.name,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          if (role.isSystemRole)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: AppConstants.primaryColor.withValues(
                                  alpha: 0.2,
                                ),
                                borderRadius: BorderRadius.circular(4),
                                border: Border.all(
                                  color: AppConstants.primaryColor,
                                  width: 1,
                                ),
                              ),
                              child: const Text(
                                'SYSTEM',
                                style: TextStyle(
                                  color: AppConstants.primaryColor,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: role.isActive
                                  ? Colors.green.withValues(alpha: 0.2)
                                  : Colors.red.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(
                                color: role.isActive
                                    ? Colors.green
                                    : Colors.red,
                                width: 1,
                              ),
                            ),
                            child: Text(
                              role.isActive ? 'ACTIVE' : 'INACTIVE',
                              style: TextStyle(
                                color: role.isActive
                                    ? Colors.green
                                    : Colors.red,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        role.description,
                        style: TextStyle(color: Colors.grey[400], fontSize: 14),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),
            const Divider(color: Colors.grey, height: 1),
            const SizedBox(height: 12),

            // Role stats
            Row(
              children: [
                _StatChip(
                  icon: Icons.people_rounded,
                  label: '${role.userCount} Users',
                  color: AppConstants.accentColor,
                ),
                const SizedBox(width: 8),
                _StatChip(
                  icon: Icons.lock_rounded,
                  label: '${role.permissionIds.length} Permissions',
                  color: AppConstants.primaryColor,
                ),
              ],
            ),

            const SizedBox(height: 12),

            // Action buttons
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (!role.isSystemRole) ...[
                  TextButton.icon(
                    onPressed: onToggleStatus,
                    icon: Icon(
                      role.isActive
                          ? Icons.block_rounded
                          : Icons.check_circle_rounded,
                      size: 18,
                    ),
                    label: Text(role.isActive ? 'Deactivate' : 'Activate'),
                    style: TextButton.styleFrom(
                      foregroundColor: role.isActive
                          ? Colors.orange
                          : Colors.green,
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                TextButton.icon(
                  onPressed: role.canBeEdited ? onEdit : null,
                  icon: const Icon(Icons.edit_rounded, size: 18),
                  label: const Text('Edit'),
                  style: TextButton.styleFrom(
                    foregroundColor: AppConstants.accentColor,
                  ),
                ),
                if (!role.isSystemRole) ...[
                  const SizedBox(width: 8),
                  TextButton.icon(
                    onPressed: role.canBeDeleted ? onDelete : null,
                    icon: const Icon(Icons.delete_rounded, size: 18),
                    label: const Text('Delete'),
                    style: TextButton.styleFrom(
                      foregroundColor: role.canBeDeleted
                          ? AppConstants.errorColor
                          : Colors.grey,
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StatChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _StatChip({
    required this.icon,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

// Role Form Dialog
class RoleFormDialog extends StatefulWidget {
  final CustomRoleModel? role;
  final String currentUserId;

  const RoleFormDialog({super.key, this.role, required this.currentUserId});

  @override
  State<RoleFormDialog> createState() => _RoleFormDialogState();
}

class _RoleFormDialogState extends State<RoleFormDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final CustomRoleService _roleService = CustomRoleService();

  final Map<PermissionCategory, List<Permission>> _selectedPermissions = {};
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();

    if (widget.role != null) {
      _nameController.text = widget.role!.name;
      _descriptionController.text = widget.role!.description;

      // Load existing permissions
      for (final permissionId in widget.role!.permissionIds) {
        try {
          final permission = Permission.values.firstWhere(
            (p) => p.name == permissionId,
          );
          final category = PermissionHelper.getCategory(permission);
          _selectedPermissions.putIfAbsent(category, () => []).add(permission);
        } catch (e) {
          // Permission not found, skip
        }
      }
    } else {
      // Initialize empty permission lists for all categories
      for (final category in PermissionCategory.values) {
        _selectedPermissions[category] = [];
      }
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _saveRole() async {
    if (!_formKey.currentState!.validate()) return;

    // Get all selected permission IDs
    final permissionIds = <String>[];
    for (final permissions in _selectedPermissions.values) {
      permissionIds.addAll(permissions.map((p) => p.name));
    }

    if (permissionIds.isEmpty) {
      Helpers.showErrorSnackbar(
        context,
        'Please select at least one permission',
      );
      return;
    }

    setState(() => _isSaving = true);

    try {
      if (widget.role == null) {
        // Create new role
        final newRole = CustomRoleModel(
          id: const Uuid().v4(),
          name: _nameController.text.trim(),
          description: _descriptionController.text.trim(),
          permissionIds: permissionIds,
          isSystemRole: false,
          isActive: true,
          userCount: 0,
          createdBy: widget.currentUserId,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        );

        await _roleService.createRole(newRole);

        if (mounted) {
          Helpers.showSuccessSnackbar(context, 'Role created successfully');
          Navigator.pop(context, true);
        }
      } else {
        // Update existing role
        final updatedRole = widget.role!.copyWith(
          name: _nameController.text.trim(),
          description: _descriptionController.text.trim(),
          permissionIds: permissionIds,
          updatedAt: DateTime.now(),
        );

        await _roleService.updateRole(updatedRole);

        if (mounted) {
          Helpers.showSuccessSnackbar(context, 'Role updated successfully');
          Navigator.pop(context, true);
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSaving = false);
        Helpers.showErrorSnackbar(
          context,
          'Error saving role: ${e.toString()}',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.grey[900],
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Container(
        width: MediaQuery.of(context).size.width * 0.9,
        height: MediaQuery.of(context).size.height * 0.9,
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              children: [
                Icon(
                  widget.role == null
                      ? Icons.add_circle_rounded
                      : Icons.edit_rounded,
                  color: AppConstants.primaryColor,
                  size: 28,
                ),
                const SizedBox(width: 12),
                Text(
                  widget.role == null ? 'Create New Role' : 'Edit Role',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Spacer(),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded, color: Colors.white),
                ),
              ],
            ),

            const SizedBox(height: 24),

            // Form
            Expanded(
              child: Form(
                key: _formKey,
                child: ListView(
                  children: [
                    // Role name
                    TextFormField(
                      controller: _nameController,
                      style: const TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        labelText: 'Role Name *',
                        labelStyle: TextStyle(color: Colors.grey[400]),
                        filled: true,
                        fillColor: Colors.grey[850],
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide.none,
                        ),
                        prefixIcon: const Icon(
                          Icons.badge_rounded,
                          color: AppConstants.primaryColor,
                        ),
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Please enter a role name';
                        }
                        return null;
                      },
                    ),

                    const SizedBox(height: 16),

                    // Role description
                    TextFormField(
                      controller: _descriptionController,
                      style: const TextStyle(color: Colors.white),
                      maxLines: 3,
                      decoration: InputDecoration(
                        labelText: 'Description *',
                        labelStyle: TextStyle(color: Colors.grey[400]),
                        filled: true,
                        fillColor: Colors.grey[850],
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide.none,
                        ),
                        prefixIcon: const Icon(
                          Icons.description_rounded,
                          color: AppConstants.primaryColor,
                        ),
                        alignLabelWithHint: true,
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Please enter a description';
                        }
                        return null;
                      },
                    ),

                    const SizedBox(height: 24),

                    // Permissions section
                    Row(
                      children: [
                        const Icon(
                          Icons.lock_rounded,
                          color: AppConstants.accentColor,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        const Text(
                          'Permissions *',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          '${_selectedPermissions.values.fold(0, (sum, list) => sum + list.length)} selected',
                          style: TextStyle(
                            color: Colors.grey[400],
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 16),

                    // Permission categories
                    ...PermissionCategory.values.map((category) {
                      return _PermissionCategorySection(
                        category: category,
                        selectedPermissions:
                            _selectedPermissions[category] ?? [],
                        onPermissionsChanged: (permissions) {
                          setState(() {
                            _selectedPermissions[category] = permissions;
                          });
                        },
                      );
                    }),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 24),

            // Action buttons
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: _isSaving ? null : () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
                const SizedBox(width: 12),
                ElevatedButton(
                  onPressed: _isSaving ? null : _saveRole,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppConstants.primaryColor,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 32,
                      vertical: 16,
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
                      : Text(
                          widget.role == null ? 'Create Role' : 'Update Role',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PermissionCategorySection extends StatefulWidget {
  final PermissionCategory category;
  final List<Permission> selectedPermissions;
  final ValueChanged<List<Permission>> onPermissionsChanged;

  const _PermissionCategorySection({
    required this.category,
    required this.selectedPermissions,
    required this.onPermissionsChanged,
  });

  @override
  State<_PermissionCategorySection> createState() =>
      _PermissionCategorySectionState();
}

class _PermissionCategorySectionState
    extends State<_PermissionCategorySection> {
  bool _isExpanded = false;

  @override
  Widget build(BuildContext context) {
    final categoryPermissions = PermissionHelper.getPermissionsByCategory(
      widget.category,
    );
    final selectedCount = widget.selectedPermissions.length;
    final totalCount = categoryPermissions.length;
    final allSelected = selectedCount == totalCount;

    return Card(
      color: Colors.grey[850],
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      child: Column(
        children: [
          InkWell(
            onTap: () => setState(() => _isExpanded = !_isExpanded),
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Icon(
                    _isExpanded
                        ? Icons.expand_more_rounded
                        : Icons.chevron_right_rounded,
                    color: AppConstants.accentColor,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          PermissionHelper.getCategoryDisplayName(
                            widget.category,
                          ),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '$selectedCount of $totalCount permissions selected',
                          style: TextStyle(
                            color: Colors.grey[400],
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Checkbox(
                    value: allSelected,
                    tristate: true,
                    onChanged: (value) {
                      if (value == true) {
                        widget.onPermissionsChanged(categoryPermissions);
                      } else {
                        widget.onPermissionsChanged([]);
                      }
                    },
                    activeColor: AppConstants.accentColor,
                  ),
                ],
              ),
            ),
          ),
          if (_isExpanded)
            Container(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                children: categoryPermissions.map((permission) {
                  final isSelected = widget.selectedPermissions.contains(
                    permission,
                  );
                  return CheckboxListTile(
                    value: isSelected,
                    onChanged: (value) {
                      final newPermissions = List<Permission>.from(
                        widget.selectedPermissions,
                      );
                      if (value == true) {
                        newPermissions.add(permission);
                      } else {
                        newPermissions.remove(permission);
                      }
                      widget.onPermissionsChanged(newPermissions);
                    },
                    title: Text(
                      PermissionHelper.getPermissionDisplayName(permission),
                      style: const TextStyle(color: Colors.white, fontSize: 14),
                    ),
                    activeColor: AppConstants.accentColor,
                    dense: true,
                    controlAffinity: ListTileControlAffinity.leading,
                  );
                }).toList(),
              ),
            ),
        ],
      ),
    );
  }
}

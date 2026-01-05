import 'package:flutter/material.dart';
import '../models/user_model.dart';
import '../models/permission_model_v2.dart';
import '../models/user_permission_assignment_model.dart';
import '../services/user_permission_management_service.dart';
import '../services/auth_service.dart';
import '../utils/helpers.dart';
import '../utils/supabase_config.dart';
import '../utils/model_adapter.dart';
import '../services/storage/storage_provider_factory.dart';
import '../widgets/cps_loading_screen.dart';
import '../widgets/navigation_back_button.dart';

class ManageUserPermissionsScreen extends StatefulWidget {
  final UserModel user;
  final VoidCallback? onPermissionsUpdated;

  const ManageUserPermissionsScreen({
    super.key,
    required this.user,
    this.onPermissionsUpdated,
  });

  @override
  State<ManageUserPermissionsScreen> createState() =>
      _ManageUserPermissionsScreenState();
}

class _ManageUserPermissionsScreenState
    extends State<ManageUserPermissionsScreen> {
  final UserPermissionManagementService _permissionService =
      UserPermissionManagementService();
  final AuthService _authService = AuthService();
  final StorageProviderFactory _storageFactory = StorageProviderFactory();

  bool _isLoading = true;
  UserRoleAssignment? _currentRole;
  List<UserPermissionAssignment> _individualPermissions = [];
  Set<Permission> _effectivePermissions = {};
  List<PermissionAuditLog> _auditLogs = [];

  // Expanded state for each category
  final Map<PermissionCategory, bool> _expandedCategories = {};
  
  // Cache for user names to avoid repeated queries
  final Map<String, String> _userNameCache = {};
  
  // Selected permissions for batch granting
  final Set<Permission> _selectedPermissionsToGrant = {};
  
  // Selected permissions for batch revoking
  final Set<Permission> _selectedPermissionsToRevoke = {};

  @override
  void initState() {
    super.initState();
    _initializeAndLoadPermissions();
  }

  Future<void> _initializeAndLoadPermissions() async {
    // Get current user and set it on the permission service
    final currentUser = await _authService.getCurrentUser();
    _permissionService.setCurrentUser(currentUser);
    await _loadPermissions();
  }

  Future<void> _loadPermissions() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final role = await _permissionService.getUserRole(widget.user.id);
      final permissions = await _permissionService.getUserPermissions(
        widget.user.id,
      );
      final effective = await _permissionService.getEffectivePermissions(
        widget.user.id,
      );
      final logs = await _permissionService.getUserAuditLog(widget.user.id);

      // Preload all user names for the audit logs
      await _preloadUserNames(logs);

      setState(() {
        _currentRole = role;
        _individualPermissions = permissions;
        _effectivePermissions = effective;
        _auditLogs = logs;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
      if (mounted) {
        Helpers.showErrorSnackbar(
          context,
          'Error loading permissions: ${e.toString()}',
        );
      }
    }
  }

  Future<void> _assignRole(String roleName) async {
    // Show dialog to get reason
    final reason = await _showReasonDialog(
      title: 'Assign Role',
      message: 'Please provide a reason for assigning the role "$roleName" to ${widget.user.fullName}:',
    );
    
    if (reason == null || reason.trim().isEmpty) {
      // User cancelled or didn't provide a reason
      return;
    }

    try {
      await _permissionService.assignRole(
        userId: widget.user.id,
        roleName: roleName,
        reason: reason.trim(),
      );

      if (mounted) {
        Helpers.showSuccessSnackbar(context, 'Role assigned successfully');
        await _loadPermissions();
        widget.onPermissionsUpdated?.call();
      }
    } catch (e) {
      if (mounted) {
        Helpers.showErrorSnackbar(
          context,
          'Error assigning role: ${e.toString()}',
        );
      }
    }
  }

  Future<void> _grantSelectedPermissions() async {
    if (_selectedPermissionsToGrant.isEmpty) {
      Helpers.showErrorSnackbar(
        context,
        'Please select at least one permission to grant',
      );
      return;
    }

    // Show dialog to get reason for all selected permissions
    final permissionNames = _selectedPermissionsToGrant
        .map((p) => '• ${PermissionHelper.getPermissionDisplayName(p)}')
        .join('\n');
    
    final reason = await _showReasonDialog(
      title: 'Grant Selected Permissions',
      message: 'You are about to grant ${_selectedPermissionsToGrant.length} permission(s) to ${widget.user.fullName}:\n\n$permissionNames\n\nPlease provide a reason for granting these permissions:',
    );
    
    if (reason == null || reason.trim().isEmpty) {
      // User cancelled or didn't provide a reason
      return;
    }

    try {
      // Grant all selected permissions with the same reason
      for (final permission in _selectedPermissionsToGrant) {
        await _permissionService.grantPermission(
          userId: widget.user.id,
          permission: permission,
          reason: reason.trim(),
        );
      }

      if (mounted) {
        Helpers.showSuccessSnackbar(
          context,
          '${_selectedPermissionsToGrant.length} permission(s) granted successfully',
        );
        // Clear selection
        setState(() {
          _selectedPermissionsToGrant.clear();
        });
        await _loadPermissions();
        widget.onPermissionsUpdated?.call();
      }
    } catch (e) {
      if (mounted) {
        Helpers.showErrorSnackbar(
          context,
          'Error granting permissions: ${e.toString()}',
        );
      }
    }
  }

  Future<void> _revokeSelectedPermissions() async {
    if (_selectedPermissionsToRevoke.isEmpty) {
      Helpers.showErrorSnackbar(
        context,
        'Please select at least one permission to revoke',
      );
      return;
    }

    // Show dialog to get reason for all selected permissions
    final permissionNames = _selectedPermissionsToRevoke
        .map((p) => '• ${PermissionHelper.getPermissionDisplayName(p)}')
        .join('\n');
    
    final reason = await _showReasonDialog(
      title: 'Revoke Selected Permissions',
      message: 'You are about to revoke ${_selectedPermissionsToRevoke.length} permission(s) from ${widget.user.fullName}:\n\n$permissionNames\n\nPlease provide a reason for revoking these permissions:',
    );
    
    if (reason == null || reason.trim().isEmpty) {
      // User cancelled or didn't provide a reason
      return;
    }

    try {
      // Revoke all selected permissions with the same reason
      for (final permission in _selectedPermissionsToRevoke) {
        await _permissionService.revokePermission(
          userId: widget.user.id,
          permission: permission,
          reason: reason.trim(),
        );
      }

      if (mounted) {
        Helpers.showSuccessSnackbar(
          context,
          '${_selectedPermissionsToRevoke.length} permission(s) revoked successfully',
        );
        // Clear selection
        setState(() {
          _selectedPermissionsToRevoke.clear();
        });
        await _loadPermissions();
        widget.onPermissionsUpdated?.call();
      }
    } catch (e) {
      if (mounted) {
        Helpers.showErrorSnackbar(
          context,
          'Error revoking permissions: ${e.toString()}',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Manage Permissions',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
                color: colorScheme.onPrimary,
              ),
            ),
            Text(
              widget.user.fullName,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onPrimary.withValues(alpha: 0.9),
              ),
            ),
          ],
        ),
        backgroundColor: colorScheme.primary,
        foregroundColor: colorScheme.onPrimary,
        elevation: 0,
      ),
      body: _isLoading
          ? const CPSLoadingScreen()
          : Stack(
              children: [
                SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildUserInfoCard(),
                      const SizedBox(height: 20),
                      _buildRoleSection(),
                      const SizedBox(height: 20),
                      _buildPermissionsSection(),
                      const SizedBox(height: 20),
                      _buildAuditLogSection(),
                      // Add bottom padding for floating button
                      const SizedBox(height: 100),
                    ],
                  ),
                ),
                // Back button at top right
                const NavigationBackButton(
                  backText: 'Back to Admin Panel',
                ),
                // Floating action buttons for granting/revoking selected permissions
                if (_selectedPermissionsToGrant.isNotEmpty || _selectedPermissionsToRevoke.isNotEmpty)
                  Positioned(
                    bottom: 20,
                    right: 20,
                    left: 20,
                    child: _buildActionButtons(),
                  ),
              ],
            ),
    );
  }

  Widget _buildUserInfoCard() {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              colorScheme.surfaceContainerHighest,
              colorScheme.surfaceContainer,
            ],
          ),
        ),
        child: Row(
          children: [
            Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: [
                    colorScheme.primary,
                    colorScheme.secondary,
                  ],
                ),
                boxShadow: [
                  BoxShadow(
                    color: colorScheme.primary.withValues(alpha: 0.3),
                    blurRadius: 8,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: CircleAvatar(
                radius: 36,
                backgroundColor: Colors.transparent,
                backgroundImage: widget.user.profilePicture != null
                    ? NetworkImage(widget.user.profilePicture!)
                    : null,
                child: widget.user.profilePicture == null
                    ? Icon(
                        Icons.person,
                        color: colorScheme.onPrimary,
                        size: 36,
                      )
                    : null,
              ),
            ),
            const SizedBox(width: 20),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.user.fullName,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: colorScheme.onSurface,
                    ),
                  ),
                  if (widget.user.email != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      widget.user.email!,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.security,
                          size: 16,
                          color: colorScheme.onPrimaryContainer,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '${_effectivePermissions.length} Effective Permissions',
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: colorScheme.onPrimaryContainer,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRoleSection() {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.assignment_ind,
                  color: colorScheme.primary,
                  size: 24,
                ),
                const SizedBox(width: 12),
                Text(
                  'Role Assignment',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: colorScheme.onSurface,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: colorScheme.outline.withValues(alpha: 0.2),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Current Role',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _currentRole?.roleName ?? 'No role assigned',
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: _currentRole != null
                                ? colorScheme.primary
                                : colorScheme.error,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_currentRole != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: colorScheme.primaryContainer,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Icon(
                        Icons.check_circle,
                        color: colorScheme.onPrimaryContainer,
                        size: 20,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            DropdownButtonFormField<String>(
              initialValue: _currentRole?.roleName,
              decoration: InputDecoration(
                labelText: 'Assign New Role',
                hintText: 'Select a role to assign',
                prefixIcon: Icon(
                  Icons.work_outline,
                  color: colorScheme.primary,
                ),
                filled: true,
                fillColor: colorScheme.surfaceContainerHighest,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(
                    color: colorScheme.outline.withValues(alpha: 0.3),
                  ),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(
                    color: colorScheme.primary,
                    width: 2,
                  ),
                ),
              ),
              dropdownColor: colorScheme.surfaceContainer,
              style: theme.textTheme.bodyLarge?.copyWith(
                color: colorScheme.onSurface,
              ),
              items: [
                Roles.superAdmin.name,
                Roles.admin.name,
                Roles.manager.name,
                Roles.salesRep.name,
                Roles.viewer.name,
              ].map((roleName) {
                return DropdownMenuItem(
                  value: roleName,
                  child: Row(
                    children: [
                      Icon(
                        Icons.badge,
                        color: colorScheme.primary,
                        size: 20,
                      ),
                      const SizedBox(width: 12),
                      Text(roleName),
                    ],
                  ),
                );
              }).toList(),
              onChanged: (value) {
                if (value != null && value != _currentRole?.roleName) {
                  _assignRole(value);
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPermissionsSection() {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    
    // Group permissions by category
    final Map<PermissionCategory, List<Permission>> permissionsByCategory = {};
    for (final permission in Permission.values) {
      final category = PermissionHelper.getCategory(permission);
      permissionsByCategory.putIfAbsent(category, () => []).add(permission);
    }

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.security,
                  color: colorScheme.primary,
                  size: 24,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Individual Permissions',
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Grant or revoke specific permissions beyond the role',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            if (_selectedPermissionsToGrant.isNotEmpty || _selectedPermissionsToRevoke.isNotEmpty)
              Container(
                margin: const EdgeInsets.only(bottom: 16),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: colorScheme.primary,
                    width: 2,
                  ),
                ),
                child: Column(
                  children: [
                    if (_selectedPermissionsToGrant.isNotEmpty)
                      Row(
                        children: [
                          Icon(
                            Icons.add_circle,
                            color: colorScheme.onPrimaryContainer,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              '${_selectedPermissionsToGrant.length} permission(s) selected to grant',
                              style: theme.textTheme.bodyLarge?.copyWith(
                                color: colorScheme.onPrimaryContainer,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    if (_selectedPermissionsToRevoke.isNotEmpty) ...[
                      if (_selectedPermissionsToGrant.isNotEmpty) const SizedBox(height: 8),
                      Row(
                        children: [
                          Icon(
                            Icons.remove_circle,
                            color: colorScheme.errorContainer,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              '${_selectedPermissionsToRevoke.length} permission(s) selected to revoke',
                              style: theme.textTheme.bodyLarge?.copyWith(
                                color: colorScheme.onErrorContainer,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton.icon(
                          onPressed: () {
                            setState(() {
                              _selectedPermissionsToGrant.clear();
                              _selectedPermissionsToRevoke.clear();
                            });
                          },
                          icon: const Icon(Icons.clear, size: 18),
                          label: const Text('Clear All'),
                          style: TextButton.styleFrom(
                            foregroundColor: colorScheme.onPrimaryContainer,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ...permissionsByCategory.entries.map((entry) {
              return _buildCategorySection(entry.key, entry.value);
            }),
          ],
        ),
      ),
    );
  }

  Widget _buildActionButtons() {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_selectedPermissionsToRevoke.isNotEmpty)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: colorScheme.error.withValues(alpha: 0.3),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: FilledButton.icon(
              onPressed: _revokeSelectedPermissions,
              icon: const Icon(Icons.remove_circle, size: 24),
              label: Text(
                'Revoke ${_selectedPermissionsToRevoke.length} Selected Permission(s)',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              style: FilledButton.styleFrom(
                backgroundColor: colorScheme.error,
                foregroundColor: colorScheme.onError,
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 16,
                ),
                minimumSize: const Size(double.infinity, 56),
              ),
            ),
          ),
        if (_selectedPermissionsToGrant.isNotEmpty)
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: colorScheme.primary.withValues(alpha: 0.3),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: FilledButton.icon(
              onPressed: _grantSelectedPermissions,
              icon: const Icon(Icons.check_circle, size: 24),
              label: Text(
                'Grant ${_selectedPermissionsToGrant.length} Selected Permission(s)',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              style: FilledButton.styleFrom(
                backgroundColor: colorScheme.primary,
                foregroundColor: colorScheme.onPrimary,
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 16,
                ),
                minimumSize: const Size(double.infinity, 56),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildCategorySection(
    PermissionCategory category,
    List<Permission> permissions,
  ) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isExpanded = _expandedCategories[category] ?? false;
    final categoryName = PermissionHelper.getCategoryDisplayName(category);

    // Count how many permissions in this category the user has
    final hasCount = permissions
        .where((p) => _effectivePermissions.contains(p))
        .length;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: colorScheme.outline.withValues(alpha: 0.1),
        ),
      ),
      child: ExpansionTile(
        initiallyExpanded: isExpanded,
        onExpansionChanged: (expanded) {
          setState(() {
            _expandedCategories[category] = expanded;
          });
        },
        leading: Icon(
          Icons.folder_outlined,
          color: colorScheme.primary,
        ),
        title: Text(
          categoryName,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
            color: colorScheme.onSurface,
          ),
        ),
        subtitle: Text(
          '$hasCount of ${permissions.length} permissions granted',
          style: theme.textTheme.bodySmall?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
        trailing: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 10,
            vertical: 6,
          ),
          decoration: BoxDecoration(
            color: hasCount == permissions.length
                ? colorScheme.primaryContainer
                : colorScheme.secondaryContainer,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Text(
            '$hasCount / ${permissions.length}',
            style: theme.textTheme.labelMedium?.copyWith(
              color: hasCount == permissions.length
                  ? colorScheme.onPrimaryContainer
                  : colorScheme.onSecondaryContainer,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Column(
              children: permissions.map((permission) {
                return _buildPermissionRow(permission);
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPermissionRow(Permission permission) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isIndividual = _individualPermissions.any(
      (p) => p.permission == permission,
    );
    final fromRole = _currentRole?.role?.hasPermission(permission) ?? false;
    final hasPermission = isIndividual || fromRole;
    final canGrant = !hasPermission; // Can grant if not already granted
    final canRevoke = isIndividual; // Can revoke if individually granted (not from role)
    final isSelectedForGrant = _selectedPermissionsToGrant.contains(permission);
    final isSelectedForRevoke = _selectedPermissionsToRevoke.contains(permission);
    final isSelected = isSelectedForGrant || isSelectedForRevoke;

    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 8),
      color: hasPermission
          ? colorScheme.primaryContainer.withValues(alpha: 0.3)
          : isSelectedForGrant
              ? colorScheme.primaryContainer.withValues(alpha: 0.5)
              : isSelectedForRevoke
                  ? colorScheme.errorContainer.withValues(alpha: 0.3)
                  : colorScheme.surfaceContainerHighest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: hasPermission
              ? colorScheme.primary.withValues(alpha: 0.3)
              : isSelectedForGrant
                  ? colorScheme.primary
                  : isSelectedForRevoke
                      ? colorScheme.error
                      : colorScheme.outline.withValues(alpha: 0.1),
          width: isSelected ? 2 : 1,
        ),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 8,
        ),
        leading: canGrant
            ? Checkbox(
                value: isSelectedForGrant,
                onChanged: (value) {
                  setState(() {
                    if (value == true) {
                      _selectedPermissionsToGrant.add(permission);
                      // Remove from revoke selection if it was there
                      _selectedPermissionsToRevoke.remove(permission);
                    } else {
                      _selectedPermissionsToGrant.remove(permission);
                    }
                  });
                },
                activeColor: colorScheme.primary,
                checkColor: colorScheme.onPrimary,
              )
            : canRevoke
                ? Checkbox(
                    value: isSelectedForRevoke,
                    onChanged: (value) {
                      setState(() {
                        if (value == true) {
                          _selectedPermissionsToRevoke.add(permission);
                          // Remove from grant selection if it was there
                          _selectedPermissionsToGrant.remove(permission);
                        } else {
                          _selectedPermissionsToRevoke.remove(permission);
                        }
                      });
                    },
                    activeColor: colorScheme.error,
                    checkColor: colorScheme.onError,
                  )
                : Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: hasPermission
                          ? colorScheme.primaryContainer
                          : colorScheme.surfaceContainer,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      hasPermission ? Icons.check_circle : Icons.radio_button_unchecked,
                      color: hasPermission
                          ? colorScheme.onPrimaryContainer
                          : colorScheme.onSurfaceVariant,
                      size: 20,
                    ),
                  ),
        title: Text(
          PermissionHelper.getPermissionDisplayName(permission),
          style: theme.textTheme.bodyLarge?.copyWith(
            fontWeight: FontWeight.w600,
            color: colorScheme.onSurface,
          ),
        ),
        subtitle: hasPermission
            ? Row(
                children: [
                  if (fromRole)
                    Container(
                      margin: const EdgeInsets.only(top: 4, right: 8),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: colorScheme.secondaryContainer,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.badge,
                            size: 12,
                            color: colorScheme.onSecondaryContainer,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'From ${_currentRole?.roleName}',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colorScheme.onSecondaryContainer,
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (isIndividual)
                    Container(
                      margin: const EdgeInsets.only(top: 4),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: colorScheme.tertiaryContainer,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.person,
                            size: 12,
                            color: colorScheme.onTertiaryContainer,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'Individual',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colorScheme.onTertiaryContainer,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              )
            : Text(
                'Not granted',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
        trailing: const SizedBox.shrink(), // No trailing button needed - use checkboxes
      ),
    );
  }

  Widget _buildAuditLogSection() {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.history,
                  color: colorScheme.primary,
                  size: 24,
                ),
                const SizedBox(width: 12),
                Text(
                  'Permission Audit Log',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: colorScheme.onSurface,
                  ),
                ),
                const Spacer(),
                if (_auditLogs.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: colorScheme.secondaryContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '${_auditLogs.length} entries',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colorScheme.onSecondaryContainer,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            if (_auditLogs.isEmpty)
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Center(
                  child: Column(
                    children: [
                      Icon(
                        Icons.history_outlined,
                        size: 48,
                        color: colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'No audit logs available',
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else
              ..._auditLogs.take(10).map((log) => _buildAuditLogRow(log)),
          ],
        ),
      ),
    );
  }

  Widget _buildAuditLogRow(PermissionAuditLog log) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final assignerName = log.performedByUserId != null
        ? (_userNameCache[log.performedByUserId!] ?? 'Loading...')
        : null;
    final actionColor = _getAuditLogColor(log.action);
    final isPositive = log.action == 'grant' || log.action == 'role_assigned';
    
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      color: colorScheme.surfaceContainerHighest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: actionColor.withValues(alpha: 0.3),
          width: 1.5,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: actionColor.withValues(alpha: 0.2),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    _getAuditLogIcon(log.action),
                    color: actionColor,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _getAuditLogDescription(log),
                        style: theme.textTheme.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(
                            Icons.access_time,
                            size: 14,
                            color: colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            Helpers.formatDateTime(log.performedAt),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: isPositive
                        ? colorScheme.primaryContainer
                        : colorScheme.errorContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    log.action.toUpperCase(),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: isPositive
                          ? colorScheme.onPrimaryContainer
                          : colorScheme.onErrorContainer,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
              ],
            ),
            if (log.performedByUserId != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainer,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.person_outline,
                      size: 16,
                      color: colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Assigned by: $assignerName',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (log.reason != null && log.reason!.isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainer,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: colorScheme.outline.withValues(alpha: 0.2),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.note_outlined,
                      size: 16,
                      color: colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Reason',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            log.reason!,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurface,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  IconData _getAuditLogIcon(String action) {
    switch (action) {
      case 'grant':
        return Icons.add_circle;
      case 'revoke':
        return Icons.remove_circle;
      case 'role_assigned':
        return Icons.assignment_ind;
      case 'role_removed':
        return Icons.person_remove;
      default:
        return Icons.info;
    }
  }

  Color _getAuditLogColor(String action) {
    switch (action) {
      case 'grant':
      case 'role_assigned':
        return Colors.green;
      case 'revoke':
      case 'role_removed':
        return Colors.red;
      default:
        return Colors.blue;
    }
  }

  String _getAuditLogDescription(PermissionAuditLog log) {
    switch (log.action) {
      case 'grant':
        return 'Permission granted: ${log.permission}';
      case 'revoke':
        return 'Permission revoked: ${log.permission}';
      case 'role_assigned':
        return 'Role assigned: ${log.roleName}';
      case 'role_removed':
        return 'Role removed: ${log.roleName}';
      default:
        return 'Action: ${log.action}';
    }
  }

  /// Show a dialog to get a reason from the user
  Future<String?> _showReasonDialog({
    required String title,
    required String message,
  }) async {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final TextEditingController reasonController = TextEditingController();
    
    return showDialog<String>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          backgroundColor: colorScheme.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: Row(
            children: [
              Icon(
                Icons.info_outline,
                color: colorScheme.primary,
                size: 24,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: colorScheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: colorScheme.primaryContainer.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.message_outlined,
                        size: 20,
                        color: colorScheme.onPrimaryContainer,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          message,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colorScheme.onSurface,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                TextField(
                controller: reasonController,
                decoration: InputDecoration(
                  labelText: 'Reason',
                  hintText: 'Enter the reason for this action...',
                  prefixIcon: Icon(
                    Icons.edit_note,
                    color: colorScheme.primary,
                  ),
                  filled: true,
                  fillColor: colorScheme.surfaceContainerHighest,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(
                      color: colorScheme.outline.withValues(alpha: 0.3),
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(
                      color: colorScheme.primary,
                      width: 2,
                    ),
                  ),
                ),
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: colorScheme.onSurface,
                ),
                maxLines: 3,
                autofocus: true,
              ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              style: TextButton.styleFrom(
                foregroundColor: colorScheme.onSurfaceVariant,
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 12,
                ),
              ),
              child: const Text('Cancel'),
            ),
            FilledButton.icon(
              onPressed: () {
                final reason = reasonController.text.trim();
                if (reason.isNotEmpty) {
                  Navigator.of(context).pop(reason);
                } else {
                  Helpers.showErrorSnackbar(
                    context,
                    'Please provide a reason',
                  );
                }
              },
              icon: const Icon(Icons.check, size: 18),
              label: const Text('Confirm'),
              style: FilledButton.styleFrom(
                backgroundColor: colorScheme.primary,
                foregroundColor: colorScheme.onPrimary,
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 12,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  /// Preload user names for all audit logs
  Future<void> _preloadUserNames(List<PermissionAuditLog> logs) async {
    // Collect all unique user IDs that we need to fetch
    final userIdsToFetch = <String>{};
    for (final log in logs) {
      if (log.performedByUserId != null &&
          !_userNameCache.containsKey(log.performedByUserId!)) {
        userIdsToFetch.add(log.performedByUserId!);
      }
    }

    if (userIdsToFetch.isEmpty) {
      debugPrint('No user IDs to fetch for audit logs');
      return;
    }

    debugPrint('Preloading ${userIdsToFetch.length} user names for audit logs: $userIdsToFetch');

    try {
      final storageProvider = await _storageFactory.getCurrentProvider();
      await storageProvider.initialize();

      // Fetch all users at once
      for (final userId in userIdsToFetch) {
        try {
          debugPrint('Fetching user data for ID: $userId');
          final userData = await storageProvider.selectSingle(
            SupabaseConfig.usersTable,
            equalTo: {'id': userId},
          );

          if (userData != null) {
            final user = ModelAdapter.dbToUser(userData);
            final fullName = user.fullName;
            _userNameCache[userId] = fullName;
            debugPrint('Successfully loaded user: $fullName (ID: $userId)');
          } else {
            // User not found, cache as "Unknown User"
            _userNameCache[userId] = 'Unknown User';
            debugPrint('User not found for ID: $userId');
          }
        } catch (e) {
          debugPrint('Error fetching user $userId: $e');
          _userNameCache[userId] = 'Unknown User';
        }
      }
    } catch (e) {
      debugPrint('Error initializing storage provider for user name lookup: $e');
      // Mark all as unknown if we can't initialize
      for (final userId in userIdsToFetch) {
        if (!_userNameCache.containsKey(userId)) {
          _userNameCache[userId] = 'Unknown User';
        }
      }
    }
  }
}

import 'package:flutter/material.dart';

/// Widget that wraps a button or feature with permission-based disabled state
/// Shows tooltip explaining why feature is unavailable
class PermissionIndicator extends StatelessWidget {
  final Widget child;
  final bool hasPermission;
  final String permissionName;
  final String? customMessage;
  final VoidCallback? onTap;

  const PermissionIndicator({
    super.key,
    required this.child,
    required this.hasPermission,
    required this.permissionName,
    this.customMessage,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    if (hasPermission) {
      return child;
    }

    // Wrap in Tooltip with permission message
    return Tooltip(
      message: customMessage ?? 'Requires "$permissionName" permission',
      preferBelow: false,
      child: Opacity(opacity: 0.5, child: IgnorePointer(child: child)),
    );
  }
}

/// Badge widget to show permission requirements on features
class PermissionBadge extends StatelessWidget {
  final String permissionName;
  final bool hasPermission;
  final IconData? icon;

  const PermissionBadge({
    super.key,
    required this.permissionName,
    required this.hasPermission,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: hasPermission
          ? 'You have "$permissionName" permission'
          : 'Requires "$permissionName" permission',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: hasPermission
              ? Colors.green.withValues(alpha: 0.2 * 255)
              : Colors.orange.withValues(alpha: 0.2 * 255),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: hasPermission ? Colors.green : Colors.orange,
            width: 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon ?? (hasPermission ? Icons.check_circle : Icons.lock),
              size: 14,
              color: hasPermission ? Colors.green : Colors.orange,
            ),
            const SizedBox(width: 4),
            Text(
              permissionName,
              style: TextStyle(
                fontSize: 11,
                color: hasPermission ? Colors.green : Colors.orange,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Enhanced IconButton with permission indicator
class PermissionIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onPressed;
  final bool hasPermission;
  final String permissionName;
  final String? tooltip;
  final Color? color;
  final double? iconSize;

  const PermissionIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    required this.hasPermission,
    required this.permissionName,
    this.tooltip,
    this.color,
    this.iconSize,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: hasPermission
          ? (tooltip ?? '')
          : 'Requires "$permissionName" permission',
      child: IconButton(
        icon: Icon(icon),
        onPressed: hasPermission ? onPressed : null,
        color: color,
        iconSize: iconSize,
        disabledColor: Colors.grey.withValues(alpha: 0.3 * 255),
      ),
    );
  }
}

/// Enhanced ElevatedButton with permission indicator
class PermissionElevatedButton extends StatelessWidget {
  final Widget child;
  final VoidCallback? onPressed;
  final bool hasPermission;
  final String permissionName;
  final ButtonStyle? style;
  final String? customMessage;

  const PermissionElevatedButton({
    super.key,
    required this.child,
    required this.onPressed,
    required this.hasPermission,
    required this.permissionName,
    this.style,
    this.customMessage,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: hasPermission
          ? ''
          : (customMessage ?? 'Requires "$permissionName" permission'),
      child: ElevatedButton(
        onPressed: hasPermission ? onPressed : null,
        style: style,
        child: child,
      ),
    );
  }
}

/// Enhanced FloatingActionButton with permission indicator
class PermissionFAB extends StatelessWidget {
  final Widget child;
  final VoidCallback? onPressed;
  final bool hasPermission;
  final String permissionName;
  final String? tooltip;
  final Color? backgroundColor;

  const PermissionFAB({
    super.key,
    required this.child,
    required this.onPressed,
    required this.hasPermission,
    required this.permissionName,
    this.tooltip,
    this.backgroundColor,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: hasPermission
          ? (tooltip ?? '')
          : 'Requires "$permissionName" permission',
      child: FloatingActionButton(
        onPressed: hasPermission ? onPressed : null,
        backgroundColor: hasPermission
            ? backgroundColor
            : Colors.grey.withValues(alpha: 0.3 * 255),
        child: child,
      ),
    );
  }
}

/// Menu item with permission indicator
class PermissionMenuItem extends StatelessWidget {
  final IconData icon;
  final String title;
  final VoidCallback? onTap;
  final bool hasPermission;
  final String permissionName;
  final Color? iconColor;

  const PermissionMenuItem({
    super.key,
    required this.icon,
    required this.title,
    required this.onTap,
    required this.hasPermission,
    required this.permissionName,
    this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: hasPermission ? '' : 'Requires "$permissionName" permission',
      child: ListTile(
        leading: Icon(
          icon,
          color: hasPermission
              ? iconColor
              : Colors.grey.withValues(alpha: 0.3 * 255),
        ),
        title: Text(
          title,
          style: TextStyle(
            color: hasPermission
                ? null
                : Colors.grey.withValues(alpha: 0.5 * 255),
          ),
        ),
        trailing: hasPermission
            ? null
            : const Icon(Icons.lock, size: 16, color: Colors.orange),
        onTap: hasPermission ? onTap : null,
        enabled: hasPermission,
      ),
    );
  }
}

/// Helper class for permission messages
class PermissionMessages {
  // Quote permissions
  static const String createQuote = 'Create Quote';
  static const String editQuote = 'Edit Quote';
  static const String deleteQuote = 'Delete Quote';
  static const String viewQuote = 'View Quote';
  static const String exportQuote = 'Export Quote';
  static const String emailQuote = 'Email Quote';
  static const String approveQuote = 'Approve Quote';

  // Item permissions
  static const String createItem = 'Create Item';
  static const String editItem = 'Edit Item';
  static const String deleteItem = 'Delete Item';
  static const String viewItem = 'View Item';
  static const String bulkEditItems = 'Bulk Edit Items';
  static const String importItems = 'Import Items';
  static const String exportItems = 'Export Items';

  // Client permissions
  static const String createClient = 'Create Client';
  static const String editClient = 'Edit Client';
  static const String deleteClient = 'Delete Client';
  static const String viewClient = 'View Client';
  static const String bulkEditClients = 'Bulk Edit Clients';
  static const String importClients = 'Import Clients';
  static const String exportClients = 'Export Clients';
  static const String mergeClients = 'Merge Clients';

  // User management permissions
  static const String createUser = 'Create User';
  static const String editUser = 'Edit User';
  static const String deleteUser = 'Delete User';
  static const String viewUsers = 'View Users';
  static const String managePermissions = 'Manage Permissions';
  static const String approveUsers = 'Approve Users';

  // Category permissions
  static const String createCategory = 'Create Category';
  static const String editCategory = 'Edit Category';
  static const String deleteCategory = 'Delete Category';

  // Report permissions
  static const String viewReports = 'View Reports';
  static const String exportReports = 'Export Reports';
  static const String createCustomReports = 'Create Custom Reports';
  static const String scheduleReports = 'Schedule Reports';

  // System administration permissions
  static const String viewSystemSettings = 'View System Settings';
  static const String editSystemSettings = 'Edit System Settings';
  static const String manageDatabase = 'Manage Database';
  static const String viewSystemLogs = 'View System Logs';
  static const String clearCache = 'Clear Cache';

  // Settings permissions
  static const String editTaxSettings = 'Edit Tax Settings';
  static const String editCompanySettings = 'Edit Company Settings';
  static const String editEmailSettings = 'Edit Email Settings';

  /// Get user-friendly permission name
  static String getFriendlyName(String permission) {
    final map = {
      'createQuote': createQuote,
      'editQuote': editQuote,
      'deleteQuote': deleteQuote,
      'viewQuote': viewQuote,
      'exportQuote': exportQuote,
      'emailQuote': emailQuote,
      'approveQuote': approveQuote,
      'createItem': createItem,
      'editItem': editItem,
      'deleteItem': deleteItem,
      'viewItem': viewItem,
      'bulkEditItems': bulkEditItems,
      'importItems': importItems,
      'exportItems': exportItems,
      'createClient': createClient,
      'editClient': editClient,
      'deleteClient': deleteClient,
      'viewClient': viewClient,
      'bulkEditClients': bulkEditClients,
      'importClients': importClients,
      'exportClients': exportClients,
      'mergeClients': mergeClients,
      'createUser': createUser,
      'editUser': editUser,
      'deleteUser': deleteUser,
      'viewUsers': viewUsers,
      'managePermissions': managePermissions,
      'approveUsers': approveUsers,
      'createCategory': createCategory,
      'editCategory': editCategory,
      'deleteCategory': deleteCategory,
      'viewReports': viewReports,
      'exportReports': exportReports,
      'createCustomReports': createCustomReports,
      'scheduleReports': scheduleReports,
      'viewSystemSettings': viewSystemSettings,
      'editSystemSettings': editSystemSettings,
      'manageDatabase': manageDatabase,
      'viewSystemLogs': viewSystemLogs,
      'clearCache': clearCache,
      'editTaxSettings': editTaxSettings,
      'editCompanySettings': editCompanySettings,
      'editEmailSettings': editEmailSettings,
    };

    return map[permission] ?? permission;
  }
}

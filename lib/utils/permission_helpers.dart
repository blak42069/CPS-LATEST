import 'package:flutter/material.dart';
import '../services/permission_service.dart';
import '../models/permission_model_v2.dart';
import '../widgets/enhanced_feedback.dart';

/// Helper class for permission-related UI operations
class PermissionHelpers {
  static final PermissionService _permissionService = PermissionService();

  /// Check permission and show error if denied
  static Future<bool> checkPermissionWithFeedback(
    BuildContext context,
    Permission permission, {
    String? customMessage,
  }) async {
    final hasPermission = await _permissionService.hasPermission(permission);

    if (!hasPermission && context.mounted) {
      ErrorMessage.showPermissionDenied(
        context,
        permissionName: _getPermissionDisplayName(permission),
        additionalInfo: customMessage,
      );
    }

    return hasPermission;
  }

  /// Execute action if permission is granted
  static Future<void> executeWithPermission(
    BuildContext context,
    Permission permission,
    Future<void> Function() action, {
    String? customMessage,
  }) async {
    final hasPermission = await checkPermissionWithFeedback(
      context,
      permission,
      customMessage: customMessage,
    );

    if (hasPermission) {
      await action();
    }
  }

  /// Execute action with loading indicator
  static Future<T?> executeWithLoading<T>(
    BuildContext context, {
    required String message,
    required Future<T> Function() action,
    String? successMessage,
    bool showSuccessMessage = true,
  }) async {
    LoadingDialog.show(context, message: message);

    try {
      final result = await action();

      if (context.mounted) {
        LoadingDialog.hide(context);

        if (showSuccessMessage && successMessage != null) {
          SuccessMessage.show(context, message: successMessage);
        }
      }

      return result;
    } catch (e) {
      if (context.mounted) {
        LoadingDialog.hide(context);
        ErrorMessage.show(
          context,
          message: 'Operation Failed',
          details: e.toString(),
        );
      }
      return null;
    }
  }

  /// Execute bulk operation with progress
  static Future<Map<String, int>> executeBulkOperation(
    BuildContext context, {
    required String title,
    required List<String> itemIds,
    required Future<void> Function(String id) operation,
    String? successMessage,
  }) async {
    int successCount = 0;
    int failureCount = 0;
    final List<String> errors = [];

    LoadingDialog.show(
      context,
      message: 'Processing ${itemIds.length} items...',
    );

    for (final id in itemIds) {
      try {
        await operation(id);
        successCount++;
      } catch (e) {
        failureCount++;
        errors.add(e.toString());
      }
    }

    if (context.mounted) {
      LoadingDialog.hide(context);

      BulkOperationResultDialog.show(
        context,
        title: title,
        successCount: successCount,
        failureCount: failureCount,
        errors: errors,
      );
    }

    return {'success': successCount, 'failed': failureCount};
  }

  /// Show confirmation dialog for destructive action
  static Future<bool> confirmDestructiveAction(
    BuildContext context, {
    required String title,
    required String message,
    String confirmText = 'Delete',
    IconData icon = Icons.warning,
  }) async {
    return await ConfirmationDialog.show(
      context,
      title: title,
      message: message,
      confirmText: confirmText,
      icon: icon,
      isDangerous: true,
    );
  }

  /// Get user-friendly permission name
  static String _getPermissionDisplayName(Permission permission) {
    final map = {
      Permission.createQuote: 'Create Quote',
      Permission.editQuote: 'Edit Quote',
      Permission.deleteQuote: 'Delete Quote',
      Permission.viewQuote: 'View Quote',
      Permission.exportQuoteExcel: 'Export Quote to Excel',
      Permission.emailQuote: 'Email Quote',
      Permission.approveQuote: 'Approve Quote',
      Permission.createItem: 'Create Item',
      Permission.editItem: 'Edit Item',
      Permission.deleteItem: 'Delete Item',
      Permission.viewItem: 'View Item',
      Permission.bulkEditItems: 'Bulk Edit Items',
      Permission.importItems: 'Import Items',
      Permission.exportItems: 'Export Items',
      Permission.createClient: 'Create Client',
      Permission.editClient: 'Edit Client',
      Permission.deleteClient: 'Delete Client',
      Permission.viewClient: 'View Client',
      Permission.importClients: 'Import Clients',
      Permission.exportClients: 'Export Clients',
      Permission.mergeClients: 'Merge Clients',
      Permission.createUser: 'Create User',
      Permission.editUser: 'Edit User',
      Permission.deleteUser: 'Delete User',
      Permission.viewAllUsers: 'View Users',
      Permission.managePermissions: 'Manage Permissions',
      Permission.approveUserRequest: 'Approve Users',
      Permission.createCategory: 'Create Category',
      Permission.editCategory: 'Edit Category',
      Permission.deleteCategory: 'Delete Category',
      Permission.viewSalesReports: 'View Reports',
      Permission.exportReports: 'Export Reports',
      Permission.createCustomReports: 'Create Custom Reports',
      Permission.scheduleReports: 'Schedule Reports',
      Permission.viewSystemSettings: 'View System Settings',
      Permission.editSystemSettings: 'Edit System Settings',
      Permission.backupDatabase: 'Manage Database',
      Permission.viewSystemLogs: 'View System Logs',
      Permission.clearCache: 'Clear Cache',
      Permission.editTaxSettings: 'Edit Tax Settings',
      Permission.editCompanySettings: 'Edit Company Settings',
      Permission.editEmailSettings: 'Edit Email Settings',
    };

    return map[permission] ?? permission.toString();
  }

  /// Build permission-aware IconButton
  static Widget buildPermissionIconButton({
    required BuildContext context,
    required IconData icon,
    required VoidCallback onPressed,
    required Permission permission,
    String? tooltip,
    Color? color,
  }) {
    return FutureBuilder<bool>(
      future: _permissionService.hasPermission(permission),
      builder: (context, snapshot) {
        final hasPermission = snapshot.data ?? false;

        return Tooltip(
          message: hasPermission
              ? (tooltip ?? '')
              : 'Requires "${_getPermissionDisplayName(permission)}" permission',
          child: IconButton(
            icon: Icon(icon),
            onPressed: hasPermission ? onPressed : null,
            color: color,
            disabledColor: Colors.grey.withValues(alpha: 0.3 * 255),
          ),
        );
      },
    );
  }

  /// Build permission-aware ElevatedButton
  static Widget buildPermissionButton({
    required BuildContext context,
    required Widget child,
    required VoidCallback onPressed,
    required Permission permission,
    ButtonStyle? style,
  }) {
    return FutureBuilder<bool>(
      future: _permissionService.hasPermission(permission),
      builder: (context, snapshot) {
        final hasPermission = snapshot.data ?? false;

        return Tooltip(
          message: hasPermission
              ? ''
              : 'Requires "${_getPermissionDisplayName(permission)}" permission',
          child: ElevatedButton(
            onPressed: hasPermission ? onPressed : null,
            style: style,
            child: child,
          ),
        );
      },
    );
  }

  /// Build permission-aware FloatingActionButton
  static Widget buildPermissionFAB({
    required BuildContext context,
    required Widget child,
    required VoidCallback onPressed,
    required Permission permission,
    String? tooltip,
    Color? backgroundColor,
  }) {
    return FutureBuilder<bool>(
      future: _permissionService.hasPermission(permission),
      builder: (context, snapshot) {
        final hasPermission = snapshot.data ?? false;

        return Tooltip(
          message: hasPermission
              ? (tooltip ?? '')
              : 'Requires "${_getPermissionDisplayName(permission)}" permission',
          child: FloatingActionButton(
            onPressed: hasPermission ? onPressed : null,
            backgroundColor: hasPermission
                ? backgroundColor
                : Colors.grey.withValues(alpha: 0.3 * 255),
            child: child,
          ),
        );
      },
    );
  }

  /// Build permission badge
  static Widget buildPermissionBadge(
    Permission permission,
    bool hasPermission,
  ) {
    return Container(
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
            hasPermission ? Icons.check_circle : Icons.lock,
            size: 14,
            color: hasPermission ? Colors.green : Colors.orange,
          ),
          const SizedBox(width: 4),
          Text(
            _getPermissionDisplayName(permission),
            style: TextStyle(
              fontSize: 11,
              color: hasPermission ? Colors.green : Colors.orange,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

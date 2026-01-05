import '../models/user_model.dart';
import '../services/auth_service.dart';
import '../services/permission_service.dart';
import '../models/permission_model_v2.dart';

/// Service for handling special access permissions
/// Uses the permission system instead of hardcoded user checks
class SpecialAccessService {
  final AuthService _authService = AuthService();
  final PermissionService _permissionService = PermissionService();

  /// Check if current user can backup database (permission-based)
  Future<bool> canBackupDatabase() async {
    return await _permissionService.hasPermission(Permission.backupDatabase);
  }

  /// Check if current user can restore database (permission-based)
  Future<bool> canRestoreDatabase() async {
    return await _permissionService.hasPermission(Permission.restoreDatabase);
  }

  /// Check if current user can view database stats (permission-based)
  Future<bool> canViewDatabaseStats() async {
    return await _permissionService.hasPermission(Permission.viewDatabaseStats);
  }

  /// Check if current user can delete any user's notifications (permission-based)
  /// Regular users can only delete their own notifications
  Future<bool> canDeleteAnyNotification() async {
    return await _permissionService.hasPermission(
      Permission.deleteNotification,
    );
  }

  /// Check if current user can edit integration settings (permission-based)
  Future<bool> canEditIntegrationSettings() async {
    return await _permissionService.hasPermission(
      Permission.editIntegrationSettings,
    );
  }

  /// Check if current user is a super admin (any super admin, not just Jean Burger)
  Future<bool> isSuperAdmin() async {
    try {
      final user = await _authService.getCurrentUser();
      return user?.isAdmin ?? false;
    } catch (e) {
      return false;
    }
  }

  /// Check if current user can edit document numbers
  /// Only super admins can do this, and only for fixing system errors
  Future<bool> canEditDocumentNumbers() async {
    return await isSuperAdmin();
  }

  /// Check if current user can view/edit tax settings
  Future<bool> canManageTaxSettings() async {
    return await isSuperAdmin();
  }

  /// Check if current user can view/edit/test email settings
  Future<bool> canManageEmailSettings() async {
    return await isSuperAdmin();
  }

  /// Check if current user can reset another user's password
  /// Super admins can reset any user's password
  /// Regular users can only reset their own
  Future<bool> canResetUserPassword(String targetUserId) async {
    final currentUser = await _authService.getCurrentUser();

    if (currentUser == null) return false;

    // Super admins can reset anyone's password
    if (currentUser.isAdmin) return true;

    // Regular users can only reset their own password
    return currentUser.id == targetUserId;
  }

  /// Get the current user
  Future<UserModel?> getCurrentUser() async {
    return await _authService.getCurrentUser();
  }

  /// Throw exception if user doesn't have required permission
  /// This method is deprecated - use PermissionService.hasPermission() directly
  @Deprecated('Use PermissionService.hasPermission() instead')
  Future<void> requireJeanBurgerAccess(String feature) async {
    throw Exception(
      'This method is deprecated. Use PermissionService.hasPermission() to check specific permissions.',
    );
  }

  /// Throw exception if user is not a super admin
  Future<void> requireSuperAdminAccess(String feature) async {
    if (!await isSuperAdmin()) {
      throw Exception('Access Denied: Only Super Admins can access $feature.');
    }
  }
}

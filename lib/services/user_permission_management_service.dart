import '../models/permission_model_v2.dart';
import '../models/user_permission_assignment_model.dart';
import '../models/user_model.dart';
import '../utils/error_handler.dart';
import '../utils/logger.dart';
import 'storage/storage_provider.dart';
import 'storage/storage_provider_factory.dart';
import 'permission_service.dart';

/// Service for managing user permissions and roles
/// Only accessible by Super Admins
class UserPermissionManagementService {
  late StorageProvider _storageProvider;
  final StorageProviderFactory _factory = StorageProviderFactory();
  static final Logger _logger = Logger.getLogger(
    'UserPermissionManagementService',
  );
  bool _initialized = false;

  // Current user is passed in to avoid circular dependency with AuthService
  UserModel? _currentUser;

  /// Set the current user for permission checks
  void setCurrentUser(UserModel? user) {
    _currentUser = user;
  }

  Future<void> _initializeProvider() async {
    if (!_initialized) {
      _storageProvider = await _factory.getCurrentProvider();
      await _storageProvider.initialize();
      _initialized = true;
    }
  }

  /// Verify current user is super admin
  Future<void> _requireSuperAdmin() async {
    if (_currentUser == null || !_currentUser!.isAdmin) {
      throw Exception('Only Super Admins can manage user permissions');
    }
  }

  // ==================== ROLE MANAGEMENT ====================

  /// Assign a role to a user
  Future<UserRoleAssignment> assignRole({
    required String userId,
    required String roleName,
    String? reason,
  }) async {
    return await ErrorHandler.handleAsync(() async {
      await _requireSuperAdmin();
      await _initializeProvider();

      final currentUser = _currentUser;
      _logger.i('Assigning role "$roleName" to user $userId');

      // Verify role exists
      final role = Roles.getRoleByName(roleName);
      if (role == null) {
        throw Exception('Invalid role: $roleName');
      }

      // Check if user already has a role
      final existingRoles = await _storageProvider.select(
        'user_roles',
        equalTo: {'user_id': userId},
      );

      UserRoleAssignment assignment;

      if (existingRoles.isNotEmpty) {
        // Update existing role
        final existingRole = UserRoleAssignment.fromMap(existingRoles.first);
        assignment = existingRole.copyWith(
          roleName: roleName,
          assignedByUserId: currentUser!.id,
          assignedAt: DateTime.now(),
        );

        await _storageProvider.update(
          'user_roles',
          assignment.toMap(),
          equalTo: {'id': assignment.id},
        );

        _logger.i(
          'Updated role for user $userId from ${existingRole.roleName} to $roleName',
        );
      } else {
        // Create new role assignment
        assignment = UserRoleAssignment(
          userId: userId,
          roleName: roleName,
          assignedByUserId: currentUser!.id,
        );

        await _storageProvider.insert('user_roles', assignment.toMap());

        _logger.i('Assigned new role "$roleName" to user $userId');
      }

      // Log the action
      await _logPermissionChange(
        userId: userId,
        action: 'role_assigned',
        roleName: roleName,
        performedByUserId: currentUser.id,
        reason: reason,
      );

      // Clear permission cache for this user so changes take effect immediately
      PermissionService().clearCacheForUser(userId);

      return assignment;
    }, context: 'Assigning role');
  }

  /// Remove role from a user
  Future<void> removeRole({required String userId, String? reason}) async {
    return await ErrorHandler.handleAsync(() async {
      await _requireSuperAdmin();
      await _initializeProvider();

      final currentUser = _currentUser;
      _logger.i('Removing role from user $userId');

      // Get current role
      final existingRoles = await _storageProvider.select(
        'user_roles',
        equalTo: {'user_id': userId},
      );

      if (existingRoles.isEmpty) {
        throw Exception('User has no role assigned');
      }

      final existingRole = UserRoleAssignment.fromMap(existingRoles.first);

      await _storageProvider.delete('user_roles', equalTo: {'user_id': userId});

      // Log the action
      await _logPermissionChange(
        userId: userId,
        action: 'role_removed',
        roleName: existingRole.roleName,
        performedByUserId: currentUser!.id,
        reason: reason,
      );

      // Clear permission cache for this user so changes take effect immediately
      PermissionService().clearCacheForUser(userId);

      _logger.i('Removed role from user $userId');
    }, context: 'Removing role');
  }

  /// Get role for a user
  Future<UserRoleAssignment?> getUserRole(String userId) async {
    return await ErrorHandler.handleAsync(() async {
      await _initializeProvider();

      final roles = await _storageProvider.select(
        'user_roles',
        equalTo: {'user_id': userId},
      );

      if (roles.isEmpty) {
        return null;
      }

      return UserRoleAssignment.fromMap(roles.first);
    }, context: 'Getting user role');
  }

  // ==================== PERMISSION MANAGEMENT ====================

  /// Grant a permission to a user
  Future<UserPermissionAssignment> grantPermission({
    required String userId,
    required Permission permission,
    String? reason,
  }) async {
    return await ErrorHandler.handleAsync(() async {
      await _requireSuperAdmin();
      await _initializeProvider();

      final currentUser = _currentUser;
      _logger.i('Granting permission ${permission.name} to user $userId');

      // Check if permission already exists
      final existingPermissions = await _storageProvider.select(
        'user_permissions',
        equalTo: {'user_id': userId, 'permission': permission.name},
      );

      if (existingPermissions.isNotEmpty) {
        throw Exception('User already has this permission');
      }

      // Create permission assignment
      final assignment = UserPermissionAssignment(
        userId: userId,
        permission: permission,
        grantedByUserId: currentUser!.id,
      );

      await _storageProvider.insert('user_permissions', assignment.toMap());

      // Log the action
      await _logPermissionChange(
        userId: userId,
        action: 'grant',
        permission: permission.name,
        performedByUserId: currentUser.id,
        reason: reason,
      );

      // Clear permission cache for this user so changes take effect immediately
      PermissionService().clearCacheForUser(userId);

      _logger.i('Granted permission ${permission.name} to user $userId');
      return assignment;
    }, context: 'Granting permission');
  }

  /// Revoke a permission from a user
  Future<void> revokePermission({
    required String userId,
    required Permission permission,
    String? reason,
  }) async {
    return await ErrorHandler.handleAsync(() async {
      await _requireSuperAdmin();
      await _initializeProvider();

      final currentUser = _currentUser;
      _logger.i('Revoking permission ${permission.name} from user $userId');

      await _storageProvider.delete(
        'user_permissions',
        equalTo: {'user_id': userId, 'permission': permission.name},
      );

      // Log the action
      await _logPermissionChange(
        userId: userId,
        action: 'revoke',
        permission: permission.name,
        performedByUserId: currentUser!.id,
        reason: reason,
      );

      // Clear permission cache for this user so changes take effect immediately
      PermissionService().clearCacheForUser(userId);

      _logger.i('Revoked permission ${permission.name} from user $userId');
    }, context: 'Revoking permission');
  }

  /// Get all permissions for a user
  Future<List<UserPermissionAssignment>> getUserPermissions(
    String userId,
  ) async {
    return await ErrorHandler.handleAsync(() async {
      await _initializeProvider();

      final permissions = await _storageProvider.select(
        'user_permissions',
        equalTo: {'user_id': userId},
      );

      return permissions
          .map((p) => UserPermissionAssignment.fromMap(p))
          .toList();
    }, context: 'Getting user permissions');
  }

  /// Grant multiple permissions to a user
  Future<void> grantMultiplePermissions({
    required String userId,
    required List<Permission> permissions,
    String? reason,
  }) async {
    for (final permission in permissions) {
      try {
        await grantPermission(
          userId: userId,
          permission: permission,
          reason: reason,
        );
      } catch (e) {
        _logger.w('Failed to grant permission ${permission.name}: $e');
        // Continue with other permissions
      }
    }
  }

  /// Revoke multiple permissions from a user
  Future<void> revokeMultiplePermissions({
    required String userId,
    required List<Permission> permissions,
    String? reason,
  }) async {
    for (final permission in permissions) {
      try {
        await revokePermission(
          userId: userId,
          permission: permission,
          reason: reason,
        );
      } catch (e) {
        _logger.w('Failed to revoke permission ${permission.name}: $e');
        // Continue with other permissions
      }
    }
  }

  // ==================== AUDIT LOG ====================

  /// Log a permission change
  Future<void> _logPermissionChange({
    required String userId,
    required String action,
    String? permission,
    String? roleName,
    required String performedByUserId,
    String? reason,
  }) async {
    try {
      final log = PermissionAuditLog(
        userId: userId,
        action: action,
        permission: permission,
        roleName: roleName,
        performedByUserId: performedByUserId,
        reason: reason,
      );

      await _storageProvider.insert('permission_audit_log', log.toMap());
    } catch (e) {
      _logger.e('Failed to log permission change: $e');
      // Don't throw - logging failure shouldn't stop the operation
    }
  }

  /// Get audit log for a user
  Future<List<PermissionAuditLog>> getUserAuditLog(String userId) async {
    return await ErrorHandler.handleAsync(() async {
      await _requireSuperAdmin();
      await _initializeProvider();

      final logs = await _storageProvider.select(
        'permission_audit_log',
        equalTo: {'user_id': userId},
        orderBy: 'performed_at',
        descending: true,
      );

      return logs.map((l) => PermissionAuditLog.fromMap(l)).toList();
    }, context: 'Getting user audit log');
  }

  /// Get all audit logs
  Future<List<PermissionAuditLog>> getAllAuditLogs({
    int? limit,
    DateTime? since,
  }) async {
    return await ErrorHandler.handleAsync(() async {
      await _requireSuperAdmin();
      await _initializeProvider();

      final logs = await _storageProvider.select(
        'permission_audit_log',
        orderBy: 'performed_at',
        descending: true,
        limit: limit,
      );

      var result = logs.map((l) => PermissionAuditLog.fromMap(l)).toList();

      if (since != null) {
        result = result.where((log) => log.performedAt.isAfter(since)).toList();
      }

      return result;
    }, context: 'Getting all audit logs');
  }

  // ==================== HELPER METHODS ====================

  /// Get effective permissions for a user (role permissions + individual permissions)
  Future<Set<Permission>> getEffectivePermissions(String userId) async {
    return await ErrorHandler.handleAsync(() async {
      await _initializeProvider();

      final Set<Permission> effectivePermissions = {};

      // Get role permissions
      final roleAssignment = await getUserRole(userId);
      if (roleAssignment != null) {
        final role = roleAssignment.role;
        if (role != null) {
          effectivePermissions.addAll(role.permissions);
        }
      }

      // Get individual permissions
      final individualPermissions = await getUserPermissions(userId);
      effectivePermissions.addAll(
        individualPermissions.map((p) => p.permission),
      );

      return effectivePermissions;
    }, context: 'Getting effective permissions');
  }

  /// Check if user has a specific permission
  Future<bool> userHasPermission(String userId, Permission permission) async {
    final effectivePermissions = await getEffectivePermissions(userId);
    return effectivePermissions.contains(permission);
  }

  /// Get all users with a specific permission
  Future<List<String>> getUsersWithPermission(Permission permission) async {
    return await ErrorHandler.handleAsync(() async {
      await _requireSuperAdmin();
      await _initializeProvider();

      final assignments = await _storageProvider.select(
        'user_permissions',
        equalTo: {'permission': permission.name},
      );

      return assignments.map((a) => a['user_id'] as String).toSet().toList();
    }, context: 'Getting users with permission');
  }

  /// Get all users with a specific role
  Future<List<String>> getUsersWithRole(String roleName) async {
    return await ErrorHandler.handleAsync(() async {
      await _requireSuperAdmin();
      await _initializeProvider();

      final assignments = await _storageProvider.select(
        'user_roles',
        equalTo: {'role_name': roleName},
      );

      return assignments.map((a) => a['user_id'] as String).toList();
    }, context: 'Getting users with role');
  }

  /// Sync role permissions (grant all permissions from role to user)
  Future<void> syncRolePermissions({
    required String userId,
    required String roleName,
    String? reason,
  }) async {
    return await ErrorHandler.handleAsync(() async {
      await _requireSuperAdmin();
      await _initializeProvider();

      final role = Roles.getRoleByName(roleName);
      if (role == null) {
        throw Exception('Invalid role: $roleName');
      }

      _logger.i('Syncing permissions for role "$roleName" to user $userId');

      // Remove all existing individual permissions
      await _storageProvider.delete(
        'user_permissions',
        equalTo: {'user_id': userId},
      );

      // Grant all role permissions
      await grantMultiplePermissions(
        userId: userId,
        permissions: role.permissions.toList(),
        reason: reason ?? 'Synced from role: $roleName',
      );

      // Clear permission cache for this user so changes take effect immediately
      PermissionService().clearCacheForUser(userId);

      _logger.i(
        'Synced ${role.permissions.length} permissions to user $userId',
      );
    }, context: 'Syncing role permissions');
  }

  /// Get permission summary for a user
  Future<Map<String, dynamic>> getUserPermissionSummary(String userId) async {
    return await ErrorHandler.handleAsync(() async {
      await _initializeProvider();

      final roleAssignment = await getUserRole(userId);
      final individualPermissions = await getUserPermissions(userId);
      final effectivePermissions = await getEffectivePermissions(userId);

      // Group permissions by category
      final Map<PermissionCategory, List<Permission>> permissionsByCategory =
          {};
      for (final permission in effectivePermissions) {
        final category = PermissionHelper.getCategory(permission);
        permissionsByCategory.putIfAbsent(category, () => []).add(permission);
      }

      return {
        'userId': userId,
        'role': roleAssignment?.roleName,
        'rolePermissionCount': roleAssignment?.role?.permissions.length ?? 0,
        'individualPermissionCount': individualPermissions.length,
        'totalEffectivePermissions': effectivePermissions.length,
        'permissionsByCategory': permissionsByCategory.map(
          (category, permissions) => MapEntry(
            PermissionHelper.getCategoryDisplayName(category),
            permissions.map((p) => p.name).toList(),
          ),
        ),
      };
    }, context: 'Getting permission summary');
  }
}

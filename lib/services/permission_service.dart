import '../models/permission_model_v2.dart';
import '../models/user_model.dart';
import 'user_permission_management_service.dart';

/// Service for managing and checking user permissions
/// This service integrates role-based and individual permissions
/// Uses in-memory caching for instant permission checks
class PermissionService {
  // Singleton pattern to ensure all services use the same instance
  static final PermissionService _instance = PermissionService._internal();
  factory PermissionService() => _instance;
  PermissionService._internal();

  final UserPermissionManagementService _permissionManagementService =
      UserPermissionManagementService();

  // Current user is passed in to avoid circular dependency with AuthService
  UserModel? _currentUser;

  // Cached permissions for instant access (no database queries)
  Set<Permission>? _cachedPermissions;
  Role? _cachedRole;
  String? _cachedUserId;
  bool _isLoadingPermissions = false;

  /// Set the current user for permission checks
  /// This will clear the cache and load fresh permissions
  void setCurrentUser(UserModel? user) {
    _currentUser = user;
    // Also update the permission management service
    _permissionManagementService.setCurrentUser(user);

    // Clear cache when user changes
    if (user?.id != _cachedUserId) {
      _cachedPermissions = null;
      _cachedRole = null;
      _cachedUserId = null;
    }
  }

  /// Load and cache permissions for the current user
  /// This should be called once after login for instant permission checks
  Future<void> loadAndCachePermissions() async {
    final user = _currentUser;
    if (user == null) {
      _cachedPermissions = {};
      _cachedRole = null;
      _cachedUserId = null;
      return;
    }

    // Prevent multiple simultaneous loads
    if (_isLoadingPermissions) {
      return;
    }

    // If already cached for this user, skip
    if (_cachedUserId == user.id && _cachedPermissions != null) {
      return;
    }

    _isLoadingPermissions = true;
    try {
      // Load role and permissions in parallel
      final roleFuture = getCurrentUserRole();
      final permissionsFuture = _permissionManagementService
          .getEffectivePermissions(user.id);

      final role = await roleFuture;
      final permissions = await permissionsFuture;

      // Cache the results
      _cachedRole = role;
      _cachedPermissions = permissions;
      _cachedUserId = user.id;
    } catch (e) {
      // On error, use fallback
      final fallbackRole = _currentUser?.isAdmin == true
          ? Roles.superAdmin
          : Roles.salesRep;
      _cachedRole = fallbackRole;
      _cachedPermissions = fallbackRole.permissions;
      _cachedUserId = user.id;
    } finally {
      _isLoadingPermissions = false;
    }
  }

  /// Clear the permission cache (useful after permission changes)
  void clearCache() {
    _cachedPermissions = null;
    _cachedRole = null;
    _cachedUserId = null;
  }

  /// Clear cache for a specific user (useful when their permissions are updated)
  void clearCacheForUser(String userId) {
    if (_cachedUserId == userId) {
      _cachedPermissions = null;
      _cachedRole = null;
      _cachedUserId = null;
    }
  }

  /// Get the current user's role
  /// Uses cached role if available, otherwise loads from database
  Future<Role> getCurrentUserRole() async {
    final user = _currentUser;
    if (user == null) {
      throw Exception('No user logged in');
    }

    // Return cached role if available
    if (_cachedRole != null && _cachedUserId == user.id) {
      return _cachedRole!;
    }

    // Try to get role from database
    try {
      final roleAssignment = await _permissionManagementService.getUserRole(
        user.id,
      );
      if (roleAssignment != null && roleAssignment.role != null) {
        _cachedRole = roleAssignment.role!;
        _cachedUserId = user.id;
        return _cachedRole!;
      }
    } catch (e) {
      // Fall back to isAdmin flag
    }

    // Fallback: use isAdmin flag to determine role
    final role = user.isAdmin ? Roles.superAdmin : Roles.salesRep;
    _cachedRole = role;
    _cachedUserId = user.id;
    return role;
  }

  /// Get effective permissions for current user (role + individual permissions)
  /// Uses cached permissions if available for instant access
  Future<Set<Permission>> getEffectivePermissions() async {
    final user = _currentUser;
    if (user == null) {
      return {};
    }

    // Return cached permissions if available
    if (_cachedPermissions != null && _cachedUserId == user.id) {
      return _cachedPermissions!;
    }

    // Load from database if not cached
    try {
      final permissions = await _permissionManagementService
          .getEffectivePermissions(user.id);
      _cachedPermissions = permissions;
      _cachedUserId = user.id;
      return permissions;
    } catch (e) {
      // Fallback to role-based permissions only
      final role = await getCurrentUserRole();
      final permissions = role.permissions;
      _cachedPermissions = permissions;
      _cachedUserId = user.id;
      return permissions;
    }
  }

  /// Get effective permissions synchronously (from cache)
  /// Returns null if not cached - use getEffectivePermissions() to load
  Set<Permission>? getEffectivePermissionsSync() {
    if (_cachedUserId == _currentUser?.id && _cachedPermissions != null) {
      return _cachedPermissions;
    }
    return null;
  }

  /// Check if current user has a specific permission
  /// Uses cached permissions for instant checks (no database query)
  Future<bool> hasPermission(Permission permission) async {
    try {
      final user = _currentUser;
      if (user == null) {
        return false;
      }

      // Try cached permissions first (instant check)
      if (_cachedPermissions != null && _cachedUserId == user.id) {
        final result = _cachedPermissions!.contains(permission);
        return result;
      }

      // If not cached, load and check
      final effectivePermissions = await getEffectivePermissions();
      final result = effectivePermissions.contains(permission);
      return result;
    } catch (e) {
      return false;
    }
  }

  /// Check if current user has a specific permission (synchronous, from cache)
  /// Returns false if not cached - use hasPermission() for guaranteed check
  bool hasPermissionSync(Permission permission) {
    if (_cachedUserId == _currentUser?.id && _cachedPermissions != null) {
      return _cachedPermissions!.contains(permission);
    }
    return false;
  }

  /// Check if current user has any of the specified permissions
  /// Uses cached permissions for instant checks
  Future<bool> hasAnyPermission(List<Permission> permissions) async {
    try {
      // Try cached permissions first
      if (_cachedPermissions != null && _cachedUserId == _currentUser?.id) {
        return permissions.any((p) => _cachedPermissions!.contains(p));
      }

      final effectivePermissions = await getEffectivePermissions();
      return permissions.any((p) => effectivePermissions.contains(p));
    } catch (e) {
      return false;
    }
  }

  /// Check if current user has all of the specified permissions
  /// Uses cached permissions for instant checks
  Future<bool> hasAllPermissions(List<Permission> permissions) async {
    try {
      // Try cached permissions first
      if (_cachedPermissions != null && _cachedUserId == _currentUser?.id) {
        return permissions.every((p) => _cachedPermissions!.contains(p));
      }

      final effectivePermissions = await getEffectivePermissions();
      return permissions.every((p) => effectivePermissions.contains(p));
    } catch (e) {
      return false;
    }
  }

  /// Require a specific permission, throw exception if not granted
  Future<void> requirePermission(Permission permission) async {
    final hasAccess = await hasPermission(permission);
    if (!hasAccess) {
      throw PermissionDeniedException(
        'You do not have permission to ${_getPermissionDescription(permission)}',
      );
    }
  }

  /// Require any of the specified permissions, throw exception if none granted
  Future<void> requireAnyPermission(List<Permission> permissions) async {
    final hasAccess = await hasAnyPermission(permissions);
    if (!hasAccess) {
      throw PermissionDeniedException(
        'You do not have the required permissions for this action',
      );
    }
  }

  /// Require all of the specified permissions, throw exception if any missing
  Future<void> requireAllPermissions(List<Permission> permissions) async {
    final hasAccess = await hasAllPermissions(permissions);
    if (!hasAccess) {
      throw PermissionDeniedException(
        'You do not have all the required permissions for this action',
      );
    }
  }

  /// Check if user can perform an action, with user-friendly error message
  Future<PermissionCheckResult> canPerformAction(
    Permission permission, {
    String? actionDescription,
  }) async {
    try {
      final hasAccess = await hasPermission(permission);
      if (hasAccess) {
        return PermissionCheckResult(
          granted: true,
          message: 'Permission granted',
        );
      } else {
        return PermissionCheckResult(
          granted: false,
          message: actionDescription != null
              ? 'You do not have permission to $actionDescription'
              : 'You do not have permission to ${_getPermissionDescription(permission)}',
        );
      }
    } catch (e) {
      return PermissionCheckResult(
        granted: false,
        message: 'Error checking permissions: ${e.toString()}',
      );
    }
  }

  /// Get user-friendly description of a permission
  String _getPermissionDescription(Permission permission) {
    switch (permission) {
      // Quote permissions
      case Permission.createQuote:
        return 'create quotes';
      case Permission.editQuote:
        return 'edit quotes';
      case Permission.deleteQuote:
        return 'delete quotes';
      case Permission.viewQuote:
        return 'view quotes';
      case Permission.approveQuote:
        return 'approve quotes';
      case Permission.convertQuoteToInvoice:
        return 'convert quotes to invoices';

      // Item permissions
      case Permission.createItem:
        return 'create items';
      case Permission.editItem:
        return 'edit items';
      case Permission.deleteItem:
        return 'delete items';
      case Permission.viewItem:
        return 'view items';

      // Client permissions
      case Permission.createClient:
        return 'create clients';
      case Permission.editClient:
        return 'edit clients';
      case Permission.deleteClient:
        return 'delete clients';
      case Permission.viewClient:
        return 'view clients';

      // User management permissions
      case Permission.createUser:
        return 'create users';
      case Permission.editUser:
        return 'edit users';
      // deleteUser permission removed per business rules
      case Permission.viewUser:
        return 'view users';
      case Permission.approveUserRequest:
        return 'approve user requests';
      case Permission.rejectUserRequest:
        return 'reject user requests';

      // Admin permissions
      case Permission.accessAdminPanel:
        return 'access admin panel';
      case Permission.managePermissions:
        return 'manage permissions';
      case Permission.viewSalesReports:
        return 'view sales reports';
      case Permission.exportReports:
        return 'export reports';

      // Version history permissions
      case Permission.viewQuoteVersionHistory:
        return 'view quote version history';
      case Permission.restoreQuoteVersion:
        return 'restore quote versions';

      // Default case for any other permissions
      default:
        return permission
            .toString()
            .replaceAll('Permission.', '')
            .replaceAll(RegExp(r'([A-Z])'), ' \$1')
            .trim()
            .toLowerCase();
    }
  }

  /// Get all permissions for current user
  Future<Set<Permission>> getCurrentUserPermissions() async {
    final role = await getCurrentUserRole();
    return role.permissions;
  }

  /// Get role name for current user
  Future<String> getCurrentUserRoleName() async {
    final role = await getCurrentUserRole();
    return role.name;
  }

  /// Check if current user is admin (backward compatibility)
  Future<bool> isAdmin() async {
    final user = _currentUser;
    return user?.isAdmin ?? false;
  }

  /// Check if current user is super admin
  Future<bool> isSuperAdmin() async {
    final role = await getCurrentUserRole();
    return role == Roles.superAdmin;
  }
}

/// Result of a permission check
class PermissionCheckResult {
  final bool granted;
  final String message;

  const PermissionCheckResult({required this.granted, required this.message});

  bool get denied => !granted;
}

/// Exception thrown when permission is denied
class PermissionDeniedException implements Exception {
  final String message;

  const PermissionDeniedException(this.message);

  @override
  String toString() => message;
}

import 'package:uuid/uuid.dart';
import 'permission_model_v2.dart';

/// Model representing a permission assigned to a user
class UserPermissionAssignment {
  final String id;
  final String userId;
  final Permission permission;
  final String? grantedByUserId;
  final DateTime grantedAt;
  final DateTime createdAt;
  final DateTime updatedAt;

  UserPermissionAssignment({
    String? id,
    required this.userId,
    required this.permission,
    this.grantedByUserId,
    DateTime? grantedAt,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) : id = id ?? const Uuid().v4(),
       grantedAt = grantedAt ?? DateTime.now(),
       createdAt = createdAt ?? DateTime.now(),
       updatedAt = updatedAt ?? DateTime.now();

  /// Create from database map
  factory UserPermissionAssignment.fromMap(Map<String, dynamic> map) {
    return UserPermissionAssignment(
      id: map['id'] as String,
      userId: map['user_id'] as String,
      permission: Permission.values.firstWhere(
        (p) => p.name == map['permission'],
        orElse: () =>
            throw Exception('Invalid permission: ${map['permission']}'),
      ),
      grantedByUserId: map['granted_by_user_id'] as String?,
      grantedAt: DateTime.parse(map['granted_at'] as String),
      createdAt: DateTime.parse(map['created_at'] as String),
      updatedAt: DateTime.parse(map['updated_at'] as String),
    );
  }

  /// Convert to database map
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'user_id': userId,
      'permission': permission.name,
      'granted_by_user_id': grantedByUserId,
      'granted_at': grantedAt.toIso8601String(),
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  /// Get display name for the permission
  String get permissionDisplayName {
    return PermissionHelper.getPermissionDisplayName(permission);
  }

  /// Get category for the permission
  PermissionCategory get permissionCategory {
    return PermissionHelper.getCategory(permission);
  }

  UserPermissionAssignment copyWith({
    String? id,
    String? userId,
    Permission? permission,
    String? grantedByUserId,
    DateTime? grantedAt,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return UserPermissionAssignment(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      permission: permission ?? this.permission,
      grantedByUserId: grantedByUserId ?? this.grantedByUserId,
      grantedAt: grantedAt ?? this.grantedAt,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

/// Model representing a role assigned to a user
class UserRoleAssignment {
  final String id;
  final String userId;
  final String roleName;
  final String? assignedByUserId;
  final DateTime assignedAt;
  final DateTime createdAt;
  final DateTime updatedAt;

  UserRoleAssignment({
    String? id,
    required this.userId,
    required this.roleName,
    this.assignedByUserId,
    DateTime? assignedAt,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) : id = id ?? const Uuid().v4(),
       assignedAt = assignedAt ?? DateTime.now(),
       createdAt = createdAt ?? DateTime.now(),
       updatedAt = updatedAt ?? DateTime.now();

  /// Create from database map
  factory UserRoleAssignment.fromMap(Map<String, dynamic> map) {
    return UserRoleAssignment(
      id: map['id'] as String,
      userId: map['user_id'] as String,
      roleName: map['role_name'] as String,
      assignedByUserId: map['assigned_by_user_id'] as String?,
      assignedAt: DateTime.parse(map['assigned_at'] as String),
      createdAt: DateTime.parse(map['created_at'] as String),
      updatedAt: DateTime.parse(map['updated_at'] as String),
    );
  }

  /// Convert to database map
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'user_id': userId,
      'role_name': roleName,
      'assigned_by_user_id': assignedByUserId,
      'assigned_at': assignedAt.toIso8601String(),
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  /// Get the Role object for this assignment
  Role? get role {
    return Roles.getRoleByName(roleName);
  }

  UserRoleAssignment copyWith({
    String? id,
    String? userId,
    String? roleName,
    String? assignedByUserId,
    DateTime? assignedAt,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return UserRoleAssignment(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      roleName: roleName ?? this.roleName,
      assignedByUserId: assignedByUserId ?? this.assignedByUserId,
      assignedAt: assignedAt ?? this.assignedAt,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

/// Model representing an audit log entry for permission changes
class PermissionAuditLog {
  final String id;
  final String userId;
  final String action; // 'grant', 'revoke', 'role_assigned', 'role_removed'
  final String? permission;
  final String? roleName;
  final String? performedByUserId;
  final DateTime performedAt;
  final String? reason;
  final DateTime createdAt;

  PermissionAuditLog({
    String? id,
    required this.userId,
    required this.action,
    this.permission,
    this.roleName,
    this.performedByUserId,
    DateTime? performedAt,
    this.reason,
    DateTime? createdAt,
  }) : id = id ?? const Uuid().v4(),
       performedAt = performedAt ?? DateTime.now(),
       createdAt = createdAt ?? DateTime.now();

  /// Create from database map
  factory PermissionAuditLog.fromMap(Map<String, dynamic> map) {
    return PermissionAuditLog(
      id: map['id'] as String,
      userId: map['user_id'] as String,
      action: map['action'] as String,
      permission: map['permission'] as String?,
      roleName: map['role_name'] as String?,
      performedByUserId: map['performed_by_user_id'] as String?,
      performedAt: DateTime.parse(map['performed_at'] as String),
      reason: map['reason'] as String?,
      createdAt: DateTime.parse(map['created_at'] as String),
    );
  }

  /// Convert to database map
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'user_id': userId,
      'action': action,
      'permission': permission,
      'role_name': roleName,
      'performed_by_user_id': performedByUserId,
      'performed_at': performedAt.toIso8601String(),
      'reason': reason,
      'created_at': createdAt.toIso8601String(),
    };
  }

  /// Get user-friendly description of the action
  String get actionDescription {
    switch (action) {
      case 'grant':
        return 'Permission granted: $permission';
      case 'revoke':
        return 'Permission revoked: $permission';
      case 'role_assigned':
        return 'Role assigned: $roleName';
      case 'role_removed':
        return 'Role removed: $roleName';
      default:
        return 'Unknown action: $action';
    }
  }

  PermissionAuditLog copyWith({
    String? id,
    String? userId,
    String? action,
    String? permission,
    String? roleName,
    String? performedByUserId,
    DateTime? performedAt,
    String? reason,
    DateTime? createdAt,
  }) {
    return PermissionAuditLog(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      action: action ?? this.action,
      permission: permission ?? this.permission,
      roleName: roleName ?? this.roleName,
      performedByUserId: performedByUserId ?? this.performedByUserId,
      performedAt: performedAt ?? this.performedAt,
      reason: reason ?? this.reason,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}

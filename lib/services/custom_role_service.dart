import '../models/custom_role_model.dart';
import '../utils/error_handler.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import 'permission_service.dart';

/// Service for managing custom roles
class CustomRoleService {
  static final CustomRoleService _instance = CustomRoleService._internal();
  factory CustomRoleService() => _instance;
  CustomRoleService._internal();

  SupabaseClient get _supabase => Supabase.instance.client;

  /// Get all roles
  Future<List<CustomRoleModel>> getAllRoles() async {
    return await ErrorHandler.handleAsync(() async {
      final response = await _supabase
          .from('custom_roles')
          .select()
          .order('created_at', ascending: false);

      return (response as List<dynamic>)
          .map((json) => CustomRoleModel.fromJson(json as Map<String, dynamic>))
          .toList();
    }, context: 'CustomRoleService.getAllRoles');
  }

  /// Get active roles only
  Future<List<CustomRoleModel>> getActiveRoles() async {
    return await ErrorHandler.handleAsync(() async {
      final response = await _supabase
          .from('custom_roles')
          .select()
          .eq('is_active', true)
          .order('created_at', ascending: false);

      return (response as List<dynamic>)
          .map((json) => CustomRoleModel.fromJson(json as Map<String, dynamic>))
          .toList();
    }, context: 'CustomRoleService.getActiveRoles');
  }

  /// Get role by ID
  Future<CustomRoleModel?> getRoleById(String id) async {
    return await ErrorHandler.handleAsync(() async {
      final response = await _supabase
          .from('custom_roles')
          .select()
          .eq('id', id)
          .single();

      return CustomRoleModel.fromJson(response);
    }, context: 'CustomRoleService.getRoleById');
  }

  /// Create new role
  Future<CustomRoleModel> createRole(CustomRoleModel role) async {
    return await ErrorHandler.handleAsync(() async {
      final response = await _supabase
          .from('custom_roles')
          .insert(role.toJson())
          .select()
          .single();

      return CustomRoleModel.fromJson(response);
    }, context: 'CustomRoleService.createRole');
  }

  /// Update role
  Future<CustomRoleModel> updateRole(CustomRoleModel role) async {
    return await ErrorHandler.handleAsync(() async {
      if (role.isSystemRole) {
        throw Exception('System roles cannot be modified');
      }

      final updatedRole = role.copyWith(updatedAt: DateTime.now());

      final response = await _supabase
          .from('custom_roles')
          .update(updatedRole.toJson())
          .eq('id', role.id)
          .select()
          .single();

      return CustomRoleModel.fromJson(response);
    }, context: 'CustomRoleService.updateRole');
  }

  /// Delete role
  Future<void> deleteRole(String id) async {
    return await ErrorHandler.handleAsync(() async {
      final role = await getRoleById(id);
      if (role == null) {
        throw Exception('Role not found');
      }

      if (role.isSystemRole) {
        throw Exception('System roles cannot be deleted');
      }

      if (role.userCount > 0) {
        throw Exception('Cannot delete role with assigned users');
      }

      await _supabase.from('custom_roles').delete().eq('id', id);
    }, context: 'CustomRoleService.deleteRole');
  }

  /// Assign role to user
  Future<void> assignRoleToUser(
    String userId,
    String roleId,
    String assignedBy,
  ) async {
    return await ErrorHandler.handleAsync(() async {
      await _supabase.from('user_role_assignments').insert({
        'id': const Uuid().v4(),
        'user_id': userId,
        'role_id': roleId,
        'assigned_by': assignedBy,
        'assigned_at': DateTime.now().toIso8601String(),
      });

      // Update user count
      await _updateRoleUserCount(roleId);

      // Clear permission cache for this user so changes take effect immediately
      PermissionService().clearCacheForUser(userId);
    }, context: 'CustomRoleService.assignRoleToUser');
  }

  /// Remove role from user
  Future<void> removeRoleFromUser(String userId, String roleId) async {
    return await ErrorHandler.handleAsync(() async {
      await _supabase
          .from('user_role_assignments')
          .delete()
          .eq('user_id', userId)
          .eq('role_id', roleId);

      // Update user count
      await _updateRoleUserCount(roleId);

      // Clear permission cache for this user so changes take effect immediately
      PermissionService().clearCacheForUser(userId);
    }, context: 'CustomRoleService.removeRoleFromUser');
  }

  /// Get roles for user
  Future<List<CustomRoleModel>> getUserRoles(String userId) async {
    return await ErrorHandler.handleAsync(() async {
      final assignments = await _supabase
          .from('user_role_assignments')
          .select('role_id')
          .eq('user_id', userId);

      final roleIds = (assignments as List)
          .map((a) => a['role_id'] as String)
          .toList();

      if (roleIds.isEmpty) return [];

      final response = await _supabase
          .from('custom_roles')
          .select()
          .inFilter('id', roleIds);

      return (response as List<dynamic>)
          .map((json) => CustomRoleModel.fromJson(json as Map<String, dynamic>))
          .toList();
    }, context: 'CustomRoleService.getUserRoles');
  }

  /// Get users for role
  Future<List<String>> getRoleUsers(String roleId) async {
    return await ErrorHandler.handleAsync(() async {
      final assignments = await _supabase
          .from('user_role_assignments')
          .select('user_id')
          .eq('role_id', roleId);

      return (assignments as List).map((a) => a['user_id'] as String).toList();
    }, context: 'CustomRoleService.getRoleUsers');
  }

  /// Get permissions for role
  Future<List<String>> getRolePermissions(String roleId) async {
    return await ErrorHandler.handleAsync(() async {
      final role = await getRoleById(roleId);
      return role?.permissionIds ?? [];
    }, context: 'CustomRoleService.getRolePermissions');
  }

  /// Update role user count
  Future<void> _updateRoleUserCount(String roleId) async {
    final users = await getRoleUsers(roleId);

    await _supabase
        .from('custom_roles')
        .update({
          'user_count': users.length,
          'updated_at': DateTime.now().toIso8601String(),
        })
        .eq('id', roleId);
  }

  /// Toggle role active status
  Future<void> toggleRoleStatus(String id, bool isActive) async {
    return await ErrorHandler.handleAsync(() async {
      await _supabase
          .from('custom_roles')
          .update({
            'is_active': isActive,
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', id);
    }, context: 'CustomRoleService.toggleRoleStatus');
  }
}

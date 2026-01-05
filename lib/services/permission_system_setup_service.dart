import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/permission_model_v2.dart';
import '../utils/logger.dart';
import '../utils/supabase_config.dart';

/// Service for setting up and managing the permission system
/// This handles the initial setup and ongoing maintenance of roles and permissions
class PermissionSystemSetupService {
  final SupabaseClient _supabase = Supabase.instance.client;
  static final Logger _logger = Logger.getLogger(
    'PermissionSystemSetupService',
  );

  /// Run the complete permission system setup
  /// This should be called once during app initialization or from an admin panel
  Future<Map<String, dynamic>> setupPermissionSystem() async {
    try {
      _logger.i('Starting permission system setup...');

      // Step 1: Verify tables exist
      await _verifyTablesExist();

      // Step 2: Seed predefined roles
      final rolesCreated = await _seedPredefinedRoles();

      // Step 3: Auto-assign Jean Burger as Super Admin
      final jeanAssigned = await _assignJeanBurgerAsSuperAdmin();

      // Step 4: Migrate existing users
      final usersMigrated = await _migrateExistingUsers();

      // Step 5: Update user counts
      await _updateRoleUserCounts();

      _logger.i('Permission system setup complete!');

      return {
        'success': true,
        'rolesCreated': rolesCreated,
        'jeanAssigned': jeanAssigned,
        'usersMigrated': usersMigrated,
        'message': 'Permission system setup completed successfully',
      };
    } catch (e) {
      _logger.e('Error setting up permission system', e);
      return {
        'success': false,
        'error': e.toString(),
        'message': 'Failed to setup permission system',
      };
    }
  }

  /// Verify that required tables exist
  Future<void> _verifyTablesExist() async {
    try {
      // Try to query custom_roles table
      await _supabase.from('custom_roles').select('id').limit(1);
      _logger.i('✓ custom_roles table exists');
    } catch (e) {
      throw Exception(
        'custom_roles table does not exist. Please run the migration first.',
      );
    }

    try {
      // Try to query user_role_assignments table
      await _supabase.from('user_role_assignments').select('id').limit(1);
      _logger.i('✓ user_role_assignments table exists');
    } catch (e) {
      throw Exception(
        'user_role_assignments table does not exist. Please run the migration first.',
      );
    }
  }

  /// Seed predefined roles with all permissions
  /// Ensures Super Admin role always has ALL permissions
  Future<int> _seedPredefinedRoles() async {
    int rolesCreated = 0;

    // Get all predefined roles
    final roles = Roles.getAllRoles();

    for (final role in roles) {
      try {
        // Convert permissions to string list
        List<String> permissionIds;

        // Special handling for Super Admin - ensure it has ALL permissions
        if (role.name == 'Super Admin') {
          // Ensure Super Admin has ALL permissions, even if new ones are added
          permissionIds = Permission.values.map((p) => p.name).toList();
          _logger.i(
            '✓ Super Admin role configured with ALL ${permissionIds.length} permissions',
          );
        } else {
          permissionIds = role.permissions.map((p) => p.name).toList();
        }

        // Check if role already exists
        final existingRole = await _supabase
            .from('custom_roles')
            .select()
            .eq('name', role.name)
            .maybeSingle();

        if (existingRole == null) {
          // Create new role
          await _supabase.from('custom_roles').insert({
            'name': role.name,
            'description': role.description,
            'permission_ids': permissionIds,
            'is_system_role': true,
            'is_active': true,
          });

          _logger.i(
            '✓ Created role: ${role.name} with ${permissionIds.length} permissions',
          );
          rolesCreated++;
        } else {
          // Update existing role with latest permissions
          // For Super Admin, always ensure it has ALL permissions
          if (role.name == 'Super Admin') {
            final currentPermissions =
                (existingRole['permission_ids'] as List<dynamic>? ?? [])
                    .map((p) => p.toString())
                    .toSet();
            final allPermissions = Permission.values.map((p) => p.name).toSet();

            // Check if Super Admin is missing any permissions
            if (currentPermissions.length != allPermissions.length ||
                !currentPermissions.containsAll(allPermissions)) {
              _logger.i(
                '⚠ Super Admin role missing permissions. Updating to include ALL permissions...',
              );
            }
          }

          await _supabase
              .from('custom_roles')
              .update({
                'description': role.description,
                'permission_ids': permissionIds,
                'is_system_role': true,
                'is_active': true,
                'updated_at': DateTime.now().toIso8601String(),
              })
              .eq('name', role.name);

          _logger.i(
            '✓ Updated role: ${role.name} with ${permissionIds.length} permissions',
          );
        }
      } catch (e) {
        _logger.e('✗ Error creating/updating role ${role.name}', e);
      }
    }

    return rolesCreated;
  }

  /// Auto-assign Primary Admin as Super Admin
  /// This ensures the primary admin always has the Super Admin role with ALL permissions
  /// Primary admin is determined by:
  /// 1. PRIMARY_ADMIN_EMAIL environment variable (if set)
  /// 2. First user with isAdmin=true (fallback)
  Future<bool> _assignJeanBurgerAsSuperAdmin() async {
    try {
      // Get primary admin email from config (environment variable)
      final primaryAdminEmail = _getPrimaryAdminEmail();

      Map<String, dynamic>? primaryAdminUser;

      if (primaryAdminEmail != null) {
        // Try to find user by configured email
        primaryAdminUser = await _supabase
            .from('users')
            .select()
            .eq('email', primaryAdminEmail)
            .maybeSingle();

        if (primaryAdminUser == null) {
          _logger.w(
            '⚠ Primary admin user not found with email: $primaryAdminEmail',
          );
        }
      }

      // Fallback: Find first admin user if primary admin email not configured or not found
      if (primaryAdminUser == null) {
        final adminUsers = await _supabase
            .from('users')
            .select()
            .eq('isAdmin', true)
            .order('created_at')
            .limit(1);

        if (adminUsers.isNotEmpty) {
          primaryAdminUser = adminUsers[0];
          _logger.i(
            '✓ Using first admin user as primary admin: ${primaryAdminUser['email']}',
          );
        }
      }

      if (primaryAdminUser == null) {
        _logger.w('⚠ No admin user found to assign as Super Admin');
        return false;
      }

      final primaryAdminUserId = primaryAdminUser['id'] as String;
      final primaryAdminEmailValue = primaryAdminUser['email'] as String?;

      // Get Super Admin role - ensure it exists first
      final superAdminRole = await _supabase
          .from('custom_roles')
          .select()
          .eq('name', 'Super Admin')
          .maybeSingle();

      if (superAdminRole == null) {
        _logger.w(
          '⚠ Super Admin role not found. Please run role seeding first.',
        );
        return false;
      }

      final superAdminRoleId = superAdminRole['id'] as String;

      // Remove any existing role assignments for primary admin (to ensure clean state)
      // Then assign Super Admin role
      final existingAssignments = await _supabase
          .from('user_role_assignments')
          .select()
          .eq('user_id', primaryAdminUserId);

      // Remove all existing role assignments
      if (existingAssignments.isNotEmpty) {
        await _supabase
            .from('user_role_assignments')
            .delete()
            .eq('user_id', primaryAdminUserId);
        _logger.i(
          '✓ Removed existing role assignments for primary admin: $primaryAdminEmailValue',
        );
      }

      // Assign Super Admin role
      await _supabase.from('user_role_assignments').insert({
        'user_id': primaryAdminUserId,
        'role_id': superAdminRoleId,
        'assigned_by': primaryAdminUserId, // Self-assigned
        'assigned_at': DateTime.now().toIso8601String(),
      });

      _logger.i(
        '✓ Primary admin ($primaryAdminEmailValue) assigned as Super Admin with ALL permissions',
      );

      // Ensure isAdmin flag is set
      await _supabase
          .from('users')
          .update({
            'isAdmin': true,
            'role':
                'Super Admin', // Also set role field for backward compatibility
          })
          .eq('id', primaryAdminUserId);

      // Verify the assignment
      final verification = await _supabase
          .from('user_role_assignments')
          .select('*, custom_roles!inner(*)')
          .eq('user_id', primaryAdminUserId)
          .eq('custom_roles.name', 'Super Admin')
          .maybeSingle();

      if (verification != null) {
        _logger.i(
          '✓ Verified: Primary admin ($primaryAdminEmailValue) has Super Admin role with ${Roles.superAdmin.permissions.length} permissions',
        );
        return true;
      } else {
        _logger.e(
          '✗ Verification failed: Primary admin does not have Super Admin role',
        );
        return false;
      }
    } catch (e) {
      _logger.e('✗ Error assigning primary admin as Super Admin', e);
      return false;
    }
  }

  /// Get primary admin email from configuration
  /// Uses environment variable PRIMARY_ADMIN_EMAIL if set
  /// Returns null if not configured (will use fallback to first admin)
  String? _getPrimaryAdminEmail() {
    return SupabaseConfig.primaryAdminEmail;
  }

  /// Migrate existing users based on isAdmin flag
  Future<int> _migrateExistingUsers() async {
    int usersMigrated = 0;

    try {
      // Get all users
      final users = await _supabase.from('users').select();

      // Get role IDs
      final adminRole = await _supabase
          .from('custom_roles')
          .select()
          .eq('name', 'Admin')
          .single();
      final adminRoleId = adminRole['id'] as String;

      final salesRepRole = await _supabase
          .from('custom_roles')
          .select()
          .eq('name', 'Sales Representative')
          .single();
      final salesRepRoleId = salesRepRole['id'] as String;

      // Get first admin user for assigner
      final firstAdmin = await _supabase
          .from('users')
          .select()
          .eq('isAdmin', true)
          .limit(1)
          .maybeSingle();

      final assignerId = firstAdmin?['id'] as String?;

      for (final user in users) {
        final userId = user['id'] as String;
        final isAdmin = user['isAdmin'] as bool? ?? false;
        final email = user['email'] as String?;

        // Check if user already has a role assignment
        final existingAssignment = await _supabase
            .from('user_role_assignments')
            .select()
            .eq('user_id', userId)
            .maybeSingle();

        if (existingAssignment != null) {
          // User already has a role
          continue;
        }

        // Determine which role to assign
        String roleId;
        String roleName;

        // Skip if this is the primary admin (already handled above)
        final primaryAdminEmail = _getPrimaryAdminEmail();
        if (primaryAdminEmail != null && email == primaryAdminEmail) {
          continue;
        }

        // Also skip if this is the first admin user (primary admin fallback)
        if (primaryAdminEmail == null && isAdmin && usersMigrated == 0) {
          continue; // First admin is handled as primary admin
        }

        if (isAdmin) {
          // Admin users get Admin role
          roleId = adminRoleId;
          roleName = 'Admin';
        } else {
          // Regular users get Sales Representative role
          roleId = salesRepRoleId;
          roleName = 'Sales Representative';
        }

        // Assign role
        await _supabase.from('user_role_assignments').insert({
          'user_id': userId,
          'role_id': roleId,
          'assigned_by': assignerId,
          'assigned_at': DateTime.now().toIso8601String(),
        });

        _logger.i('✓ Assigned $roleName role to user: $email');
        usersMigrated++;
      }

      return usersMigrated;
    } catch (e) {
      _logger.e('✗ Error migrating existing users', e);
      return usersMigrated;
    }
  }

  /// Update user counts for all roles
  Future<void> _updateRoleUserCounts() async {
    try {
      final roles = await _supabase.from('custom_roles').select();

      for (final role in roles) {
        final roleId = role['id'] as String;

        // Count users assigned to this role
        final assignments = await _supabase
            .from('user_role_assignments')
            .select()
            .eq('role_id', roleId);

        final userCount = assignments.length;

        // Update role user count
        await _supabase
            .from('custom_roles')
            .update({
              'user_count': userCount,
              'updated_at': DateTime.now().toIso8601String(),
            })
            .eq('id', roleId);

        _logger.i('✓ Updated user count for ${role['name']}: $userCount');
      }
    } catch (e) {
      _logger.e('✗ Error updating role user counts', e);
    }
  }

  /// Get setup status
  Future<Map<String, dynamic>> getSetupStatus() async {
    try {
      // Check if tables exist
      bool tablesExist = false;
      try {
        await _supabase.from('custom_roles').select('id').limit(1);
        await _supabase.from('user_role_assignments').select('id').limit(1);
        tablesExist = true;
      } catch (e) {
        tablesExist = false;
      }

      if (!tablesExist) {
        return {
          'isSetup': false,
          'message': 'Permission system tables do not exist',
        };
      }

      // Check if roles are seeded
      final roles = await _supabase.from('custom_roles').select();
      final rolesCount = roles.length;

      // Check if primary admin is assigned
      bool primaryAdminAssigned = false;
      try {
        final primaryAdminEmail = _getPrimaryAdminEmail();
        Map<String, dynamic>? primaryAdminUser;

        if (primaryAdminEmail != null) {
          primaryAdminUser = await _supabase
              .from('users')
              .select()
              .eq('email', primaryAdminEmail)
              .maybeSingle();
        } else {
          // Fallback: check first admin
          final adminUsers = await _supabase
              .from('users')
              .select()
              .eq('isAdmin', true)
              .order('created_at')
              .limit(1);
          if (adminUsers.isNotEmpty) {
            primaryAdminUser = adminUsers[0];
          }
        }

        if (primaryAdminUser != null) {
          final assignments = await _supabase
              .from('user_role_assignments')
              .select('*, custom_roles!inner(*)')
              .eq('user_id', primaryAdminUser['id'] as String);

          primaryAdminAssigned = assignments.any(
            (a) => a['custom_roles']['name'] == 'Super Admin',
          );
        }
      } catch (e) {
        primaryAdminAssigned = false;
      }

      // Check total user assignments
      final assignments = await _supabase
          .from('user_role_assignments')
          .select();
      final assignmentsCount = assignments.length;

      return {
        'isSetup': rolesCount >= 5 && assignmentsCount > 0,
        'rolesCount': rolesCount,
        'assignmentsCount': assignmentsCount,
        'primaryAdminAssigned': primaryAdminAssigned,
        'message': rolesCount >= 5 && assignmentsCount > 0
            ? 'Permission system is fully setup'
            : 'Permission system needs setup',
      };
    } catch (e) {
      return {
        'isSetup': false,
        'error': e.toString(),
        'message': 'Error checking setup status',
      };
    }
  }

  /// Verify permission system integrity
  Future<Map<String, dynamic>> verifyIntegrity() async {
    final issues = <String>[];

    try {
      // Check 1: All 5 predefined roles exist
      final roles = await _supabase.from('custom_roles').select();
      final roleNames = roles.map((r) => r['name'] as String).toSet();

      final expectedRoles = {
        'Super Admin',
        'Admin',
        'Manager',
        'Sales Representative',
        'Viewer',
      };

      for (final expectedRole in expectedRoles) {
        if (!roleNames.contains(expectedRole)) {
          issues.add('Missing role: $expectedRole');
        }
      }

      // Check 2: Primary admin has Super Admin role
      final primaryAdminEmail = _getPrimaryAdminEmail();
      Map<String, dynamic>? primaryAdminUser;

      if (primaryAdminEmail != null) {
        primaryAdminUser = await _supabase
            .from('users')
            .select()
            .eq('email', primaryAdminEmail)
            .maybeSingle();
      } else {
        // Fallback: check first admin
        final adminUsers = await _supabase
            .from('users')
            .select()
            .eq('isAdmin', true)
            .order('created_at')
            .limit(1);
        if (adminUsers.isNotEmpty) {
          primaryAdminUser = adminUsers[0];
        }
      }

      if (primaryAdminUser != null) {
        final primaryAdminAssignments = await _supabase
            .from('user_role_assignments')
            .select('*, custom_roles!inner(*)')
            .eq('user_id', primaryAdminUser['id'] as String);

        final hasSuperAdmin = primaryAdminAssignments.any(
          (a) => a['custom_roles']['name'] == 'Super Admin',
        );

        if (!hasSuperAdmin) {
          issues.add(
            'Primary admin (${primaryAdminUser['email']}) does not have Super Admin role',
          );
        }
      } else {
        issues.add('Primary admin user not found');
      }

      // Check 3: All users have at least one role
      final users = await _supabase.from('users').select();
      final assignments = await _supabase
          .from('user_role_assignments')
          .select();

      final usersWithRoles = assignments
          .map((a) => a['user_id'] as String)
          .toSet();

      for (final user in users) {
        final userId = user['id'] as String;
        if (!usersWithRoles.contains(userId)) {
          issues.add('User without role: ${user['email']}');
        }
      }

      // Check 4: User counts are accurate
      for (final role in roles) {
        final roleId = role['id'] as String;
        final storedCount = role['user_count'] as int? ?? 0;

        final actualAssignments = await _supabase
            .from('user_role_assignments')
            .select()
            .eq('role_id', roleId);

        final actualCount = actualAssignments.length;

        if (storedCount != actualCount) {
          issues.add(
            'Role ${role['name']} has incorrect user count: stored=$storedCount, actual=$actualCount',
          );
        }
      }

      return {
        'isValid': issues.isEmpty,
        'issues': issues,
        'message': issues.isEmpty
            ? 'Permission system integrity verified'
            : 'Permission system has ${issues.length} issues',
      };
    } catch (e) {
      return {
        'isValid': false,
        'error': e.toString(),
        'message': 'Error verifying integrity',
      };
    }
  }

  /// Ensure primary admin has Super Admin role with all permissions
  /// This can be called anytime to verify and fix primary admin's permissions
  Future<Map<String, dynamic>> ensurePrimaryAdminSuperAdmin() async {
    try {
      _logger.i('Ensuring primary admin has Super Admin role...');

      final result = await _assignJeanBurgerAsSuperAdmin();

      if (result) {
        // Verify permissions
        final primaryAdminEmail = _getPrimaryAdminEmail();
        Map<String, dynamic>? primaryAdminUser;

        if (primaryAdminEmail != null) {
          primaryAdminUser = await _supabase
              .from('users')
              .select()
              .eq('email', primaryAdminEmail)
              .maybeSingle();
        } else {
          // Fallback: get first admin
          final adminUsers = await _supabase
              .from('users')
              .select()
              .eq('isAdmin', true)
              .order('created_at')
              .limit(1);
          if (adminUsers.isNotEmpty) {
            primaryAdminUser = adminUsers[0];
          }
        }

        if (primaryAdminUser != null) {
          final primaryAdminUserId = primaryAdminUser['id'] as String;
          final email = primaryAdminUser['email'] as String?;

          // Get role assignment
          final assignment = await _supabase
              .from('user_role_assignments')
              .select('*, custom_roles!inner(*)')
              .eq('user_id', primaryAdminUserId)
              .eq('custom_roles.name', 'Super Admin')
              .maybeSingle();

          if (assignment != null) {
            final role = assignment['custom_roles'];
            final permissionIds =
                role['permission_ids'] as List<dynamic>? ?? [];

            return {
              'success': true,
              'hasSuperAdminRole': true,
              'permissionCount': permissionIds.length,
              'expectedPermissionCount': Permission.values.length,
              'hasAllPermissions':
                  permissionIds.length >= Permission.values.length,
              'primaryAdminEmail': email,
              'message':
                  'Primary admin ($email) has Super Admin role with ${permissionIds.length} permissions',
            };
          }
        }
      }

      return {
        'success': false,
        'message': 'Failed to ensure primary admin has Super Admin role',
      };
    } catch (e) {
      _logger.e('Error ensuring primary admin Super Admin status', e);
      return {
        'success': false,
        'error': e.toString(),
        'message': 'Error ensuring primary admin Super Admin status',
      };
    }
  }

  /// Backward compatibility method
  @Deprecated('Use ensurePrimaryAdminSuperAdmin() instead')
  Future<Map<String, dynamic>> ensureJeanBurgerSuperAdmin() async {
    return await ensurePrimaryAdminSuperAdmin();
  }
}

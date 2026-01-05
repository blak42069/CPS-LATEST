import 'package:flutter_test/flutter_test.dart';
import 'package:cps_quote_invoice/models/permission_model_v2.dart';

void main() {
  group('Permission Model Tests', () {
    test('Permission enum has all required permissions', () {
      // Verify all permission types exist
      expect(Permission.values.contains(Permission.createQuote), true);
      expect(Permission.values.contains(Permission.editQuote), true);
      expect(Permission.values.contains(Permission.deleteQuote), true);
      expect(Permission.values.contains(Permission.viewQuote), true);
      expect(Permission.values.contains(Permission.approveQuote), true);
      expect(
        Permission.values.contains(Permission.convertQuoteToInvoice),
        true,
      );

      expect(Permission.values.contains(Permission.createItem), true);
      expect(Permission.values.contains(Permission.editItem), true);
      expect(Permission.values.contains(Permission.deleteItem), true);
      expect(Permission.values.contains(Permission.viewItem), true);

      expect(Permission.values.contains(Permission.createClient), true);
      expect(Permission.values.contains(Permission.editClient), true);
      expect(Permission.values.contains(Permission.deleteClient), true);
      expect(Permission.values.contains(Permission.viewClient), true);

      expect(Permission.values.contains(Permission.accessAdminPanel), true);
      expect(
        Permission.values.contains(Permission.viewQuoteVersionHistory),
        true,
      );
      expect(Permission.values.contains(Permission.restoreQuoteVersion), true);
    });

    test('Super Admin role has all permissions', () {
      final role = Roles.superAdmin;

      expect(role.name, 'Super Admin');
      expect(role.hasPermission(Permission.createQuote), true);
      expect(role.hasPermission(Permission.deleteQuote), true);
      expect(role.hasPermission(Permission.createUser), true);
      expect(role.hasPermission(Permission.deleteUser), true);
      expect(role.hasPermission(Permission.accessAdminPanel), true);
      expect(role.hasPermission(Permission.managePermissions), true);
      expect(role.hasPermission(Permission.viewQuoteVersionHistory), true);
      expect(role.hasPermission(Permission.restoreQuoteVersion), true);
    });

    test('Admin role has most permissions except user management', () {
      final role = Roles.admin;

      expect(role.name, 'Admin');
      expect(role.hasPermission(Permission.createQuote), true);
      expect(role.hasPermission(Permission.deleteQuote), true);
      expect(role.hasPermission(Permission.accessAdminPanel), true);
      expect(role.hasPermission(Permission.viewUser), true);

      // Should NOT have user management permissions
      expect(role.hasPermission(Permission.createUser), false);
      expect(role.hasPermission(Permission.deleteUser), false);
      expect(role.hasPermission(Permission.managePermissions), false);
    });

    test('Manager role can manage quotes but not delete', () {
      final role = Roles.manager;

      expect(role.name, 'Manager');
      expect(role.hasPermission(Permission.createQuote), true);
      expect(role.hasPermission(Permission.editQuote), true);
      expect(role.hasPermission(Permission.viewQuote), true);
      expect(role.hasPermission(Permission.approveQuote), true);
      expect(role.hasPermission(Permission.convertQuoteToInvoice), true);

      // Should NOT have delete permissions
      expect(role.hasPermission(Permission.deleteQuote), false);
      expect(role.hasPermission(Permission.deleteItem), false);
      expect(role.hasPermission(Permission.deleteClient), false);

      // Should NOT have admin panel access
      expect(role.hasPermission(Permission.accessAdminPanel), false);
    });

    test('Sales Rep role can create and edit but not delete or approve', () {
      final role = Roles.salesRep;

      expect(role.name, 'Sales Representative');
      expect(role.hasPermission(Permission.createQuote), true);
      expect(role.hasPermission(Permission.editOwnQuote), true);
      expect(role.hasPermission(Permission.viewQuote), true);
      expect(role.hasPermission(Permission.convertQuoteToInvoice), true);

      // Should NOT have delete or approve permissions
      expect(role.hasPermission(Permission.deleteQuote), false);
      expect(role.hasPermission(Permission.approveQuote), false);
      expect(role.hasPermission(Permission.deleteItem), false);
      expect(role.hasPermission(Permission.deleteClient), false);

      // Should NOT have admin panel access
      expect(role.hasPermission(Permission.accessAdminPanel), false);

      // Can view version history but not restore
      expect(role.hasPermission(Permission.viewQuoteVersionHistory), true);
      expect(role.hasPermission(Permission.restoreQuoteVersion), false);
    });

    test('Viewer role has read-only access', () {
      final role = Roles.viewer;

      expect(role.name, 'Viewer');
      expect(role.hasPermission(Permission.viewQuote), true);
      expect(role.hasPermission(Permission.viewItem), true);
      expect(role.hasPermission(Permission.viewClient), true);
      expect(role.hasPermission(Permission.viewQuoteVersionHistory), true);

      // Should NOT have any write permissions
      expect(role.hasPermission(Permission.createQuote), false);
      expect(role.hasPermission(Permission.editQuote), false);
      expect(role.hasPermission(Permission.deleteQuote), false);
      expect(role.hasPermission(Permission.createItem), false);
      expect(role.hasPermission(Permission.editItem), false);
      expect(role.hasPermission(Permission.deleteItem), false);
      expect(role.hasPermission(Permission.accessAdminPanel), false);
      expect(role.hasPermission(Permission.restoreQuoteVersion), false);
    });

    test('Role hasAnyPermission works correctly', () {
      final salesRep = Roles.salesRep;

      // Has at least one of these permissions
      expect(
        salesRep.hasAnyPermission([
          Permission.createQuote,
          Permission.deleteQuote,
        ]),
        true,
      );

      // Has none of these permissions
      expect(
        salesRep.hasAnyPermission([
          Permission.deleteQuote,
          Permission.deleteItem,
          Permission.accessAdminPanel,
        ]),
        false,
      );
    });

    test('Role hasAllPermissions works correctly', () {
      final salesRep = Roles.salesRep;

      // Has all of these permissions
      expect(
        salesRep.hasAllPermissions([
          Permission.createQuote,
          Permission.editOwnQuote,
          Permission.viewQuote,
        ]),
        true,
      );

      // Does not have all of these permissions
      expect(
        salesRep.hasAllPermissions([
          Permission.createQuote,
          Permission.deleteQuote, // Missing this one
        ]),
        false,
      );
    });

    test('Roles.getAllRoles returns all roles', () {
      final allRoles = Roles.getAllRoles();

      expect(allRoles.length, 5);
      expect(allRoles.contains(Roles.superAdmin), true);
      expect(allRoles.contains(Roles.admin), true);
      expect(allRoles.contains(Roles.manager), true);
      expect(allRoles.contains(Roles.salesRep), true);
      expect(allRoles.contains(Roles.viewer), true);
    });

    test('Roles.getRoleByName returns correct role', () {
      expect(Roles.getRoleByName('Super Admin'), Roles.superAdmin);
      expect(Roles.getRoleByName('Admin'), Roles.admin);
      expect(Roles.getRoleByName('Manager'), Roles.manager);
      expect(Roles.getRoleByName('Sales Representative'), Roles.salesRep);
      expect(Roles.getRoleByName('Viewer'), Roles.viewer);
      expect(Roles.getRoleByName('Invalid Role'), null);
    });

    test('Roles.getDefaultRole returns Sales Rep', () {
      final defaultRole = Roles.getDefaultRole();
      expect(defaultRole, Roles.salesRep);
    });

    test('Super Admin has more permissions than Admin', () {
      expect(
        Roles.superAdmin.permissions.length > Roles.admin.permissions.length,
        true,
      );
    });

    test('Admin has more permissions than Manager', () {
      expect(
        Roles.admin.permissions.length > Roles.manager.permissions.length,
        true,
      );
    });

    test('Manager has more permissions than Sales Rep', () {
      expect(
        Roles.manager.permissions.length > Roles.salesRep.permissions.length,
        true,
      );
    });

    test('Sales Rep has more permissions than Viewer', () {
      expect(
        Roles.salesRep.permissions.length > Roles.viewer.permissions.length,
        true,
      );
    });

    test('All roles have view permissions', () {
      final allRoles = Roles.getAllRoles();

      for (final role in allRoles) {
        expect(
          role.hasAnyPermission([
            Permission.viewQuote,
            Permission.viewItem,
            Permission.viewClient,
          ]),
          true,
          reason: '${role.name} should have at least one view permission',
        );
      }
    });

    test('Only Super Admin can manage permissions', () {
      expect(
        Roles.superAdmin.hasPermission(Permission.managePermissions),
        true,
      );
      expect(Roles.admin.hasPermission(Permission.managePermissions), false);
      expect(Roles.manager.hasPermission(Permission.managePermissions), false);
      expect(Roles.salesRep.hasPermission(Permission.managePermissions), false);
      expect(Roles.viewer.hasPermission(Permission.managePermissions), false);
    });

    test('Only Super Admin and Admin can access admin panel', () {
      expect(Roles.superAdmin.hasPermission(Permission.accessAdminPanel), true);
      expect(Roles.admin.hasPermission(Permission.accessAdminPanel), true);
      expect(Roles.manager.hasPermission(Permission.accessAdminPanel), false);
      expect(Roles.salesRep.hasPermission(Permission.accessAdminPanel), false);
      expect(Roles.viewer.hasPermission(Permission.accessAdminPanel), false);
    });

    test('Version history permissions are properly distributed', () {
      // Can view version history
      expect(
        Roles.superAdmin.hasPermission(Permission.viewQuoteVersionHistory),
        true,
      );
      expect(
        Roles.admin.hasPermission(Permission.viewQuoteVersionHistory),
        true,
      );
      expect(
        Roles.manager.hasPermission(Permission.viewQuoteVersionHistory),
        true,
      );
      expect(
        Roles.salesRep.hasPermission(Permission.viewQuoteVersionHistory),
        true,
      );
      expect(
        Roles.viewer.hasPermission(Permission.viewQuoteVersionHistory),
        true,
      );

      // Can restore versions
      expect(
        Roles.superAdmin.hasPermission(Permission.restoreQuoteVersion),
        true,
      );
      expect(Roles.admin.hasPermission(Permission.restoreQuoteVersion), true);
      expect(Roles.manager.hasPermission(Permission.restoreQuoteVersion), true);
      expect(
        Roles.salesRep.hasPermission(Permission.restoreQuoteVersion),
        false,
      );
      expect(Roles.viewer.hasPermission(Permission.restoreQuoteVersion), false);
    });
  });
}

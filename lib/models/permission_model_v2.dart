/// Permission categories for organizing permissions
enum PermissionCategory {
  quotes,
  items,
  clients,
  users,
  categories,
  reports,
  system,
  notifications,
  documents,
  settings,
}

/// Enum representing all possible permissions in the system (138 total)
/// Organized by category for better management
/// Note: deleteUser is restricted to Jean Burger only
/// Note: resetDocumentNumbers permission is intentionally excluded per business rules
enum Permission {
  // ==================== QUOTE PERMISSIONS ====================
  // Basic quote operations
  createQuote,
  viewQuote,
  viewAllQuotes,
  viewOwnQuotes,
  editQuote,
  editOwnQuote,
  deleteQuote,
  deleteOwnQuote,

  // Quote workflow
  approveQuote,
  rejectQuote,
  convertQuoteToInvoice,
  duplicateQuote,
  archiveQuote,
  restoreArchivedQuote,

  // Quote items
  addQuoteItem,
  editQuoteItem,
  deleteQuoteItem,
  changeQuoteItemPrice,
  applyQuoteDiscount,

  // Quote versioning
  viewQuoteVersionHistory,
  restoreQuoteVersion,
  compareQuoteVersions,

  // Quote export/print
  exportQuotePDF,
  exportQuoteExcel,
  printQuote,
  emailQuote,

  // ==================== ITEM PERMISSIONS ====================
  // Basic item operations
  createItem,
  viewItem,
  viewAllItems,
  editItem,
  deleteItem,

  // Item management
  uploadItemImage,
  deleteItemImage,
  importItems,
  exportItems,
  bulkEditItems,
  bulkDeleteItems,

  // Item pricing
  editItemPrice,
  viewItemCost,
  editItemCost,
  viewItemPriceHistory,

  // ==================== CLIENT PERMISSIONS ====================
  // Basic client operations
  createClient,
  viewClient,
  viewAllClients,
  editClient,
  deleteClient,

  // Client management
  importClients,
  exportClients,
  mergeClients,

  // Client data
  viewClientHistory,
  viewClientStatistics,
  editClientCreditLimit,

  // ==================== USER PERMISSIONS ====================
  // Basic user operations
  createUser,
  viewUser,
  viewAllUsers,
  editUser,
  deleteUser, // Jean Burger only - permanent user deletion
  // User management
  activateUser,
  deactivateUser,
  resetUserPassword,
  changeUserRole,
  assignUserPermissions,
  removeUserPermissions,

  // User requests
  viewUserRequests,
  approveUserRequest,
  rejectUserRequest,

  // ==================== CATEGORY PERMISSIONS ====================
  // Category operations
  createCategory,
  viewCategory,
  editCategory,
  deleteCategory,

  // Subcategory operations
  createSubcategory,
  editSubcategory,
  deleteSubcategory,

  // Category management
  reorderCategories,
  assignItemsToCategory,

  // ==================== REPORT PERMISSIONS ====================
  // Sales reports
  viewSalesReports,
  viewRevenueReports,
  viewQuoteConversionReports,

  // Item reports
  viewItemPerformanceReports,
  viewInventoryReports,

  // Client reports
  viewClientReports,
  viewClientActivityReports,

  // User reports
  viewUserActivityReports,
  viewUserPerformanceReports,

  // Report actions
  exportReports,
  exportReportsPdf,

  // Scheduled reports
  scheduleReports,
  viewScheduledReports,
  editScheduledReports,
  deleteScheduledReports,
  runScheduledReports,

  // Custom reports
  createCustomReports,
  viewCustomReports,
  editCustomReports,
  deleteCustomReports,
  shareCustomReports,
  runCustomReports,

  // ==================== SYSTEM PERMISSIONS ====================
  // Admin panel
  accessAdminPanel,
  viewSystemSettings,
  editSystemSettings,

  // Permission management
  managePermissions,
  viewPermissions,
  createCustomRoles,
  editRoles,
  deleteRoles,

  // System operations
  viewSystemLogs,
  viewAuditTrail,
  clearCache,
  runSystemMaintenance,

  // Database operations
  backupDatabase,
  restoreDatabase,
  viewDatabaseStats,

  // ==================== NOTIFICATION PERMISSIONS ====================
  // Notification operations
  createNotification,
  viewNotification,
  viewAllNotifications,
  deleteNotification,

  // Notification management
  sendBulkNotifications,
  scheduleNotifications,
  manageNotificationTemplates,

  // ==================== DOCUMENT PERMISSIONS ====================
  // Document numbering
  viewDocumentNumbers,
  editDocumentNumbers,

  // Document templates
  viewDocumentTemplates,
  editDocumentTemplates,
  createDocumentTemplates,
  deleteDocumentTemplates,

  // ==================== SETTINGS PERMISSIONS ====================
  // Company settings
  viewCompanySettings,
  editCompanySettings,

  // Tax settings
  viewTaxSettings,
  editTaxSettings,

  // Email settings
  viewEmailSettings,
  editEmailSettings,
  testEmailSettings,

  // Integration settings
  viewIntegrationSettings,
  editIntegrationSettings,

  // Appearance settings
  viewAppearanceSettings,
  editAppearanceSettings,
}

/// Helper class to get permission category
class PermissionHelper {
  // Regex pattern for converting camelCase to Title Case
  static final _camelCasePattern = RegExp(r'([A-Z])');

  /// Get the category for a given permission
  static PermissionCategory getCategory(Permission permission) {
    final permissionName = permission.name;

    if (permissionName.contains('Quote')) {
      return PermissionCategory.quotes;
    } else if (permissionName.contains('Item')) {
      return PermissionCategory.items;
    } else if (permissionName.contains('Client')) {
      return PermissionCategory.clients;
    } else if (permissionName.contains('User')) {
      return PermissionCategory.users;
    } else if (permissionName.contains('Category') ||
        permissionName.contains('Subcategory')) {
      return PermissionCategory.categories;
    } else if (permissionName.contains('Report')) {
      return PermissionCategory.reports;
    } else if (permissionName.contains('Notification')) {
      return PermissionCategory.notifications;
    } else if (permissionName.contains('Document') ||
        permissionName.contains('Template')) {
      return PermissionCategory.documents;
    } else if (permissionName.contains('Settings') ||
        permissionName.contains('Tax') ||
        permissionName.contains('Email') ||
        permissionName.contains('Integration') ||
        permissionName.contains('Appearance') ||
        permissionName.contains('Company')) {
      return PermissionCategory.settings;
    } else {
      return PermissionCategory.system;
    }
  }

  /// Get all permissions for a specific category
  static List<Permission> getPermissionsByCategory(
    PermissionCategory category,
  ) {
    return Permission.values.where((p) => getCategory(p) == category).toList();
  }

  /// Get user-friendly name for a permission
  static String getPermissionDisplayName(Permission permission) {
    final name = permission.name;
    // Convert camelCase to Title Case with spaces
    return name
        .replaceAllMapped(_camelCasePattern, (match) => ' ${match.group(0)}')
        .trim();
  }

  /// Get user-friendly name for a category
  static String getCategoryDisplayName(PermissionCategory category) {
    switch (category) {
      case PermissionCategory.quotes:
        return 'Quotes & Invoices';
      case PermissionCategory.items:
        return 'Items & Products';
      case PermissionCategory.clients:
        return 'Clients & Customers';
      case PermissionCategory.users:
        return 'User Management';
      case PermissionCategory.categories:
        return 'Categories';
      case PermissionCategory.reports:
        return 'Reports & Analytics';
      case PermissionCategory.system:
        return 'System Administration';
      case PermissionCategory.notifications:
        return 'Notifications';
      case PermissionCategory.documents:
        return 'Documents & Templates';
      case PermissionCategory.settings:
        return 'Settings & Configuration';
    }
  }
}

/// Represents a user role with associated permissions
class Role {
  final String name;
  final String description;
  final Set<Permission> permissions;

  const Role({
    required this.name,
    required this.description,
    required this.permissions,
  });

  /// Check if this role has a specific permission
  bool hasPermission(Permission permission) {
    return permissions.contains(permission);
  }

  /// Check if this role has any of the specified permissions
  bool hasAnyPermission(List<Permission> requiredPermissions) {
    return requiredPermissions.any((p) => permissions.contains(p));
  }

  /// Check if this role has all of the specified permissions
  bool hasAllPermissions(List<Permission> requiredPermissions) {
    return requiredPermissions.every((p) => permissions.contains(p));
  }

  /// Get permissions grouped by category
  Map<PermissionCategory, List<Permission>> getPermissionsByCategory() {
    final Map<PermissionCategory, List<Permission>> grouped = {};

    for (final permission in permissions) {
      final category = PermissionHelper.getCategory(permission);
      grouped.putIfAbsent(category, () => []).add(permission);
    }

    return grouped;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Role && other.name == name;
  }

  @override
  int get hashCode => name.hashCode;
}

/// Predefined roles with their permissions
class Roles {
  /// Super Admin - Has ALL permissions including user permission management
  /// Total: 137 permissions
  static final Role superAdmin = Role(
    name: 'Super Admin',
    description:
        'Full system access with all permissions including user permission management',
    permissions: Set.from(Permission.values), // ALL 137 permissions
  );

  /// Admin - Has most permissions except user permission management
  static final Role admin = Role(
    name: 'Admin',
    description:
        'Administrative access with most permissions except user permission management',
    permissions: {
      // Quote permissions - ALL
      Permission.createQuote,
      Permission.viewQuote,
      Permission.viewAllQuotes,
      Permission.viewOwnQuotes,
      Permission.editQuote,
      Permission.editOwnQuote,
      Permission.deleteQuote,
      Permission.deleteOwnQuote,
      Permission.approveQuote,
      Permission.rejectQuote,
      Permission.convertQuoteToInvoice,
      Permission.duplicateQuote,
      Permission.archiveQuote,
      Permission.restoreArchivedQuote,
      Permission.addQuoteItem,
      Permission.editQuoteItem,
      Permission.deleteQuoteItem,
      Permission.changeQuoteItemPrice,
      Permission.applyQuoteDiscount,
      Permission.viewQuoteVersionHistory,
      Permission.restoreQuoteVersion,
      Permission.compareQuoteVersions,
      Permission.exportQuotePDF,
      Permission.exportQuoteExcel,
      Permission.printQuote,
      Permission.emailQuote,

      // Item permissions - ALL
      Permission.createItem,
      Permission.viewItem,
      Permission.viewAllItems,
      Permission.editItem,
      Permission.deleteItem,
      Permission.uploadItemImage,
      Permission.deleteItemImage,
      Permission.importItems,
      Permission.exportItems,
      Permission.bulkEditItems,
      Permission.bulkDeleteItems,
      Permission.editItemPrice,
      Permission.viewItemCost,
      Permission.editItemCost,
      Permission.viewItemPriceHistory,

      // Client permissions - ALL
      Permission.createClient,
      Permission.viewClient,
      Permission.viewAllClients,
      Permission.editClient,
      Permission.deleteClient,
      Permission.importClients,
      Permission.exportClients,
      Permission.mergeClients,
      Permission.viewClientHistory,
      Permission.viewClientStatistics,
      Permission.editClientCreditLimit,

      // User permissions - View only, no management
      Permission.viewUser,
      Permission.viewAllUsers,
      Permission.viewUserRequests,

      // Category permissions - ALL
      Permission.createCategory,
      Permission.viewCategory,
      Permission.editCategory,
      Permission.deleteCategory,
      Permission.createSubcategory,
      Permission.editSubcategory,
      Permission.deleteSubcategory,
      Permission.reorderCategories,
      Permission.assignItemsToCategory,

      // Report permissions - ALL
      Permission.viewSalesReports,
      Permission.viewRevenueReports,
      Permission.viewQuoteConversionReports,
      Permission.viewItemPerformanceReports,
      Permission.viewInventoryReports,
      Permission.viewClientReports,
      Permission.viewClientActivityReports,
      Permission.viewUserActivityReports,
      Permission.viewUserPerformanceReports,
      Permission.exportReports,
      Permission.exportReportsPdf,
      Permission.scheduleReports,
      Permission.viewScheduledReports,
      Permission.editScheduledReports,
      Permission.deleteScheduledReports,
      Permission.runScheduledReports,
      Permission.createCustomReports,
      Permission.viewCustomReports,
      Permission.editCustomReports,
      Permission.deleteCustomReports,
      Permission.shareCustomReports,
      Permission.runCustomReports,

      // System permissions - Limited
      Permission.accessAdminPanel,
      Permission.viewSystemSettings,
      Permission.viewPermissions,
      Permission.viewSystemLogs,
      Permission.viewAuditTrail,
      Permission.viewDatabaseStats,

      // Notification permissions - ALL
      Permission.createNotification,
      Permission.viewNotification,
      Permission.viewAllNotifications,
      Permission.deleteNotification,
      Permission.sendBulkNotifications,
      Permission.scheduleNotifications,
      Permission.manageNotificationTemplates,

      // Document permissions - ALL
      Permission.viewDocumentNumbers,
      Permission.editDocumentNumbers,
      Permission.viewDocumentTemplates,
      Permission.editDocumentTemplates,
      Permission.createDocumentTemplates,
      Permission.deleteDocumentTemplates,

      // Settings permissions - View only
      Permission.viewCompanySettings,
      Permission.viewTaxSettings,
      Permission.viewEmailSettings,
      Permission.viewIntegrationSettings,
      Permission.viewAppearanceSettings,
    },
  );

  /// Manager - Can manage quotes and clients but cannot delete or manage users
  static final Role manager = Role(
    name: 'Manager',
    description:
        'Can manage quotes, items, and clients but with limited delete permissions',
    permissions: {
      // Quote permissions - Most except delete
      Permission.createQuote,
      Permission.viewQuote,
      Permission.viewAllQuotes,
      Permission.editQuote,
      Permission.approveQuote,
      Permission.rejectQuote,
      Permission.convertQuoteToInvoice,
      Permission.duplicateQuote,
      Permission.archiveQuote,
      Permission.restoreArchivedQuote,
      Permission.addQuoteItem,
      Permission.editQuoteItem,
      Permission.deleteQuoteItem,
      Permission.changeQuoteItemPrice,
      Permission.applyQuoteDiscount,
      Permission.viewQuoteVersionHistory,
      Permission.restoreQuoteVersion,
      Permission.compareQuoteVersions,
      Permission.exportQuotePDF,
      Permission.exportQuoteExcel,
      Permission.printQuote,
      Permission.emailQuote,

      // Item permissions - Most except delete and bulk operations
      Permission.createItem,
      Permission.viewItem,
      Permission.viewAllItems,
      Permission.editItem,
      Permission.uploadItemImage,
      Permission.deleteItemImage,
      Permission.exportItems,
      Permission.editItemPrice,
      Permission.viewItemCost,
      Permission.editItemCost,
      Permission.viewItemPriceHistory,

      // Client permissions - Most except delete
      Permission.createClient,
      Permission.viewClient,
      Permission.viewAllClients,
      Permission.editClient,
      Permission.exportClients,
      Permission.viewClientHistory,
      Permission.viewClientStatistics,
      Permission.editClientCreditLimit,

      // User permissions - View only
      Permission.viewUser,
      Permission.viewAllUsers,

      // Category permissions - ALL
      Permission.createCategory,
      Permission.viewCategory,
      Permission.editCategory,
      Permission.deleteCategory,
      Permission.createSubcategory,
      Permission.editSubcategory,
      Permission.deleteSubcategory,
      Permission.reorderCategories,
      Permission.assignItemsToCategory,

      // Report permissions - View and export
      Permission.viewSalesReports,
      Permission.viewRevenueReports,
      Permission.viewQuoteConversionReports,
      Permission.viewItemPerformanceReports,
      Permission.viewInventoryReports,
      Permission.viewClientReports,
      Permission.viewClientActivityReports,
      Permission.viewUserActivityReports,
      Permission.viewUserPerformanceReports,
      Permission.exportReports,
      Permission.exportReportsPdf,
      Permission.viewScheduledReports,
      Permission.viewCustomReports,
      Permission.runCustomReports,

      // Notification permissions - Create and view
      Permission.createNotification,
      Permission.viewNotification,
      Permission.viewAllNotifications,
      Permission.sendBulkNotifications,

      // Document permissions - View and edit
      Permission.viewDocumentNumbers,
      Permission.viewDocumentTemplates,
      Permission.editDocumentTemplates,

      // Settings permissions - View only
      Permission.viewCompanySettings,
      Permission.viewTaxSettings,
      Permission.viewEmailSettings,
      Permission.viewIntegrationSettings,
      Permission.viewAppearanceSettings,
    },
  );

  /// Sales Representative - Can create and edit quotes, view items and clients
  static final Role salesRep = Role(
    name: 'Sales Representative',
    description: 'Can create and manage quotes, view items and clients',
    permissions: {
      // Quote permissions - Create, view, edit own
      Permission.createQuote,
      Permission.viewQuote,
      Permission.viewOwnQuotes,
      Permission.editOwnQuote,
      Permission.convertQuoteToInvoice,
      Permission.duplicateQuote,
      Permission.addQuoteItem,
      Permission.editQuoteItem,
      Permission.deleteQuoteItem,
      Permission.changeQuoteItemPrice,
      Permission.applyQuoteDiscount,
      Permission.viewQuoteVersionHistory,
      Permission.exportQuotePDF,
      Permission.exportQuoteExcel,
      Permission.printQuote,
      Permission.emailQuote,

      // Item permissions - View only
      Permission.viewItem,
      Permission.viewAllItems,

      // Client permissions - Create and view
      Permission.createClient,
      Permission.viewClient,
      Permission.viewAllClients,
      Permission.editClient,
      Permission.viewClientHistory,

      // Category permissions - View only
      Permission.viewCategory,

      // Report permissions - View own performance
      Permission.viewSalesReports,
      Permission.viewQuoteConversionReports,

      // Notification permissions - View
      Permission.viewNotification,

      // Document permissions - View
      Permission.viewDocumentTemplates,

      // Settings permissions - View
      Permission.viewCompanySettings,
    },
  );

  /// Viewer - Read-only access to most data
  static final Role viewer = Role(
    name: 'Viewer',
    description: 'Read-only access to quotes, items, and clients',
    permissions: {
      // Quote permissions - View only
      Permission.viewQuote,
      Permission.viewAllQuotes,
      Permission.viewQuoteVersionHistory,
      Permission.exportQuotePDF,
      Permission.printQuote,

      // Item permissions - View only
      Permission.viewItem,
      Permission.viewAllItems,

      // Client permissions - View only
      Permission.viewClient,
      Permission.viewAllClients,
      Permission.viewClientHistory,

      // Category permissions - View only
      Permission.viewCategory,

      // Report permissions - View only
      Permission.viewSalesReports,
      Permission.viewRevenueReports,
      Permission.viewQuoteConversionReports,
      Permission.viewItemPerformanceReports,
      Permission.viewClientReports,

      // Notification permissions - View
      Permission.viewNotification,

      // Document permissions - View
      Permission.viewDocumentTemplates,

      // Settings permissions - View
      Permission.viewCompanySettings,
    },
  );

  /// Get all predefined roles
  static List<Role> getAllRoles() {
    return [superAdmin, admin, manager, salesRep, viewer];
  }

  /// Get role by name (case-insensitive)
  static Role? getRoleByName(String name) {
    try {
      return getAllRoles().firstWhere(
        (role) => role.name.toLowerCase() == name.toLowerCase(),
      );
    } catch (e) {
      return null;
    }
  }

  /// Get default role for new users
  static Role getDefaultRole() {
    return salesRep;
  }
}

/// Extension on UserModel for backward compatibility
extension UserPermissions on dynamic {
  /// Get role based on isAdmin flag (backward compatibility)
  Role getRole() {
    final isAdmin = (this as dynamic).isAdmin as bool? ?? false;
    return isAdmin ? Roles.superAdmin : Roles.salesRep;
  }

  /// Check if user has a specific permission
  bool hasPermission(Permission permission) {
    return getRole().hasPermission(permission);
  }

  /// Check if user has any of the specified permissions
  bool hasAnyPermission(List<Permission> permissions) {
    return getRole().hasAnyPermission(permissions);
  }

  /// Check if user has all of the specified permissions
  bool hasAllPermissions(List<Permission> permissions) {
    return getRole().hasAllPermissions(permissions);
  }
}

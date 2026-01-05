import '../models/permission_model_v2.dart';

/// Tooltip definitions mapping permissions to helpful tooltip messages
class TooltipDefinitions {
  /// Get tooltip message for a permission
  static String getTooltipMessage(Permission permission) {
    switch (permission) {
      // Quote permissions
      case Permission.createQuote:
        return 'Create new quotes for your clients. Click here to start a new quote.';
      case Permission.viewQuote:
        return 'View quote details and information.';
      case Permission.viewAllQuotes:
        return 'View all quotes in the system, including quotes from other users.';
      case Permission.viewOwnQuotes:
        return 'View only your own quotes.';
      case Permission.editQuote:
        return 'Edit any quote in the system.';
      case Permission.editOwnQuote:
        return 'Edit quotes that you created.';
      case Permission.deleteQuote:
        return 'Delete any quote from the system.';
      case Permission.deleteOwnQuote:
        return 'Delete quotes that you created.';
      case Permission.approveQuote:
        return 'Approve quotes for conversion to invoices.';
      case Permission.rejectQuote:
        return 'Reject quotes that need revision.';
      case Permission.convertQuoteToInvoice:
        return 'Convert approved quotes into invoices.';
      case Permission.duplicateQuote:
        return 'Create a copy of an existing quote.';
      case Permission.archiveQuote:
        return 'Archive quotes that are no longer active.';
      case Permission.restoreArchivedQuote:
        return 'Restore archived quotes back to active status.';
      case Permission.addQuoteItem:
        return 'Add items to quotes.';
      case Permission.editQuoteItem:
        return 'Modify items in quotes.';
      case Permission.deleteQuoteItem:
        return 'Remove items from quotes.';
      case Permission.changeQuoteItemPrice:
        return 'Override item prices in quotes.';
      case Permission.applyQuoteDiscount:
        return 'Apply discounts to quotes.';
      case Permission.viewQuoteVersionHistory:
        return 'View the history of changes made to quotes.';
      case Permission.restoreQuoteVersion:
        return 'Restore a previous version of a quote.';
      case Permission.compareQuoteVersions:
        return 'Compare different versions of a quote.';
      case Permission.exportQuotePDF:
        return 'Export quotes as PDF documents.';
      case Permission.exportQuoteExcel:
        return 'Export quotes to Excel format.';
      case Permission.printQuote:
        return 'Print quotes directly from the system.';
      case Permission.emailQuote:
        return 'Send quotes via email to clients.';

      // Item permissions
      case Permission.createItem:
        return 'Create new items/products in the catalog.';
      case Permission.viewItem:
        return 'View item details and specifications.';
      case Permission.viewAllItems:
        return 'View all items in the system.';
      case Permission.editItem:
        return 'Edit item information and details.';
      case Permission.deleteItem:
        return 'Delete items from the catalog.';
      case Permission.uploadItemImage:
        return 'Upload images for items.';
      case Permission.deleteItemImage:
        return 'Remove images from items.';
      case Permission.importItems:
        return 'Import items from CSV or Excel files.';
      case Permission.exportItems:
        return 'Export items to CSV or Excel format.';
      case Permission.bulkEditItems:
        return 'Edit multiple items at once.';
      case Permission.bulkDeleteItems:
        return 'Delete multiple items at once.';
      case Permission.editItemPrice:
        return 'Modify item prices.';
      case Permission.viewItemCost:
        return 'View the cost price of items.';
      case Permission.editItemCost:
        return 'Edit the cost price of items.';
      case Permission.viewItemPriceHistory:
        return 'View the price change history for items.';

      // Client permissions
      case Permission.createClient:
        return 'Add new clients to the system.';
      case Permission.viewClient:
        return 'View client information and details.';
      case Permission.viewAllClients:
        return 'View all clients in the system.';
      case Permission.editClient:
        return 'Update client information.';
      case Permission.deleteClient:
        return 'Remove clients from the system.';
      case Permission.importClients:
        return 'Import clients from CSV or Excel files.';
      case Permission.exportClients:
        return 'Export client data to CSV or Excel format.';
      case Permission.mergeClients:
        return 'Merge duplicate client records.';
      case Permission.viewClientHistory:
        return 'View the transaction history for clients.';
      case Permission.viewClientStatistics:
        return 'View statistics and analytics for clients.';
      case Permission.editClientCreditLimit:
        return 'Modify credit limits for clients.';

      // User permissions
      case Permission.createUser:
        return 'Create new user accounts.';
      case Permission.viewUser:
        return 'View user profiles and information.';
      case Permission.viewAllUsers:
        return 'View all users in the system.';
      case Permission.editUser:
        return 'Edit user account information.';
      case Permission.deleteUser:
        return 'Permanently delete user accounts (restricted).';
      case Permission.activateUser:
        return 'Activate user accounts.';
      case Permission.deactivateUser:
        return 'Deactivate user accounts.';
      case Permission.resetUserPassword:
        return 'Reset user passwords.';
      case Permission.changeUserRole:
        return 'Change user roles and access levels.';
      case Permission.assignUserPermissions:
        return 'Assign specific permissions to users.';
      case Permission.removeUserPermissions:
        return 'Remove permissions from users.';
      case Permission.viewUserRequests:
        return 'View user access requests.';
      case Permission.approveUserRequest:
        return 'Approve user access requests.';
      case Permission.rejectUserRequest:
        return 'Reject user access requests.';

      // Category permissions
      case Permission.createCategory:
        return 'Create new product categories.';
      case Permission.viewCategory:
        return 'View category information.';
      case Permission.editCategory:
        return 'Edit category details.';
      case Permission.deleteCategory:
        return 'Delete categories.';
      case Permission.createSubcategory:
        return 'Create subcategories within categories.';
      case Permission.editSubcategory:
        return 'Edit subcategory information.';
      case Permission.deleteSubcategory:
        return 'Delete subcategories.';
      case Permission.reorderCategories:
        return 'Change the order of categories.';
      case Permission.assignItemsToCategory:
        return 'Assign items to categories.';

      // Report permissions
      case Permission.viewSalesReports:
        return 'View sales reports and analytics.';
      case Permission.viewRevenueReports:
        return 'View revenue and financial reports.';
      case Permission.viewQuoteConversionReports:
        return 'View reports on quote conversion rates.';
      case Permission.viewItemPerformanceReports:
        return 'View reports on item sales performance.';
      case Permission.viewInventoryReports:
        return 'View inventory and stock reports.';
      case Permission.viewClientReports:
        return 'View client-related reports.';
      case Permission.viewClientActivityReports:
        return 'View reports on client activity.';
      case Permission.viewUserActivityReports:
        return 'View reports on user activity.';
      case Permission.viewUserPerformanceReports:
        return 'View reports on user performance.';
      case Permission.exportReports:
        return 'Export reports to various formats.';
      case Permission.exportReportsPdf:
        return 'Export reports as PDF documents.';
      case Permission.scheduleReports:
        return 'Schedule reports to run automatically.';
      case Permission.viewScheduledReports:
        return 'View scheduled report configurations.';
      case Permission.editScheduledReports:
        return 'Modify scheduled report settings.';
      case Permission.deleteScheduledReports:
        return 'Delete scheduled reports.';
      case Permission.runScheduledReports:
        return 'Manually run scheduled reports.';
      case Permission.createCustomReports:
        return 'Create custom reports with specific criteria.';
      case Permission.viewCustomReports:
        return 'View custom reports created by users.';
      case Permission.editCustomReports:
        return 'Edit custom report configurations.';
      case Permission.deleteCustomReports:
        return 'Delete custom reports.';
      case Permission.shareCustomReports:
        return 'Share custom reports with other users.';
      case Permission.runCustomReports:
        return 'Run custom reports on demand.';

      // System permissions
      case Permission.accessAdminPanel:
        return 'Access the administrative control panel.';
      case Permission.viewSystemSettings:
        return 'View system configuration settings.';
      case Permission.editSystemSettings:
        return 'Modify system configuration settings.';
      case Permission.managePermissions:
        return 'Manage user permissions and roles.';
      case Permission.viewPermissions:
        return 'View permission assignments and roles.';
      case Permission.createCustomRoles:
        return 'Create custom user roles with specific permissions.';
      case Permission.editRoles:
        return 'Edit existing user roles.';
      case Permission.deleteRoles:
        return 'Delete user roles.';
      case Permission.viewSystemLogs:
        return 'View system logs and activity records.';
      case Permission.viewAuditTrail:
        return 'View audit trail of system changes.';
      case Permission.clearCache:
        return 'Clear system cache to improve performance.';
      case Permission.runSystemMaintenance:
        return 'Run system maintenance tasks.';
      case Permission.backupDatabase:
        return 'Create database backups.';
      case Permission.restoreDatabase:
        return 'Restore database from backup.';
      case Permission.viewDatabaseStats:
        return 'View database statistics and information.';

      // Notification permissions
      case Permission.createNotification:
        return 'Create new notifications.';
      case Permission.viewNotification:
        return 'View notification details.';
      case Permission.viewAllNotifications:
        return 'View all notifications in the system.';
      case Permission.deleteNotification:
        return 'Delete notifications.';
      case Permission.sendBulkNotifications:
        return 'Send notifications to multiple users at once.';
      case Permission.scheduleNotifications:
        return 'Schedule notifications to be sent later.';
      case Permission.manageNotificationTemplates:
        return 'Manage notification message templates.';

      // Document permissions
      case Permission.viewDocumentNumbers:
        return 'View document numbering settings.';
      case Permission.editDocumentNumbers:
        return 'Modify document numbering sequences.';
      case Permission.viewDocumentTemplates:
        return 'View document templates.';
      case Permission.editDocumentTemplates:
        return 'Edit document templates.';
      case Permission.createDocumentTemplates:
        return 'Create new document templates.';
      case Permission.deleteDocumentTemplates:
        return 'Delete document templates.';

      // Settings permissions
      case Permission.viewCompanySettings:
        return 'View company information and settings.';
      case Permission.editCompanySettings:
        return 'Modify company information and settings.';
      case Permission.viewTaxSettings:
        return 'View tax configuration settings.';
      case Permission.editTaxSettings:
        return 'Modify tax rates and settings.';
      case Permission.viewEmailSettings:
        return 'View email server configuration.';
      case Permission.editEmailSettings:
        return 'Modify email server settings.';
      case Permission.testEmailSettings:
        return 'Test email configuration.';
      case Permission.viewIntegrationSettings:
        return 'View third-party integration settings.';
      case Permission.editIntegrationSettings:
        return 'Configure third-party integrations.';
      case Permission.viewAppearanceSettings:
        return 'View appearance and theme settings.';
      case Permission.editAppearanceSettings:
        return 'Modify appearance and theme settings.';
    }
  }

  /// Get a short tooltip message (for compact displays)
  static String getShortTooltipMessage(Permission permission) {
    final fullMessage = getTooltipMessage(permission);
    // Return first sentence or first 60 characters
    final firstSentence = fullMessage.split('.').first;
    if (firstSentence.length <= 60) {
      return firstSentence;
    }
    return '${fullMessage.substring(0, 57)}...';
  }
}


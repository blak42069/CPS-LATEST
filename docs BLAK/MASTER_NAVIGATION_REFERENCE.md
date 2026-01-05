# MASTER NAVIGATION REFERENCE - CPS Quote App
## ⚠️ CRITICAL: Reference this before making ANY navigation changes

---

## COMPLETE SCREEN INVENTORY (47 Screens)

### Core Business Screens (10)
1. ✅ **modern_login_screen_new.dart** - Entry/login screen (REQUIRED - DO NOT DELETE)
2. ✅ **home_screen.dart** - Main hub with action cards (REQUIRED - DO NOT DELETE)
3. ✅ **improved_create_quote_screen.dart** - Create quotes (multi-step wizard)
4. ✅ **quotes_screen.dart** - List quotes/invoices
5. ✅ **quote_detail_screen.dart** - Quote details
6. ✅ **clients_screen.dart** - List clients
7. ✅ **client_detail_screen.dart** - Client details
8. ✅ **add_client_screen.dart** - Create/edit client
9. ✅ **global_search_screen.dart** - Global search
10. ✅ **reports_screen.dart** - Reports (multiple tabs)

### Admin & Management Screens (15)
11. ✅ **admin_screen.dart** - Admin panel (3 tabs: Products/Users/Requests)
12. ✅ **add_item_screen.dart** - Create/edit items
13. ✅ **add_user_screen.dart** - Create user
14. ✅ **edit_user_screen.dart** - Edit user
15. ✅ **manage_user_permissions_screen.dart** - Manage permissions
16. ✅ **import_products_screen.dart** - Import products
17. ✅ **image_upload_screen.dart** - Upload images
18. ✅ **category_management_screen.dart** - Manage categories
19. ✅ **category_management_screen_enhanced.dart** - Enhanced categories
20. ✅ **custom_role_management_screen.dart** - Custom roles
21. ✅ **document_template_management_screen.dart** - Document templates
22. ✅ **document_number_management_screen.dart** - Document numbers
23. ✅ **notification_template_management_screen.dart** - Notification templates
24. ✅ **system_admin_screen.dart** - System admin
25. ✅ **system_log_viewer_screen.dart** - System logs

### Settings & Configuration Screens (6)
26. ✅ **settings_screen.dart** - Settings
27. ✅ **user_preferences_screen.dart** - User preferences
28. ✅ **appearance_settings_screen.dart** - Appearance settings
29. ✅ **system_settings_screen.dart** - System settings
30. ✅ **integration_settings_screen.dart** - Integration settings
31. ✅ **admin_migration_screen.dart** - Data migration

### Special Purpose Screens (16)
32. ✅ **supabase_setup_screen.dart** - Initial setup (REQUIRED - DO NOT DELETE)
33. ✅ **create_quote_screen.dart** - Legacy create quote (may be deprecated)
34. ✅ **quote_version_history_screen.dart** - Version history
35. ✅ **quote_version_comparison_screen.dart** - Compare versions
36. ✅ **client_import_screen.dart** - Import clients
37. ✅ **select_product_screen.dart** - Select product
38. ✅ **pdf_preview_screen.dart** - PDF preview
39. ✅ **bulk_notifications_screen.dart** - Bulk notifications
40. ✅ **scheduled_reports_screen.dart** - Scheduled reports
41. ✅ **custom_report_builder_screen.dart** - Build custom reports
42. ✅ **custom_reports_list_screen.dart** - List custom reports
43. ✅ **profile_screen.dart** - User profile
44. ✅ **request_access_screen.dart** - Request access
45. ✅ **user_requests_screen.dart** - View requests
46. ✅ **pin_reset_screen.dart** - Reset PIN
47. ✅ **item_price_history_screen.dart** - Price history

---

## CRITICAL SCREENS - NEVER DELETE

### ⛔ ABSOLUTELY REQUIRED:
1. **modern_login_screen_new.dart** - App entry point
2. **home_screen.dart** - Main navigation hub
3. **supabase_setup_screen.dart** - Initial database setup
4. **app_drawer.dart** (widget) - Global navigation menu
5. **base_scaffold.dart** (widget) - Layout wrapper

---

## NAVIGATION FLOW MAP

### Entry Flow
```
main.dart
  ├─> Tables exist? YES → ModernLoginScreen
  └─> Tables exist? NO → SupabaseSetupScreen → ModernLoginScreen
        └─> Login Success → HomeScreen
```

### Home Screen Navigation (9 Cards)
```
HomeScreen
  ├─> Create Quote Card → ImprovedCreateQuoteScreen
  ├─> View Quotes Card → QuotesScreen (documentType: 'quote')
  ├─> View Invoices Card → QuotesScreen (documentType: 'Invoice')
  ├─> Admin Panel Card → AdminScreen (if admin)
  ├─> Global Search Card → GlobalSearchScreen
  ├─> Clients Card → ClientsScreen
  ├─> Reports & Analytics Card → ReportsScreen
  ├─> Profile Card → ProfileScreen
  └─> Settings Card → SettingsScreen
```

### Quote Management Flow
```
HomeScreen
  └─> Create Quote Card
      └─> ImprovedCreateQuoteScreen (4 steps)
          └─> Success → QuoteDetailScreen

HomeScreen
  └─> View Quotes Card
      └─> QuotesScreen
          ├─> Quote Card Tap → QuoteDetailScreen
          ├─> Create Quote (FAB) → ImprovedCreateQuoteScreen
          └─> Edit Button → ImprovedCreateQuoteScreen (edit mode)

QuoteDetailScreen
  ├─> Generate Invoice → Converts quote to invoice
  ├─> Generate PDF → PdfPreviewScreen
  ├─> Version History → QuoteVersionHistoryScreen
  └─> Edit → ImprovedCreateQuoteScreen (edit mode)
```

### Client Management Flow
```
HomeScreen
  └─> Clients Card
      └─> ClientsScreen
          ├─> Client Card Tap → ClientDetailScreen
          ├─> Add Client (FAB) → AddClientScreen
          └─> Import Clients → ClientImportScreen

ClientDetailScreen
  ├─> Quotes Tab → Quote List → QuoteDetailScreen
  ├─> Invoices Tab → Invoice List → QuoteDetailScreen
  └─> Edit → AddClientScreen (edit mode)
```

### Admin Panel Flow
```
HomeScreen
  └─> Admin Panel Card
      └─> AdminScreen (3 tabs)
          ├─> Products Tab
          │   ├─> Add Item (FAB) → AddItemScreen
          │   ├─> Edit Item → AddItemScreen (edit mode)
          │   ├─> Import Products → ImportProductsScreen
          │   └─> Image Upload → ImageUploadScreen
          ├─> Users Tab
          │   ├─> Add User (FAB) → AddUserScreen
          │   ├─> Edit User → EditUserScreen
          │   └─> Manage Permissions → ManageUserPermissionsScreen
          └─> User Requests Tab
              └─> Approve/Reject Requests
```

### Search Flow
```
HomeScreen
  └─> Global Search Card
      └─> GlobalSearchScreen
          ├─> Item Result → Item Details
          ├─> Quote Result → QuoteDetailScreen
          └─> Client Result → ClientDetailScreen
```

### Reports Flow
```
HomeScreen
  └─> Reports & Analytics Card
      └─> ReportsScreen (multiple tabs)
          ├─> Sales Reports
          ├─> Revenue Reports
          ├─> Conversion Reports
          ├─> Client Statistics
          ├─> Item Performance
          ├─> Inventory Reports
          ├─> User Activity
          └─> User Performance

Drawer
  ├─> Scheduled Reports → ScheduledReportsScreen
  └─> Custom Reports → CustomReportBuilderScreen
```

---

## DRAWER NAVIGATION (app_drawer.dart)

### Always Accessible Menu Items:
- Home → HomeScreen
- Global Search → GlobalSearchScreen
- Quotes → QuotesScreen
- Invoices → QuotesScreen (documentType: 'invoice')
- Clients → ClientsScreen
- Reports & Analytics → ReportsScreen
- Profile → ProfileScreen
- User Preferences → UserPreferencesScreen
- Settings → SettingsScreen
- About → About Dialog
- Logout → ModernLoginScreen

### Permission-Based Menu Items:
- Admin Panel → AdminScreen (Permission.accessAdminPanel)
- Categories → CategoryManagementScreen (Permission.viewCategory)
- Appearance → AppearanceSettingsScreen (Permission.viewAppearanceSettings)
- System Administration → SystemAdminScreen (System permissions)
- Custom Roles → CustomRoleManagementScreen (Permission.createCustomRoles)
- System Settings → SystemSettingsScreen (Permission.viewSystemSettings)
- System Logs → SystemLogViewerScreen (Permission.viewSystemLogs)
- Document Numbers → DocumentNumberManagementScreen (Permission.viewDocumentNumbers)
- Document Templates → DocumentTemplateManagementScreen (Permission.viewDocumentTemplates)
- Notification Templates → NotificationTemplateManagementScreen (Permission.manageNotificationTemplates)
- Integration Settings → IntegrationSettingsScreen (Permission.viewIntegrationSettings)
- Import Clients → ClientImportScreen (Permission.importClients)
- Add New User → AddUserScreen (Permission.createUser)
- Scheduled Reports → ScheduledReportsScreen (Permission.viewScheduledReports)
- Custom Reports → CustomReportBuilderScreen (Permission.createCustomReports)

---

## BUTTON NAVIGATION PATTERNS

### Floating Action Buttons (FAB):
- **QuotesScreen**: Create Quote → ImprovedCreateQuoteScreen
- **ClientsScreen**: Add Client → AddClientScreen
- **AdminScreen (Products Tab)**: Add Item → AddItemScreen
- **AdminScreen (Users Tab)**: Add User → AddUserScreen

### Card Taps (Navigate to Details):
- **QuotesScreen**: Quote cards → QuoteDetailScreen
- **ClientsScreen**: Client cards → ClientDetailScreen
- **ClientDetailScreen**: Quote/Invoice cards → QuoteDetailScreen
- **GlobalSearchScreen**: Results → QuoteDetailScreen/ClientDetailScreen

### AppBar Actions:
- **HomeScreen**: Notification Bell (dialog), Logout → ModernLoginScreen
- **QuoteDetailScreen**: Edit → ImprovedCreateQuoteScreen, Generate Invoice, PDF, Export
- **ClientDetailScreen**: Edit → AddClientScreen

---

## SCREEN DEPENDENCIES

### Parent-Child Relationships:
- **HomeScreen** → Parent of all main feature screens
- **QuotesScreen** → Parent of QuoteDetailScreen
- **QuoteDetailScreen** → Parent of QuoteVersionHistoryScreen
- **ClientsScreen** → Parent of ClientDetailScreen → Parent of AddClientScreen
- **AdminScreen** → Parent of AddItemScreen, AddUserScreen, EditUserScreen, etc.

### Independent Screens:
- SettingsScreen, ProfileScreen, ReportsScreen, GlobalSearchScreen
- UserPreferencesScreen, AppearanceSettingsScreen, SystemSettingsScreen
- SystemAdminScreen, SystemLogViewerScreen, CategoryManagementScreen
- CustomRoleManagementScreen, DocumentTemplateManagementScreen
- NotificationTemplateManagementScreen, DocumentNumberManagementScreen
- IntegrationSettingsScreen, ScheduledReportsScreen, CustomReportBuilderScreen

### Screens with Tabs:
- **AdminScreen**: Products | Users | User Requests (3 tabs)
- **ReportsScreen**: Multiple report type tabs
- **ClientDetailScreen**: Quotes | Invoices (2 tabs)

---

## CRITICAL WIDGETS

### Navigation Widgets:
- **app_drawer.dart** - Global side menu (used by ALL screens)
- **base_scaffold.dart** - Consistent scaffold wrapper
- **custom_card.dart** - Clickable cards for navigation
- **custom_button.dart** - Styled buttons

### Display Widgets:
- **loading_indicator.dart** - Loading states
- **enhanced_notification_bell.dart** - Notification display
- **johannesburg_clock.dart** - Clock widget
- **monthly_calendar.dart** - Calendar widget

---

## PERMISSION SYSTEM

### Key Permissions:
- `Permission.accessAdminPanel` - Admin panel access
- `Permission.viewCategory` - Category management
- `Permission.importClients` - Import clients
- `Permission.importProducts` - Import products
- `Permission.createUser` - Create users
- `Permission.viewDocumentTemplates` - Document templates
- `Permission.manageNotificationTemplates` - Notification templates
- And many more...

### Permission Checks:
- Done via `PermissionService.hasPermission()`
- Screens check permissions before showing
- Drawer menu items hidden/shown based on permissions
- Buttons hidden/shown based on permissions

---

## SAFETY CHECKLIST BEFORE DELETING SCREENS

### ⚠️ ALWAYS CHECK:

1. **Navigation References:**
   - [ ] Search for screen name in all .dart files
   - [ ] Check Navigator.push/pushReplacement calls
   - [ ] Check import statements
   - [ ] Check drawer menu (app_drawer.dart)
   - [ ] Check home screen cards (home_screen.dart)

2. **Permission Checks:**
   - [ ] Check if screen requires specific permissions
   - [ ] Verify PermissionService references
   - [ ] Check if removing breaks permission system

3. **Service Dependencies:**
   - [ ] Check if screen uses unique services
   - [ ] Verify service methods aren't only used by this screen
   - [ ] Check database table dependencies

4. **Widget Dependencies:**
   - [ ] Check if screen exports widgets used elsewhere
   - [ ] Verify custom widgets aren't screen-specific

5. **Data Flow:**
   - [ ] Check if screen is part of critical data flow
   - [ ] Verify no screens depend on this screen's output
   - [ ] Check if removing breaks user workflows

6. **Alternative Screens:**
   - [ ] Check if functionality exists in other screens
   - [ ] Verify no duplicate screens before deleting
   - [ ] Consider if screen is legacy (like create_quote_screen.dart)

### ⛔ NEVER DELETE WITHOUT CHECKING:
- ModernLoginScreen (entry point)
- HomeScreen (main hub)
- AppDrawer (global navigation)
- BaseScaffold (layout wrapper)
- Screens referenced in drawer menu
- Screens with active navigation paths

### ✅ ALWAYS:
- Search codebase for screen name before deletion
- Check all navigation flows
- Verify no broken imports
- Test navigation after changes

---

## NAVIGATION METHODS USED

1. **Navigator.push()** - Most common, pushes new screen
2. **Navigator.pushReplacement()** - Replaces current screen (login → home)
3. **Navigator.pushAndRemoveUntil()** - Clears stack (logout)
4. **Navigator.pop()** - Returns to previous screen
5. **Navigator.pop(context, result)** - Returns with data

---

## QUICK REFERENCE COMMANDS

### To find all references to a screen:
```bash
grep -r "ScreenName" lib/
```

### To find navigation calls:
```bash
grep -r "Navigator.push" lib/screens/
```

### To find imports:
```bash
grep -r "import.*screen_name" lib/
```

---

## LAST UPDATED
- Date: 2024
- Total Screens: 47
- Navigation Documentation: Complete
- Safety Checklist: Included

---

## NOTES
- This is a living document - update when screens are added/removed
- Always reference this before making navigation changes
- Use the safety checklist before deleting any screen
- Test navigation flows after any changes


import 'dart:ui';
import 'package:flutter/material.dart';
import '../utils/constants.dart';
import '../screens/home_screen.dart';
import '../screens/admin_screen.dart';
import '../screens/profile_screen.dart';
import '../screens/clients_screen.dart';
import '../screens/settings_screen.dart';
import '../screens/reports_screen.dart';
import '../screens/global_search_screen.dart';
import '../screens/user_preferences_screen.dart';
import '../screens/system_admin_screen.dart';
import '../screens/system_settings_screen.dart';
import '../screens/category_management_screen.dart';
import '../screens/system_log_viewer_screen.dart';
import '../screens/document_template_management_screen.dart';
import '../screens/client_import_screen.dart';
import '../screens/custom_role_management_screen.dart';
import '../screens/notification_template_management_screen.dart';
import '../screens/document_number_management_screen.dart';
import '../screens/integration_settings_screen.dart';
import '../screens/appearance_settings_screen.dart';
import '../screens/add_user_screen.dart';
import '../screens/scheduled_reports_screen.dart';
import '../screens/custom_report_builder_screen.dart';
import '../screens/realtime_debug_screen.dart';
import '../models/user_model.dart';
import '../services/permission_service.dart';
import '../models/permission_model_v2.dart';
// Import the new drawer components
import 'drawer_menu_item.dart';
import 'drawer_header.dart';
import 'drawer_section_title.dart';
import 'drawer_divider.dart';
import 'logout_button.dart';

class AppDrawer extends StatefulWidget {
  final UserModel? currentUser;
  final String currentScreen;

  const AppDrawer({
    super.key,
    required this.currentUser,
    this.currentScreen = 'home',
  });

  @override
  State<AppDrawer> createState() => _AppDrawerState();
}

class _AppDrawerState extends State<AppDrawer> {
  final PermissionService _permissionService = PermissionService();
  bool _canAccessAdmin = false;
  bool _canViewCategories = false;
  bool _canAccessSystemAdmin = false;
  bool _canViewSystemSettings = false;
  bool _canViewSystemLogs = false;
  bool _canManageTemplates = false;
  bool _canImportClients = false;
  bool _canManageCustomRoles = false;
  bool _canManageNotificationTemplates = false;
  bool _canViewDocumentNumbers = false;
  bool _canViewIntegrationSettings = false;
  bool _canViewAppearanceSettings = false;
  bool _canCreateUser = false;
  bool _canViewScheduledReports = false;
  bool _canCreateCustomReports = false;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadPermissions();
  }

  Future<void> _loadPermissions() async {
    if (widget.currentUser == null) {
      setState(() => _isLoading = false);
      return;
    }

    final canAccessAdmin = await _permissionService.hasPermission(
      Permission.accessAdminPanel,
    );
    final canViewCategories = await _permissionService.hasPermission(
      Permission.viewCategory,
    );
    final canAccessSystemAdmin = await _permissionService.hasAnyPermission([
      Permission.clearCache,
      Permission.runSystemMaintenance,
      Permission.backupDatabase,
      Permission.restoreDatabase,
    ]);
    final canViewSystemSettings = await _permissionService.hasPermission(
      Permission.viewSystemSettings,
    );
    final canViewSystemLogs = await _permissionService.hasPermission(
      Permission.viewSystemLogs,
    );
    final canManageTemplates = await _permissionService.hasPermission(
      Permission.viewDocumentTemplates,
    );
    final canImportClients = await _permissionService.hasPermission(
      Permission.importClients,
    );
    final canManageCustomRoles = await _permissionService.hasPermission(
      Permission.createCustomRoles,
    );
    final canManageNotificationTemplates = await _permissionService
        .hasPermission(Permission.manageNotificationTemplates);
    final canViewDocumentNumbers = await _permissionService.hasPermission(
      Permission.viewDocumentNumbers,
    );
    final canViewIntegrationSettings = await _permissionService.hasPermission(
      Permission.viewIntegrationSettings,
    );
    final canViewAppearanceSettings = await _permissionService.hasPermission(
      Permission.viewAppearanceSettings,
    );
    final canCreateUser = await _permissionService.hasPermission(
      Permission.createUser,
    );
    final canViewScheduledReports = await _permissionService.hasPermission(
      Permission.viewScheduledReports,
    );
    final canCreateCustomReports = await _permissionService.hasPermission(
      Permission.createCustomReports,
    );

    if (mounted) {
      setState(() {
        _canAccessAdmin = canAccessAdmin;
        _canViewCategories = canViewCategories;
        _canAccessSystemAdmin = canAccessSystemAdmin;
        _canViewSystemSettings = canViewSystemSettings;
        _canViewSystemLogs = canViewSystemLogs;
        _canManageTemplates = canManageTemplates;
        _canImportClients = canImportClients;
        _canManageCustomRoles = canManageCustomRoles;
        _canManageNotificationTemplates = canManageNotificationTemplates;
        _canViewDocumentNumbers = canViewDocumentNumbers;
        _canViewIntegrationSettings = canViewIntegrationSettings;
        _canViewAppearanceSettings = canViewAppearanceSettings;
        _canCreateUser = canCreateUser;
        _canViewScheduledReports = canViewScheduledReports;
        _canCreateCustomReports = canCreateCustomReports;
        _isLoading = false;
      });
    }
  }

  void _showAboutDialog(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.black.withValues(
          alpha: 204,
        ), // Semi-transparent dark background
        title: const Text(
          'About CPS Smart Central',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 20,
            color: Colors.white,
          ),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.white.withValues(
                          alpha: 51,
                        ), // 0.2 opacity
                        blurRadius: 20,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                  child: Image.asset(
                    'assets/logo/thecpslogo.png', // Using the correct logo path
                    height: 80,
                    fit: BoxFit.contain,
                  ),
                ),
              ),
              const SizedBox(height: 24),
              const Text(
                'Canyon Protection Services (Pty) Ltd',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(
                    alpha: 77,
                  ), // Semi-transparent dark background
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 38), // 0.15 opacity
                    width: 1.5,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 51), // 0.2 opacity
                      blurRadius: 4,
                      spreadRadius: 1,
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.location_on_rounded,
                          color: Colors.white,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            AppConstants.companyAddress,
                            style: const TextStyle(
                              fontSize: 15,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Icon(
                          Icons.phone_rounded,
                          color: Colors.white,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Tel: ${AppConstants.companyPhone}',
                          style: const TextStyle(
                            fontSize: 15,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Icon(
                          Icons.language_rounded,
                          color: Colors.white,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          AppConstants.companyWebsite,
                          style: const TextStyle(
                            fontSize: 15,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            style: TextButton.styleFrom(
              backgroundColor: AppConstants.primaryColor,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: const Text(
              'Close',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ),
        ],
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        contentPadding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
        actionsPadding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Drawer(
      elevation: 8,
      backgroundColor: Colors.transparent,
      width: 320, // Wider drawer to prevent squashing
      child: ClipRRect(
        borderRadius: const BorderRadius.only(
          topRight: Radius.circular(20),
          bottomRight: Radius.circular(20),
        ),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: Container(
            height: MediaQuery.of(context).size.height,
            decoration: BoxDecoration(
              color: Colors.black.withValues(
                alpha: 179,
              ), // Darker background for better readability
              border: Border.all(
                color: Colors.white.withValues(alpha: 51), // ~0.2 opacity
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 77), // ~0.3 opacity
                  blurRadius: 10,
                  spreadRadius: 1,
                ),
              ],
            ),
            // Use ListView instead of Column to prevent overflow
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                // Use the new AppDrawerHeader component
                AppDrawerHeader(currentUser: widget.currentUser),

                // Use the new DrawerSectionTitle component
                const DrawerSectionTitle(title: 'NAVIGATION MENU'),

                // Use the new DrawerMenuItem component for Home
                DrawerMenuItem(
                  title: 'Home',
                  icon: Icons.home_rounded,
                  iconColor: AppConstants.primaryColor,
                  isSelected: widget.currentScreen == 'home',
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.pushReplacement(
                      context,
                      MaterialPageRoute<Widget>(
                        builder: (context) => const HomeScreen(),
                      ),
                    );
                  },
                ),

                // Use the new DrawerMenuItem component for Global Search
                DrawerMenuItem(
                  title: 'Global Search',
                  icon: Icons.search_rounded,
                  iconColor: AppConstants.accentColor,
                  isSelected: widget.currentScreen == 'search',
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.push(
                      context,
                      MaterialPageRoute<Widget>(
                        builder: (context) => const GlobalSearchScreen(),
                      ),
                    );
                  },
                ),

                // Use the new DrawerMenuItem component for Clients
                DrawerMenuItem(
                  title: 'Clients',
                  icon: Icons.business_rounded,
                  iconColor: AppConstants.redBrownColor,
                  isSelected: widget.currentScreen == 'clients',
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.push(
                      context,
                      MaterialPageRoute<Widget>(
                        builder: (context) => const ClientsScreen(),
                      ),
                    );
                  },
                ),

                // Use the new DrawerMenuItem component for Reports
                DrawerMenuItem(
                  title: 'Reports & Analytics',
                  icon: Icons.analytics_rounded,
                  iconColor: AppConstants.greenColor,
                  isSelected: widget.currentScreen == 'reports',
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.push(
                      context,
                      MaterialPageRoute<Widget>(
                        builder: (context) => const ReportsScreen(),
                      ),
                    );
                  },
                ),

                // Use the new DrawerMenuItem component for Admin Panel
                if (!_isLoading && _canAccessAdmin)
                  DrawerMenuItem(
                    title: 'Admin Panel',
                    icon: Icons.admin_panel_settings_rounded,
                    iconColor: AppConstants.primaryColor,
                    isSelected: widget.currentScreen == 'admin',
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute<Widget>(
                          builder: (context) => const AdminScreen(),
                        ),
                      );
                    },
                  ),

                // Category Management (Permission-based)
                if (!_isLoading && _canViewCategories)
                  DrawerMenuItem(
                    title: 'Categories',
                    icon: Icons.category,
                    iconColor: Colors.purple,
                    isSelected: widget.currentScreen == 'category_management',
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute<Widget>(
                          builder: (context) =>
                              const CategoryManagementScreen(),
                        ),
                      );
                    },
                  ),

                // Use the new DrawerMenuItem component for Profile
                DrawerMenuItem(
                  title: 'Profile',
                  icon: Icons.person_rounded,
                  iconColor: AppConstants.grayColor,
                  isSelected: widget.currentScreen == 'profile',
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.push(
                      context,
                      MaterialPageRoute<Widget>(
                        builder: (context) => const ProfileScreen(),
                      ),
                    );
                  },
                ),

                // Use the new DrawerMenuItem component for User Preferences
                DrawerMenuItem(
                  title: 'User Preferences',
                  icon: Icons.tune_rounded,
                  iconColor: AppConstants.accentColor,
                  isSelected: widget.currentScreen == 'preferences',
                  onTap: () {
                    Navigator.pop(context);
                    if (widget.currentUser != null) {
                      Navigator.push(
                        context,
                        MaterialPageRoute<Widget>(
                          builder: (context) => UserPreferencesScreen(
                            currentUser: widget.currentUser!,
                          ),
                        ),
                      );
                    }
                  },
                ),

                // Use the new DrawerMenuItem component for Settings
                DrawerMenuItem(
                  title: 'Settings',
                  icon: Icons.settings_rounded,
                  iconColor: AppConstants.accentColor,
                  isSelected: widget.currentScreen == 'settings',
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.push(
                      context,
                      MaterialPageRoute<Widget>(
                        builder: (context) =>
                            SettingsScreen(currentUser: widget.currentUser),
                      ),
                    );
                  },
                ),

                // Appearance Settings (Permission-based)
                if (!_isLoading && _canViewAppearanceSettings)
                  DrawerMenuItem(
                    title: 'Appearance',
                    icon: Icons.palette,
                    iconColor: Colors.purple,
                    isSelected: widget.currentScreen == 'appearance_settings',
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute<Widget>(
                          builder: (context) =>
                              const AppearanceSettingsScreen(),
                        ),
                      );
                    },
                  ),

                // System Administration (Permission-based)
                if (!_isLoading && _canAccessSystemAdmin)
                  DrawerMenuItem(
                    title: 'System Administration',
                    icon: Icons.admin_panel_settings,
                    iconColor: Colors.red,
                    isSelected: widget.currentScreen == 'system_admin',
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute<Widget>(
                          builder: (context) => SystemAdminScreen(
                            currentUser: widget.currentUser,
                          ),
                        ),
                      );
                    },
                  ),

                // Custom Role Management (Permission-based)
                if (!_isLoading && _canManageCustomRoles)
                  DrawerMenuItem(
                    title: 'Custom Roles',
                    icon: Icons.admin_panel_settings_rounded,
                    iconColor: Colors.deepPurple,
                    isSelected: widget.currentScreen == 'custom_roles',
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute<Widget>(
                          builder: (context) =>
                              const CustomRoleManagementScreen(),
                        ),
                      );
                    },
                  ),

                // System Settings (Permission-based)
                if (!_isLoading && _canViewSystemSettings)
                  DrawerMenuItem(
                    title: 'System Settings',
                    icon: Icons.settings_applications,
                    iconColor: Colors.orange,
                    isSelected: widget.currentScreen == 'system_settings',
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute<Widget>(
                          builder: (context) => SystemSettingsScreen(
                            currentUser: widget.currentUser,
                          ),
                        ),
                      );
                    },
                  ),

                // System Logs (Permission-based)
                if (!_isLoading && _canViewSystemLogs)
                  DrawerMenuItem(
                    title: 'System Logs',
                    icon: Icons.history,
                    iconColor: Colors.purple,
                    isSelected: widget.currentScreen == 'system_logs',
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute<Widget>(
                          builder: (context) => SystemLogViewerScreen(
                            currentUser: widget.currentUser,
                          ),
                        ),
                      );
                    },
                  ),

                // Realtime Debug (Permission-based: admin or system admin)
                if (!_isLoading && (_canAccessAdmin || _canAccessSystemAdmin))
                  DrawerMenuItem(
                    title: 'Realtime Debug',
                    icon: Icons.bolt,
                    iconColor: Colors.lightBlue,
                    isSelected: widget.currentScreen == 'realtime_debug',
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute<Widget>(
                          builder: (context) => const RealtimeDebugScreen(),
                        ),
                      );
                    },
                  ),

                // Document Numbers (Permission-based)
                if (!_isLoading && _canViewDocumentNumbers)
                  DrawerMenuItem(
                    title: 'Document Numbers',
                    icon: Icons.tag,
                    iconColor: Colors.teal,
                    isSelected: widget.currentScreen == 'document_numbers',
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute<Widget>(
                          builder: (context) =>
                              const DocumentNumberManagementScreen(),
                        ),
                      );
                    },
                  ),

                // Document Templates (Permission-based)
                if (!_isLoading && _canManageTemplates)
                  DrawerMenuItem(
                    title: 'Document Templates',
                    icon: Icons.description_outlined,
                    iconColor: Colors.teal,
                    isSelected: widget.currentScreen == 'document_templates',
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute<Widget>(
                          builder: (context) =>
                              DocumentTemplateManagementScreen(
                                currentUser: widget.currentUser,
                              ),
                        ),
                      );
                    },
                  ),

                // Notification Templates (Permission-based)
                if (!_isLoading && _canManageNotificationTemplates)
                  DrawerMenuItem(
                    title: 'Notification Templates',
                    icon: Icons.notifications_active,
                    iconColor: Colors.amber,
                    isSelected:
                        widget.currentScreen == 'notification_templates',
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute<Widget>(
                          builder: (context) =>
                              NotificationTemplateManagementScreen(
                                currentUser: widget.currentUser,
                              ),
                        ),
                      );
                    },
                  ),

                // Integration Settings (Permission-based)
                if (!_isLoading && _canViewIntegrationSettings)
                  DrawerMenuItem(
                    title: 'Integration Settings',
                    icon: Icons.integration_instructions,
                    iconColor: Colors.indigo,
                    isSelected: widget.currentScreen == 'integration_settings',
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute<Widget>(
                          builder: (context) =>
                              const IntegrationSettingsScreen(),
                        ),
                      );
                    },
                  ),

                // Client Import (Permission-based)
                if (!_isLoading && _canImportClients)
                  DrawerMenuItem(
                    title: 'Import Clients',
                    icon: Icons.upload_file,
                    iconColor: Colors.cyan,
                    isSelected: widget.currentScreen == 'client_import',
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute<Widget>(
                          builder: (context) => ClientImportScreen(
                            currentUser: widget.currentUser,
                          ),
                        ),
                      );
                    },
                  ),

                // Add User (Permission-based)
                if (!_isLoading && _canCreateUser)
                  DrawerMenuItem(
                    title: 'Add New User',
                    icon: Icons.person_add,
                    iconColor: Colors.blue,
                    isSelected: widget.currentScreen == 'add_user',
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute<Widget>(
                          builder: (context) => const AddUserScreen(),
                        ),
                      );
                    },
                  ),

                // Scheduled Reports (Permission-based)
                if (!_isLoading && _canViewScheduledReports)
                  DrawerMenuItem(
                    title: 'Scheduled Reports',
                    icon: Icons.schedule,
                    iconColor: Colors.deepOrange,
                    isSelected: widget.currentScreen == 'scheduled_reports',
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute<Widget>(
                          builder: (context) => const ScheduledReportsScreen(),
                        ),
                      );
                    },
                  ),

                // Custom Report Builder (Permission-based)
                if (!_isLoading && _canCreateCustomReports)
                  DrawerMenuItem(
                    title: 'Custom Reports',
                    icon: Icons.bar_chart,
                    iconColor: Colors.green,
                    isSelected: widget.currentScreen == 'custom_reports',
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute<Widget>(
                          builder: (context) =>
                              const CustomReportBuilderScreen(),
                        ),
                      );
                    },
                  ),

                // Use the new DrawerMenuItem component for About
                DrawerMenuItem(
                  title: 'About',
                  icon: Icons.info_outline_rounded,
                  iconColor: AppConstants.primaryColor,
                  isSelected: widget.currentScreen == 'about',
                  onTap: () {
                    Navigator.pop(context);
                    _showAboutDialog(context);
                  },
                ),

                // Use the new DrawerDivider component
                const DrawerDivider(),

                // Use the new LogoutButton component
                const LogoutButton(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

import 'dart:ui';
import 'package:flutter/material.dart';
import '../models/user_model.dart';
import '../utils/constants.dart';
import '../utils/helpers.dart';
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
import '../pages/conversations_page.dart';
import '../services/permission_service.dart';
import '../models/permission_model_v2.dart';
import 'logout_button.dart';

/// M3 Expressive Navigation Rail to replace the drawer
/// Maintains same icon order and user profile at top
class ExpressiveNavigationRail extends StatefulWidget {
  final UserModel? currentUser;
  final String currentScreen;
  final Widget child;

  const ExpressiveNavigationRail({
    super.key,
    required this.currentUser,
    required this.currentScreen,
    required this.child,
  });

  @override
  State<ExpressiveNavigationRail> createState() =>
      _ExpressiveNavigationRailState();
}

class _ExpressiveNavigationRailState extends State<ExpressiveNavigationRail> {
  final PermissionService _permissionService = PermissionService();
  bool _isExpanded = true;
  bool _isLoading = true;

  // Permission flags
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

  void _navigateToScreen(Widget screen) {
    Navigator.push(
      context,
      MaterialPageRoute<Widget>(builder: (context) => screen),
    );
  }

  void _navigateToScreenReplacement(Widget screen) {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute<Widget>(builder: (context) => screen),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        // Navigation Rail
        Container(
          width: _isExpanded ? 280 : 80,
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 179),
            border: Border(
              right: BorderSide(
                color: Colors.white.withValues(alpha: 51),
                width: 1.5,
              ),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 77),
                blurRadius: 10,
                spreadRadius: 1,
              ),
            ],
          ),
          child: ClipRect(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
              child: Column(
                children: [
                  // User Profile Section at Top (M3 Expressive)
                  _buildUserProfileSection(),

                  const Divider(color: Color(0xFF323232), thickness: 1.5),

                  // Navigation Items
                  Expanded(
                    child: ListView(
                      padding: EdgeInsets.zero,
                      children: [
                        _buildNavItem(
                          icon: Icons.home_rounded,
                          label: 'Home',
                          iconColor: AppConstants.primaryColor,
                          isSelected: widget.currentScreen == 'home',
                          onTap: () =>
                              _navigateToScreenReplacement(const HomeScreen()),
                        ),
                        _buildNavItem(
                          icon: Icons.search_rounded,
                          label: 'Global Search',
                          iconColor: AppConstants.accentColor,
                          isSelected: widget.currentScreen == 'search',
                          onTap: () =>
                              _navigateToScreen(const GlobalSearchScreen()),
                        ),
                        _buildNavItem(
                          icon: Icons.business_rounded,
                          label: 'Clients',
                          iconColor: AppConstants.redBrownColor,
                          isSelected: widget.currentScreen == 'clients',
                          onTap: () => _navigateToScreen(const ClientsScreen()),
                        ),
                        _buildNavItem(
                          icon: Icons.analytics_rounded,
                          label: 'Reports & Analytics',
                          iconColor: AppConstants.greenColor,
                          isSelected: widget.currentScreen == 'reports',
                          onTap: () => _navigateToScreen(const ReportsScreen()),
                        ),
                        _buildNavItem(
                          icon: Icons.chat_bubble_rounded,
                          label: 'Chat',
                          iconColor: AppConstants.accentColor,
                          isSelected: widget.currentScreen == 'chat',
                          onTap: () => Navigator.push<void>(
                            context,
                            ConversationsPage.route(),
                          ),
                        ),
                        if (!_isLoading && _canAccessAdmin)
                          _buildNavItem(
                            icon: Icons.admin_panel_settings_rounded,
                            label: 'Admin Panel',
                            iconColor: AppConstants.primaryColor,
                            isSelected: widget.currentScreen == 'admin',
                            onTap: () => _navigateToScreen(const AdminScreen()),
                          ),
                        if (!_isLoading && _canViewCategories)
                          _buildNavItem(
                            icon: Icons.category,
                            label: 'Categories',
                            iconColor: Colors.purple,
                            isSelected:
                                widget.currentScreen == 'category_management',
                            onTap: () => _navigateToScreen(
                              const CategoryManagementScreen(),
                            ),
                          ),
                        _buildNavItem(
                          icon: Icons.person_rounded,
                          label: 'Profile',
                          iconColor: AppConstants.grayColor,
                          isSelected: widget.currentScreen == 'profile',
                          onTap: () => _navigateToScreen(const ProfileScreen()),
                        ),
                        _buildNavItem(
                          icon: Icons.tune_rounded,
                          label: 'User Preferences',
                          iconColor: AppConstants.accentColor,
                          isSelected: widget.currentScreen == 'preferences',
                          onTap: () {
                            if (widget.currentUser != null) {
                              _navigateToScreen(
                                UserPreferencesScreen(
                                  currentUser: widget.currentUser!,
                                ),
                              );
                            }
                          },
                        ),
                        _buildNavItem(
                          icon: Icons.settings_rounded,
                          label: 'Settings',
                          iconColor: AppConstants.accentColor,
                          isSelected: widget.currentScreen == 'settings',
                          onTap: () => _navigateToScreen(
                            SettingsScreen(currentUser: widget.currentUser),
                          ),
                        ),
                        if (!_isLoading && _canViewAppearanceSettings)
                          _buildNavItem(
                            icon: Icons.palette,
                            label: 'Appearance',
                            iconColor: Colors.purple,
                            isSelected:
                                widget.currentScreen == 'appearance_settings',
                            onTap: () => _navigateToScreen(
                              const AppearanceSettingsScreen(),
                            ),
                          ),
                        if (!_isLoading && _canAccessSystemAdmin)
                          _buildNavItem(
                            icon: Icons.admin_panel_settings,
                            label: 'System Administration',
                            iconColor: Colors.red,
                            isSelected: widget.currentScreen == 'system_admin',
                            onTap: () => _navigateToScreen(
                              SystemAdminScreen(
                                currentUser: widget.currentUser,
                              ),
                            ),
                          ),
                        if (!_isLoading && _canManageCustomRoles)
                          _buildNavItem(
                            icon: Icons.admin_panel_settings_rounded,
                            label: 'Custom Roles',
                            iconColor: Colors.deepPurple,
                            isSelected: widget.currentScreen == 'custom_roles',
                            onTap: () => _navigateToScreen(
                              const CustomRoleManagementScreen(),
                            ),
                          ),
                        if (!_isLoading && _canViewSystemSettings)
                          _buildNavItem(
                            icon: Icons.settings_applications,
                            label: 'System Settings',
                            iconColor: Colors.orange,
                            isSelected:
                                widget.currentScreen == 'system_settings',
                            onTap: () => _navigateToScreen(
                              SystemSettingsScreen(
                                currentUser: widget.currentUser,
                              ),
                            ),
                          ),
                        if (!_isLoading && _canViewSystemLogs)
                          _buildNavItem(
                            icon: Icons.history,
                            label: 'System Logs',
                            iconColor: Colors.purple,
                            isSelected: widget.currentScreen == 'system_logs',
                            onTap: () => _navigateToScreen(
                              SystemLogViewerScreen(
                                currentUser: widget.currentUser,
                              ),
                            ),
                          ),
                        if (!_isLoading && _canViewDocumentNumbers)
                          _buildNavItem(
                            icon: Icons.tag,
                            label: 'Document Numbers',
                            iconColor: Colors.teal,
                            isSelected:
                                widget.currentScreen == 'document_numbers',
                            onTap: () => _navigateToScreen(
                              const DocumentNumberManagementScreen(),
                            ),
                          ),
                        if (!_isLoading && _canManageTemplates)
                          _buildNavItem(
                            icon: Icons.description_outlined,
                            label: 'Document Templates',
                            iconColor: Colors.teal,
                            isSelected:
                                widget.currentScreen == 'document_templates',
                            onTap: () => _navigateToScreen(
                              DocumentTemplateManagementScreen(
                                currentUser: widget.currentUser,
                              ),
                            ),
                          ),
                        if (!_isLoading && _canManageNotificationTemplates)
                          _buildNavItem(
                            icon: Icons.notifications_active,
                            label: 'Notification Templates',
                            iconColor: Colors.amber,
                            isSelected:
                                widget.currentScreen ==
                                'notification_templates',
                            onTap: () => _navigateToScreen(
                              NotificationTemplateManagementScreen(
                                currentUser: widget.currentUser,
                              ),
                            ),
                          ),
                        if (!_isLoading && _canViewIntegrationSettings)
                          _buildNavItem(
                            icon: Icons.integration_instructions,
                            label: 'Integration Settings',
                            iconColor: Colors.indigo,
                            isSelected:
                                widget.currentScreen == 'integration_settings',
                            onTap: () => _navigateToScreen(
                              const IntegrationSettingsScreen(),
                            ),
                          ),
                        if (!_isLoading && _canImportClients)
                          _buildNavItem(
                            icon: Icons.upload_file,
                            label: 'Import Clients',
                            iconColor: Colors.cyan,
                            isSelected: widget.currentScreen == 'client_import',
                            onTap: () => _navigateToScreen(
                              ClientImportScreen(
                                currentUser: widget.currentUser,
                              ),
                            ),
                          ),
                        if (!_isLoading && _canCreateUser)
                          _buildNavItem(
                            icon: Icons.person_add,
                            label: 'Add New User',
                            iconColor: Colors.blue,
                            isSelected: widget.currentScreen == 'add_user',
                            onTap: () =>
                                _navigateToScreen(const AddUserScreen()),
                          ),
                        if (!_isLoading && _canViewScheduledReports)
                          _buildNavItem(
                            icon: Icons.schedule,
                            label: 'Scheduled Reports',
                            iconColor: Colors.deepOrange,
                            isSelected:
                                widget.currentScreen == 'scheduled_reports',
                            onTap: () => _navigateToScreen(
                              const ScheduledReportsScreen(),
                            ),
                          ),
                        if (!_isLoading && _canCreateCustomReports)
                          _buildNavItem(
                            icon: Icons.bar_chart,
                            label: 'Custom Reports',
                            iconColor: Colors.green,
                            isSelected:
                                widget.currentScreen == 'custom_reports',
                            onTap: () => _navigateToScreen(
                              const CustomReportBuilderScreen(),
                            ),
                          ),
                        _buildNavItem(
                          icon: Icons.info_outline_rounded,
                          label: 'About',
                          iconColor: AppConstants.primaryColor,
                          isSelected: widget.currentScreen == 'about',
                          onTap: () => _showAboutDialog(),
                        ),
                      ],
                    ),
                  ),

                  const Divider(color: Color(0xFF323232), thickness: 1.5),

                  // Logout Button
                  Padding(
                    padding: const EdgeInsets.all(8.0),
                    child: LogoutButton(isExpanded: _isExpanded),
                  ),

                  // Expand/Collapse Button
                  IconButton(
                    icon: Icon(
                      _isExpanded ? Icons.chevron_left : Icons.chevron_right,
                      color: AppConstants.accentColor,
                    ),
                    onPressed: () {
                      setState(() {
                        _isExpanded = !_isExpanded;
                      });
                    },
                    tooltip: _isExpanded ? 'Collapse' : 'Expand',
                  ),
                ],
              ),
            ),
          ),
        ),

        // Main Content
        Expanded(child: widget.child),
      ],
    );
  }

  Widget _buildUserProfileSection() {
    return GestureDetector(
      onTap: () => _navigateToScreen(const ProfileScreen()),
      child: Container(
        padding: EdgeInsets.all(_isExpanded ? 16 : 12),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              AppConstants.primaryColor.withValues(alpha: 0.2),
              AppConstants.accentColor.withValues(alpha: 0.1),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          border: Border(
            bottom: BorderSide(
              color: Colors.white.withValues(alpha: 51),
              width: 1.5,
            ),
          ),
        ),
        child: _isExpanded
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Company Logo
                  Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.white.withValues(alpha: 51),
                          blurRadius: 20,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                    child: Image.asset(
                      AppConstants.companyLogoPath,
                      height: 50,
                      fit: BoxFit.contain,
                    ),
                  ),
                  const SizedBox(height: 12),
                  // User Avatar
                  Stack(
                    alignment: Alignment.bottomRight,
                    children: [
                      CircleAvatar(
                        radius: 32,
                        backgroundColor: AppConstants.primaryColor,
                        backgroundImage: Helpers.getProfileImageProvider(
                          widget.currentUser?.profilePicture,
                        ),
                        child: widget.currentUser?.profilePicture == null
                            ? const Icon(
                                Icons.person,
                                color: Colors.white,
                                size: 28,
                              )
                            : null,
                      ),
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: AppConstants.primaryColor,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                        child: const Icon(
                          Icons.edit,
                          color: Colors.white,
                          size: 12,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  // User Name
                  Text(
                    widget.currentUser != null
                        ? widget.currentUser!.fullName
                        : 'Welcome',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.5,
                    ),
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 6),
                  // User Role Badge
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppConstants.primaryColor.withValues(alpha: 77),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      widget.currentUser != null && widget.currentUser!.isAdmin
                          ? 'Admin'
                          : 'User',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Tap to view profile',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.7 * 255),
                      fontSize: 10,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ],
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircleAvatar(
                    radius: 24,
                    backgroundColor: AppConstants.primaryColor,
                    backgroundImage: Helpers.getProfileImageProvider(
                      widget.currentUser?.profilePicture,
                    ),
                    child: widget.currentUser?.profilePicture == null
                        ? const Icon(
                            Icons.person,
                            color: Colors.white,
                            size: 20,
                          )
                        : null,
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildNavItem({
    required IconData icon,
    required String label,
    required Color iconColor,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        padding: EdgeInsets.symmetric(
          horizontal: _isExpanded ? 16 : 12,
          vertical: 12,
        ),
        decoration: BoxDecoration(
          color: isSelected
              ? iconColor.withValues(alpha: 0.2)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          border: isSelected
              ? Border.all(color: iconColor.withValues(alpha: 0.5), width: 2)
              : null,
        ),
        child: Row(
          children: [
            Icon(
              icon,
              color: isSelected ? iconColor : iconColor.withValues(alpha: 0.7),
              size: 24,
            ),
            if (_isExpanded) ...[
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    color: isSelected
                        ? Colors.white
                        : Colors.white.withValues(alpha: 0.8),
                    fontSize: 15,
                    fontWeight: isSelected
                        ? FontWeight.w600
                        : FontWeight.normal,
                    letterSpacing: -0.2,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _showAboutDialog() {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.black.withValues(alpha: 204),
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
                        color: Colors.white.withValues(alpha: 51),
                        blurRadius: 20,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                  child: Image.asset(
                    'assets/logo/thecpslogo.png',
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
                  color: Colors.black.withValues(alpha: 77),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 38),
                    width: 1.5,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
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
                        const Icon(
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
                        const Icon(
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
      ),
    );
  }
}

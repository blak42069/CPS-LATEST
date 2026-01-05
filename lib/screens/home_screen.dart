import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kDebugMode, debugPrint;
import 'package:provider/provider.dart';
import '../models/user_model.dart';
import '../services/auth_service.dart';
import '../utils/constants.dart';
import '../utils/helpers.dart';
import '../widgets/app_drawer.dart';
import '../widgets/custom_card.dart';
import '../widgets/loading_indicator.dart';
import '../widgets/johannesburg_clock.dart';
import '../widgets/monthly_calendar.dart';
import '../widgets/enhanced_notification_bell_new.dart';
import '../widgets/navigation_app_bar.dart';
import '../widgets/permission_tooltip.dart';
import '../services/permission_service.dart';
import '../models/permission_model_v2.dart';
import 'improved_create_quote_screen.dart';
import 'modern_login_screen_new.dart';
import 'admin_screen.dart';
import 'profile_screen.dart';
import 'global_search_screen.dart';
import 'clients_screen.dart';
import 'reports_screen.dart';
import 'settings_screen.dart';
import 'items_screen.dart';
import '../pages/conversations_page.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _isLoading = true;
  UserModel? _currentUser;
  bool _hasAdminAccess = false;

  @override
  void initState() {
    super.initState();
    _loadCurrentUser();
  }

  Future<void> _loadCurrentUser() async {
    try {
      final authService = Provider.of<AuthService>(context, listen: false);
      final permissionService = PermissionService();
      final user = await authService.getCurrentUser();

      // If no user is logged in, redirect to login screen
      if (user == null && mounted) {
        setState(() {
          _isLoading = false;
        });
        Navigator.pushReplacement(
          context,
          MaterialPageRoute<Widget>(
            builder: (context) => const ModernLoginScreen(),
          ),
        );
        return;
      }

      // Show UI immediately with user data
      setState(() {
        _currentUser = user;
        _hasAdminAccess = false; // Will update when permissions load
        _isLoading = false;
      });

      // Load permissions in background (non-blocking)
      permissionService.setCurrentUser(user);
      try {
        await permissionService.loadAndCachePermissions();
        // Check admin access after permissions are loaded
        final hasAccess = await permissionService.hasPermission(Permission.accessAdminPanel);
        if (mounted) {
          setState(() {
            _hasAdminAccess = hasAccess;
          });
        }
      } catch (e) {
        // If permission loading fails, check using cached or fallback
        if (mounted) {
          try {
            final hasAccess = await permissionService.hasPermission(Permission.accessAdminPanel);
            if (mounted) {
              setState(() {
                _hasAdminAccess = hasAccess;
              });
            }
          } catch (e2) {
            if (kDebugMode) {
              debugPrint('Error checking admin access: $e2');
            }
          }
        }
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
    }
  }

  void _showLogoutConfirmation() {
    showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          backgroundColor: const Color(0xFF2A2A2A),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: Color(0xFFEB8937), width: 1),
          ),
          title: const Text(
            'Confirm Logout',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
          ),
          content: const Text(
            'Do you really want to log out?',
            style: TextStyle(color: Colors.white),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              style: TextButton.styleFrom(foregroundColor: Colors.white),
              child: const Text('No'),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(context).pop(true);
                _performLogout();
              },
              style: TextButton.styleFrom(
                foregroundColor: Color(0xFFEB8937),
                backgroundColor: Colors.black26,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: const Text('Yes'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _performLogout() async {
    // Get the auth service before setting state
    final authService = Provider.of<AuthService>(context, listen: false);

    setState(() {
      _isLoading = true;
    });

    try {
      await authService.signOut();

      if (mounted) {
        // Go to the modern login screen
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute<Widget>(
            builder: (context) => const ModernLoginScreen(),
          ),
          (route) => false, // This removes all previous routes
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });

        Helpers.showErrorSnackbar(
          context,
          'Error logging out: ${e.toString()}',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(body: LoadingIndicator(message: 'Loading...'));
    }

    final screenWidth = MediaQuery.of(context).size.width;
    final isMediumScreen = screenWidth >= 600 && screenWidth < 900;
    final isLargeScreen = screenWidth >= 900;

    // Determine responsive widths
    final welcomeCardWidth = isLargeScreen || isMediumScreen
        ? 400.0
        : screenWidth * 0.9;

    return Scaffold(
      appBar: NavigationAppBar(
        title: 'CPS Smart Central',
        currentScreen: 'home',
        actions: [
          EnhancedNotificationBellNew(),
          IconButton(
            icon: const Icon(
              Icons.logout_outlined,
              color: Colors.white,
              size: 28,
            ),
            onPressed: _showLogoutConfirmation,
            tooltip: 'Logout',
          ),
        ],
      ),
      drawer: AppDrawer(currentUser: _currentUser, currentScreen: 'home'),
      body: Container(
        decoration: BoxDecoration(
          image: DecorationImage(
            image: AssetImage(AppConstants.coverPath),
            fit: BoxFit.cover,
            colorFilter: ColorFilter.mode(
              Colors.black.withAlpha(150), // Match login screen darkness
              BlendMode.darken,
            ),
          ),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Welcome Card with glassmorphism effect
                _buildWelcomeCard(welcomeCardWidth),

                const SizedBox(height: 24),

                // Main Actions - Center the grid with responsive width
                _buildMainActions(screenWidth),

                const SizedBox(height: 24),

                // Clock and Calendar Row
                _buildClockAndCalendar(screenWidth),

                const SizedBox(height: 24),

                // Company Info with glassmorphism effect
                _buildCompanyInfo(screenWidth),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildWelcomeCard(double width) {
    return Center(
      child: GestureDetector(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute<Widget>(
              builder: (context) => const ProfileScreen(),
            ),
          );
        },
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
            child: Container(
              width: width,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.15 * 255),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.2 * 255),
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.1 * 255),
                    blurRadius: 10,
                    spreadRadius: 1,
                  ),
                ],
              ),
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircleAvatar(
                    backgroundColor: AppConstants.primaryColor,
                    radius: 40,
                    backgroundImage: Helpers.getProfileImageProvider(
                      _currentUser?.profilePicture,
                    ),
                    child: _currentUser?.profilePicture == null
                        ? const Icon(
                            Icons.person,
                            color: Colors.white,
                            size: 40,
                          )
                        : null,
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Welcome',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  Text(
                    _currentUser?.fullName ?? 'User',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.8 * 255),
                      fontSize: 18,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMainActions(double screenWidth) {
    // Calculate responsive width - account for padding (24.0 on each side = 48.0 total)
    final availableWidth = screenWidth - 48.0; // Subtract padding
    final width = screenWidth > 900
        ? 800.0
        : (availableWidth * 0.95).clamp(0.0, availableWidth);

    // Determine grid columns based on available width
    int crossAxisCount = 2; // Default for medium screens
    double aspectRatio = 1.2; // Default aspect ratio

    if (screenWidth < 600) {
      crossAxisCount = 1; // Single column for small screens
      aspectRatio = 1.5; // More rectangular on small screens
    }

    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: width),
        child: GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: crossAxisCount,
          crossAxisSpacing: 20,
          mainAxisSpacing: 20,
          childAspectRatio: aspectRatio, // Responsive aspect ratio
          children: [
            // Create Quote
            PermissionTooltip(
              userId: _currentUser?.id,
              requiredPermission: Permission.createQuote,
              child: CustomCard(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute<Widget>(
                      builder: (context) => const ImprovedCreateQuoteScreen(),
                    ),
                  );
                },
                color: AppConstants.redBrownColor,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.add_circle_outline,
                      size: 48,
                      color: Colors.white,
                    ),
                    const SizedBox(height: 16),
                    Flexible(
                      child: Text(
                        'Create Quote',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Admin Panel (if has permission)
            if (_hasAdminAccess)
              PermissionTooltip(
                userId: _currentUser?.id,
                requiredPermission: Permission.accessAdminPanel,
                child: CustomCard(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute<Widget>(
                        builder: (context) => const AdminScreen(),
                      ),
                    );
                  },
                  color: AppConstants.orangeColor,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.admin_panel_settings,
                        size: 48,
                        color: Colors.white,
                      ),
                      const SizedBox(height: 16),
                      Flexible(
                        child: Text(
                          'Admin Panel',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

            // Global Search
            PermissionTooltip(
              userId: _currentUser?.id,
              requiredPermission: Permission.viewAllQuotes, // General permission for search
              customMessage: 'Search across quotes, clients, and items in the system.',
              child: CustomCard(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute<Widget>(
                      builder: (context) => const GlobalSearchScreen(),
                    ),
                  );
                },
                color: AppConstants.accentColor,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.search_rounded,
                      size: 48,
                      color: Colors.white,
                    ),
                    const SizedBox(height: 16),
                    Flexible(
                      child: Text(
                        'Global Search',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Clients
            PermissionTooltip(
              userId: _currentUser?.id,
              requiredPermission: Permission.viewClient,
              child: CustomCard(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute<Widget>(
                      builder: (context) => const ClientsScreen(),
                    ),
                  );
                },
                color: AppConstants.redBrownColor,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.business_rounded,
                      size: 48,
                      color: Colors.white,
                    ),
                    const SizedBox(height: 16),
                    Flexible(
                      child: Text(
                        'Clients',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Items
            PermissionTooltip(
              userId: _currentUser?.id,
              requiredPermission: Permission.viewItem,
              child: CustomCard(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute<Widget>(
                      builder: (context) => const ItemsScreen(),
                    ),
                  );
                },
                color: AppConstants.primaryColor,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.inventory_2_rounded,
                      size: 48,
                      color: Colors.white,
                    ),
                    const SizedBox(height: 16),
                    Flexible(
                      child: Text(
                        'Items',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Reports & Analytics
            PermissionTooltip(
              userId: _currentUser?.id,
              requiredPermission: Permission.viewSalesReports,
              child: CustomCard(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute<Widget>(
                      builder: (context) => const ReportsScreen(),
                    ),
                  );
                },
                color: AppConstants.greenColor,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.analytics_rounded,
                      size: 48,
                      color: Colors.white,
                    ),
                    const SizedBox(height: 16),
                    Flexible(
                      child: Text(
                        'Reports & Analytics',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Chat
            PermissionTooltip(
              userId: _currentUser?.id,
              requiredPermission: Permission.viewQuote, // Use a general permission for chat
              customMessage: 'Chat with other users. Send messages and stay connected.',
              child: CustomCard(
                onTap: () {
                  Navigator.push(
                    context,
                    ConversationsPage.route(),
                  );
                },
                color: AppConstants.accentColor,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.chat_bubble_rounded,
                      size: 48,
                      color: Colors.white,
                    ),
                    const SizedBox(height: 16),
                    Flexible(
                      child: Text(
                        'Chat',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Profile
            PermissionTooltip(
              userId: _currentUser?.id,
              requiredPermission: Permission.viewUser, // Use viewUser for profile
              customMessage: 'View and edit your profile information and preferences.',
              child: CustomCard(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute<Widget>(
                      builder: (context) => const ProfileScreen(),
                    ),
                  );
                },
                color: AppConstants.primaryColor,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.person_rounded,
                      size: 48,
                      color: Colors.white,
                    ),
                    const SizedBox(height: 16),
                    Flexible(
                      child: Text(
                        'Profile',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Settings
            PermissionTooltip(
              userId: _currentUser?.id,
              requiredPermission: Permission.viewSystemSettings,
              child: CustomCard(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute<Widget>(
                      builder: (context) =>
                          SettingsScreen(currentUser: _currentUser),
                    ),
                  );
                },
                color: AppConstants.accentColor,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.settings_rounded,
                      size: 48,
                      color: Colors.white,
                    ),
                    const SizedBox(height: 16),
                    Flexible(
                      child: Text(
                        'Settings',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildClockAndCalendar(double screenWidth) {
    // Calculate responsive width - account for padding (24.0 on each side = 48.0 total)
    final availableWidth = screenWidth - 48.0; // Subtract padding
    final width = screenWidth > 900
        ? 800.0
        : (availableWidth * 0.95).clamp(0.0, availableWidth);

    // Determine aspect ratio based on screen size
    double aspectRatio =
        0.9; // Default aspect ratio - increased to give calendar more space

    if (screenWidth < 600) {
      aspectRatio =
          1.1; // More rectangular on small screens - increased to show full calendar
    }

    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: width),
        child: screenWidth < 600
            // For small screens, stack the clock and calendar vertically
            ? GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 1,
                crossAxisSpacing: 20,
                mainAxisSpacing: 20,
                childAspectRatio: aspectRatio,
                children: [
                  // Johannesburg Clock
                  CustomCard(
                    color: AppConstants.redBrownColor,
                    child: JohannesburgClock(
                      fontSize: 28,
                      showBackground: false,
                    ),
                  ),
                  // Monthly Calendar
                  CustomCard(
                    color: AppConstants.darkOrangeColor,
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        return MonthlyCalendar(
                          isInteractive: true,
                          showBackground: false,
                          width:
                              constraints.maxWidth -
                              40, // Subtract padding (20 on each side)
                        );
                      },
                    ),
                  ),
                ],
              )
            // For larger screens, show side by side
            : GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 2,
                crossAxisSpacing: 20,
                mainAxisSpacing: 20,
                childAspectRatio: aspectRatio,
                children: [
                  // Johannesburg Clock
                  CustomCard(
                    color: AppConstants.redBrownColor,
                    child: JohannesburgClock(
                      fontSize: 32,
                      showBackground: false,
                    ),
                  ),
                  // Monthly Calendar
                  CustomCard(
                    color: AppConstants.darkOrangeColor,
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        return MonthlyCalendar(
                          isInteractive: true,
                          showBackground: false,
                          width:
                              constraints.maxWidth -
                              40, // Subtract padding (20 on each side)
                        );
                      },
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildCompanyInfo(double screenWidth) {
    // Calculate responsive width - account for padding (24.0 on each side = 48.0 total)
    final availableWidth = screenWidth - 48.0; // Subtract padding
    final width = screenWidth > 900
        ? 800.0
        : (availableWidth * 0.95).clamp(0.0, availableWidth);

    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: width),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.15 * 255),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.2 * 255),
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.1 * 255),
                    blurRadius: 10,
                    spreadRadius: 1,
                  ),
                ],
              ),
              padding: const EdgeInsets.all(20),
              child: screenWidth < 600
                  // Vertical layout for small screens
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Image.asset(
                          AppConstants.companyLogoPath,
                          height: 70,
                          width: 120,
                          fit: BoxFit.contain,
                        ),
                        const SizedBox(height: 16),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Text(
                              AppConstants.companyName,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                                fontSize: 16,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            Text(
                              'Address: ${AppConstants.companyAddress}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            Text(
                              'Tel: ${AppConstants.companyPhone}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            Text(
                              AppConstants.companyWebsite,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ],
                    )
                  // Horizontal layout for larger screens
                  : Row(
                      children: [
                        Image.asset(
                          AppConstants.companyLogoPath,
                          height: 70,
                          width: 120,
                          fit: BoxFit.contain,
                        ),
                        const SizedBox(width: 20),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                AppConstants.companyName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                  fontSize: 16,
                                ),
                              ),
                              Text(
                                'Address: ${AppConstants.companyAddress}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                ),
                              ),
                              Text(
                                'Tel: ${AppConstants.companyPhone}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                ),
                              ),
                              Text(
                                AppConstants.companyWebsite,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/user_model.dart';
import '../services/auth_service.dart';
import '../utils/constants.dart';
import '../screens/improved_create_quote_screen.dart';
import '../screens/admin_screen.dart';
import '../screens/global_search_screen.dart';
import '../screens/clients_screen.dart';
import '../screens/reports_screen.dart';
import '../screens/profile_screen.dart';
import '../screens/home_screen.dart';
import '../widgets/offline_status_indicator.dart';
import '../widgets/chat_icon_button.dart';

class NavigationAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final List<Widget>? actions;
  final PreferredSizeWidget? bottom;
  final bool automaticallyImplyLeading;
  final Color? backgroundColor;
  final double? elevation;
  final String currentScreen;

  const NavigationAppBar({
    super.key,
    required this.title,
    this.actions,
    this.bottom,
    this.automaticallyImplyLeading = true,
    this.backgroundColor,
    this.elevation,
    this.currentScreen = 'home',
  });

  @override
  Size get preferredSize =>
      Size.fromHeight(kToolbarHeight + (bottom?.preferredSize.height ?? 0.0));

  @override
  Widget build(BuildContext context) {
    return Consumer<AuthService>(
      builder: (context, authService, _) {
        return FutureBuilder<UserModel?>(
          future: authService.getCurrentUser(),
          builder: (context, snapshot) {
            final currentUser = snapshot.data;
            final isAdmin = currentUser?.isAdmin ?? false;

            return PreferredSize(
              preferredSize: preferredSize,
              child: Container(
                color: backgroundColor ?? AppConstants.primaryColor,
                child: SafeArea(
                  child: Column(
                    children: [
                      SizedBox(
                        height: kToolbarHeight,
                        child: Stack(
                          children: [
                            // Left side: Drawer button and title
                            Row(
                              children: [
                                // Leading: Drawer button (if enabled)
                                if (automaticallyImplyLeading)
                                  Builder(
                                    builder: (context) => IconButton(
                                      icon: const Icon(
                                        Icons.menu,
                                        color: Colors.white,
                                      ),
                                      onPressed: () {
                                        Scaffold.of(context).openDrawer();
                                      },
                                    ),
                                  ),
                                // Title next to drawer button
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8.0,
                                  ),
                                  child: Text(
                                    title,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white,
                                      fontSize: 20,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                            // Center: Navigation icons (only show if not on home screen)
                            if (currentScreen != 'home')
                              Center(
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    // Home button (only on non-home screens)
                                    Tooltip(
                                      message: 'Home',
                                      child: IconButton(
                                        icon: const Icon(
                                          Icons.home,
                                          color: Colors.white,
                                        ),
                                        onPressed: () {
                                          Navigator.pushReplacement(
                                            context,
                                            MaterialPageRoute<void>(
                                              builder: (context) =>
                                                  const HomeScreen(),
                                            ),
                                          );
                                        },
                                      ),
                                    ),
                                    // Create Quote
                                    Tooltip(
                                      message: 'Create Quote',
                                      child: IconButton(
                                        icon: const Icon(
                                          Icons.add_circle_outline,
                                          color: Colors.white,
                                        ),
                                        onPressed: () {
                                          Navigator.push<void>(
                                            context,
                                            MaterialPageRoute<void>(
                                              builder: (context) =>
                                                  const ImprovedCreateQuoteScreen(),
                                            ),
                                          );
                                        },
                                      ),
                                    ),
                                    // Admin Panel (only if admin)
                                    if (isAdmin)
                                      Tooltip(
                                        message: 'Admin Panel',
                                        child: IconButton(
                                          icon: const Icon(
                                            Icons.admin_panel_settings,
                                            color: Colors.white,
                                          ),
                                          onPressed: () {
                                            Navigator.push<void>(
                                              context,
                                              MaterialPageRoute<void>(
                                                builder: (context) =>
                                                    const AdminScreen(),
                                              ),
                                            );
                                          },
                                        ),
                                      ),
                                    // Global Search
                                    Tooltip(
                                      message: 'Global Search',
                                      child: IconButton(
                                        icon: const Icon(
                                          Icons.search_rounded,
                                          color: Colors.white,
                                        ),
                                        onPressed: () {
                                          Navigator.push<void>(
                                            context,
                                            MaterialPageRoute<void>(
                                              builder: (context) =>
                                                  const GlobalSearchScreen(),
                                            ),
                                          );
                                        },
                                      ),
                                    ),
                                    // Clients
                                    Tooltip(
                                      message: 'Clients',
                                      child: IconButton(
                                        icon: const Icon(
                                          Icons.business_rounded,
                                          color: Colors.white,
                                        ),
                                        onPressed: () {
                                          Navigator.push<void>(
                                            context,
                                            MaterialPageRoute<void>(
                                              builder: (context) =>
                                                  const ClientsScreen(),
                                            ),
                                          );
                                        },
                                      ),
                                    ),
                                    // Reports & Analytics
                                    Tooltip(
                                      message: 'Reports & Analytics',
                                      child: IconButton(
                                        icon: const Icon(
                                          Icons.analytics_rounded,
                                          color: Colors.white,
                                        ),
                                        onPressed: () {
                                          Navigator.push<void>(
                                            context,
                                            MaterialPageRoute<void>(
                                              builder: (context) =>
                                                  const ReportsScreen(),
                                            ),
                                          );
                                        },
                                      ),
                                    ),
                                    // Profile
                                    Tooltip(
                                      message: 'Profile',
                                      child: IconButton(
                                        icon: const Icon(
                                          Icons.person_rounded,
                                          color: Colors.white,
                                        ),
                                        onPressed: () {
                                          Navigator.push<void>(
                                            context,
                                            MaterialPageRoute<void>(
                                              builder: (context) =>
                                                  const ProfileScreen(),
                                            ),
                                          );
                                        },
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            // Right side: Actions only
                            Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                // Offline status indicator
                                const Padding(
                                  padding: EdgeInsets.only(right: 8.0),
                                  child: OfflineStatusIndicator(),
                                ),
                                // Chat icon (M3)
                                const ChatIconButton(),
                                // Existing actions on the right
                                if (actions != null) ...actions!,
                              ],
                            ),
                          ],
                        ),
                      ),
                      // Bottom widget if provided
                      if (bottom != null) bottom!,
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

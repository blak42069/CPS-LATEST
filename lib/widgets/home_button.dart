import 'package:flutter/material.dart';
import '../screens/home_screen.dart';
import '../utils/constants.dart';

/// A reusable Home button widget that navigates to the Home screen
class HomeButton extends StatelessWidget {
  const HomeButton({super.key});

  @override
  Widget build(BuildContext context) {
    // Use LayoutBuilder to get the actual AppBar height from the context
    return LayoutBuilder(
      builder: (context, constraints) {
        // Get safe area
        final mediaQuery = MediaQuery.of(context);
        final safeAreaTop = mediaQuery.padding.top;

        // Standard AppBar height
        const appBarHeight = kToolbarHeight; // 56.0

        // Try to detect TabBar by checking if we're on a screen that typically has one
        // Since route names might not be set, we'll use a simpler approach:
        // Check the current route's settings or use a default
        double tabBarHeight = 0;
        final route = ModalRoute.of(context);
        if (route != null) {
          final routeName = route.settings.name ?? '';
          // Screens with TabBar
          if (routeName.contains('admin') ||
              routeName.contains('reports') ||
              routeName.contains('preferences')) {
            tabBarHeight = 48.0;
          }
        }

        // Calculate position: SafeArea top + AppBar height + TabBar height (if any) + small spacing
        const spacing = 4.0;
        final topPosition = safeAreaTop + appBarHeight + tabBarHeight + spacing;

        return Positioned(
          left: 16,
          top: topPosition,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () {
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute<void>(
                    builder: (context) => const HomeScreen(),
                  ),
                );
              },
              borderRadius: BorderRadius.circular(8),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: AppConstants.primaryColor.withValues(alpha: 0.9),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.3),
                    width: 1,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.3),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.home, color: Colors.white, size: 20),
                    SizedBox(width: 8),
                    Text(
                      'Home',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

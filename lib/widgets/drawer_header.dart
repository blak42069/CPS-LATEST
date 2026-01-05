import 'package:flutter/material.dart';
import '../models/user_model.dart';
import '../utils/constants.dart';
import '../utils/helpers.dart';
import '../screens/profile_screen.dart';

/// A reusable header for the app drawer
class AppDrawerHeader extends StatelessWidget {
  final UserModel? currentUser;

  const AppDrawerHeader({super.key, required this.currentUser});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        Navigator.pop(context);
        Navigator.push(
          context,
          MaterialPageRoute<void>(builder: (context) => const ProfileScreen()),
        );
      },
      child: Container(
        margin: const EdgeInsets.fromLTRB(
          16,
          16,
          16,
          8,
        ), // Reduced bottom margin
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          color: Colors.black.withValues(
            alpha: 153,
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
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              // Company logo with glow effect like login screen
              Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.white.withValues(alpha: 51), // 0.2 opacity
                      blurRadius: 20,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                child: Image.asset(
                  AppConstants
                      .companyLogoPath, // Using the same path as login screen
                  height: 70, // Slightly reduced from 80
                  fit: BoxFit.contain,
                ),
              ),
              const SizedBox(height: 12), // Reduced from 16
              // User avatar centered with larger size
              Stack(
                alignment: Alignment.bottomRight,
                children: [
                  CircleAvatar(
                    radius: 36, // Reduced from 40
                    backgroundColor: AppConstants.primaryColor,
                    backgroundImage: Helpers.getProfileImageProvider(
                      currentUser?.profilePicture,
                    ),
                    child: currentUser?.profilePicture == null
                        ? const Icon(
                            Icons.person,
                            color: Colors.white,
                            size: 32, // Reduced from 36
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
                      size: 14,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10), // Reduced from 12
              // User name with larger font
              Text(
                currentUser != null ? currentUser!.fullName : 'Welcome',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18, // Reduced from 20
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.5,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6), // Reduced from 8
              // User role badge with improved styling
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: AppConstants.primaryColor.withValues(
                    alpha: 77,
                  ), // Semi-transparent
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 40),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Text(
                  currentUser != null && currentUser!.isAdmin
                      ? 'Admin'
                      : 'User',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(height: 6), // Reduced from 8
              // View Profile text
              Text(
                'Tap to view profile',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.7 * 255),
                  fontSize: 12,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

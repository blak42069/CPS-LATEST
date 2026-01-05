import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/user_model.dart';
import '../services/auth_service.dart';
import '../services/file_picker_service.dart';
import '../services/profile_picture_upload_service.dart';
import '../utils/constants.dart';
import '../utils/helpers.dart';
import '../utils/logger.dart';
import '../widgets/app_drawer.dart';
import '../widgets/custom_button.dart';
import '../widgets/custom_card.dart';
import '../widgets/loading_indicator.dart';
import '../widgets/navigation_app_bar.dart';
import 'modern_login_screen_new.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _isLoading = true;

  UserModel? _currentUser;
  final _logger = Logger.getLogger('ProfileScreen');

  @override
  void initState() {
    super.initState();
    _loadCurrentUser();
  }

  Future<void> _loadCurrentUser() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final authService = Provider.of<AuthService>(context, listen: false);
      final user = await authService.getCurrentUser();

      setState(() {
        _currentUser = user;
        _isLoading = false;
      });

      // If no user is logged in, redirect to login screen
      if (user == null && mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute<void>(
            builder: (context) => const ModernLoginScreen(),
          ),
        );
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
      });

      if (mounted) {
        Helpers.showErrorSnackbar(
          context,
          'Error loading user: ${e.toString()}',
        );
      }
    }
  }

  Future<void> _uploadProfilePicture() async {
    try {
      setState(() {
        _isLoading = true;
      });

      if (_currentUser == null) {
        setState(() {
          _isLoading = false;
        });
        return;
      }

      // Get authService before async operations to avoid BuildContext issues
      final authService = Provider.of<AuthService>(context, listen: false);

      // Pick image using FilePickerService
      final pickedImage = await FilePickerService.pickImage(
        maxWidth: 800,
        maxHeight: 800,
        imageQuality: 85,
      );

      if (pickedImage == null) {
        setState(() {
          _isLoading = false;
        });
        return;
      }

      // Extract old storage path from current profile picture URL if it exists
      String? oldStoragePath;
      if (_currentUser!.profilePicture != null &&
          _currentUser!.profilePicture!.isNotEmpty) {
        oldStoragePath = ProfilePictureUploadService.extractStoragePathFromUrl(
          _currentUser!.profilePicture!,
        );
      }

      // Upload to Supabase Storage
      final imageUrl = await ProfilePictureUploadService.uploadProfilePicture(
        pickedImage,
        _currentUser!.id,
        oldStoragePath: oldStoragePath,
      );

      // Update user profile with the image URL

      // Update user in database
      await authService.updateUserProfile(_currentUser!.id, {
        'profile_picture': imageUrl,
      });

      // Update local user object
      if (mounted) {
        setState(() {
          _currentUser = _currentUser!.copyWith(profilePicture: imageUrl);
          _isLoading = false;
        });
      }

      if (mounted) {
        Helpers.showSuccessSnackbar(
          context,
          'Profile picture updated successfully',
        );
      }
    } catch (e) {
      _logger.e('Error uploading profile picture: $e');

      setState(() {
        _isLoading = false;
      });

      if (mounted) {
        Helpers.showErrorSnackbar(
          context,
          'Error uploading profile picture: ${e.toString()}',
        );
      }
    }
  }

  Future<void> _logout() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final authService = Provider.of<AuthService>(context, listen: false);
      await authService.signOut();

      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute<void>(
            builder: (context) => const ModernLoginScreen(),
          ),
        );
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
      });

      if (mounted) {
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
      return Scaffold(
        appBar: NavigationAppBar(title: 'Profile', currentScreen: 'profile'),
        body: const LoadingIndicator(message: 'Loading profile...'),
      );
    }

    if (_currentUser == null) {
      return Scaffold(
        appBar: NavigationAppBar(title: 'Profile', currentScreen: 'profile'),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text(
                'You are not logged in',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              CustomButton(
                text: 'Go to Login',
                onPressed: () {
                  Navigator.pushReplacement(
                    context,
                    MaterialPageRoute<void>(
                      builder: (context) => const ModernLoginScreen(),
                    ),
                  );
                },
                isFullWidth: false,
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: NavigationAppBar(title: 'Profile', currentScreen: 'profile'),
      drawer: AppDrawer(currentUser: _currentUser, currentScreen: 'profile'),
      body: Stack(
        children: [
          SizedBox.expand(
            child: Container(
              decoration: BoxDecoration(
                image: DecorationImage(
                  image: AssetImage(AppConstants.coverPath),
                  fit: BoxFit.cover,
                  colorFilter: ColorFilter.mode(
                    Colors.black.withValues(
                      alpha: 150,
                    ), // Match login screen darkness
                    BlendMode.darken,
                  ),
                ),
              ),
            ),
          ),
          SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 60, 16, 16),
            child: Center(
              child: Container(
                constraints: const BoxConstraints(
                  maxWidth: 500,
                ), // Limit width to be similar to login card
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Profile Header
                    CustomCard(
                      useGlassmorphism: true,
                      child: Column(
                        children: [
                          Stack(
                            alignment: Alignment.bottomRight,
                            children: [
                              CircleAvatar(
                                radius: 50,
                                backgroundColor: AppConstants.primaryColor,
                                backgroundImage:
                                    Helpers.getProfileImageProvider(
                                      _currentUser!.profilePicture,
                                    ),
                                child: _currentUser!.profilePicture == null
                                    ? const Icon(
                                        Icons.person,
                                        size: 50,
                                        color: Colors.white,
                                      )
                                    : null,
                              ),
                              GestureDetector(
                                onTap: _uploadProfilePicture,
                                child: Container(
                                  padding: const EdgeInsets.all(4),
                                  decoration: BoxDecoration(
                                    color: AppConstants.primaryColor,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: Colors.white,
                                      width: 2,
                                    ),
                                  ),
                                  child: const Icon(
                                    Icons.camera_alt,
                                    color: Colors.white,
                                    size: 20,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Text(
                            _currentUser!.fullName,
                            style: const TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          Text(
                            _currentUser!.isAdmin
                                ? 'Administrator'
                                : 'Standard User',
                            style: TextStyle(
                              color: _currentUser!.isAdmin
                                  ? AppConstants.primaryColor
                                  : Colors.grey.shade600,
                              fontSize: 16,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // User Details
                    CustomCard(
                      useGlassmorphism: true,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'User Details',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 16),
                          _buildDetailRow(
                            'First Name',
                            _currentUser!.firstName,
                          ),
                          Divider(
                            color: Colors.white.withValues(alpha: 77),
                          ), // 0.3 * 255 = ~77
                          _buildDetailRow('Last Name', _currentUser!.lastName),
                          Divider(color: Colors.white.withValues(alpha: 77)),
                          _buildDetailRow(
                            'Email',
                            _currentUser!.email?.trim().isNotEmpty == true
                                ? _currentUser!.email!.trim()
                                : 'Not set',
                          ),
                          Divider(color: Colors.white.withValues(alpha: 77)),
                          _buildDetailRow('PIN', '••••'),
                          Divider(color: Colors.white.withValues(alpha: 77)),
                          _buildDetailRow(
                            'Phone',
                            _currentUser!.phone ?? 'Not set',
                            onEdit: () => _showEditPhoneDialog(),
                          ),
                          if (_currentUser!.isAdmin) ...[
                            Divider(color: Colors.white.withValues(alpha: 77)),
                            _buildDetailRow('Role', 'Administrator'),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Company Information
                    CustomCard(
                      useGlassmorphism: true,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Company Information',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 16),
                          _buildDetailRow('Company', AppConstants.companyName),
                          Divider(color: Colors.white.withValues(alpha: 77)),
                          _buildDetailRow(
                            'Address',
                            AppConstants.companyAddress,
                          ),
                          Divider(color: Colors.white.withValues(alpha: 77)),
                          _buildDetailRow('Tel', AppConstants.companyPhone),
                          Divider(color: Colors.white.withValues(alpha: 77)),
                          _buildDetailRow(
                            'Website',
                            AppConstants.companyWebsite,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Logout Button
                    CustomButton(
                      text: 'Logout',
                      onPressed: _logout,
                      type: ButtonType.error,
                      icon: Icons.logout,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String value, {VoidCallback? onEdit}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 179), // 0.7 * 255 = ~179
            ),
          ),
          Row(
            children: [
              Text(
                value,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              if (onEdit != null) ...[
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: onEdit,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: AppConstants.primaryColor.withValues(
                        alpha: 51,
                      ), // 0.2 * 255 = ~51
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.edit,
                      color: Colors.white,
                      size: 16,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _showEditPhoneDialog() async {
    final TextEditingController phoneController = TextEditingController(
      text: _currentUser?.phone ?? '',
    );

    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Edit Phone Number'),
        content: TextField(
          controller: phoneController,
          decoration: const InputDecoration(
            labelText: 'Phone Number',
            hintText: 'Enter your contact number',
          ),
          keyboardType: TextInputType.phone,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              await _updatePhoneNumber(phoneController.text.trim());
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );

    phoneController.dispose();
  }

  Future<void> _updatePhoneNumber(String phoneNumber) async {
    if (_currentUser == null) return;

    setState(() {
      _isLoading = true;
    });

    try {
      final authService = Provider.of<AuthService>(context, listen: false);

      // Update user in database
      await authService.updateUserProfile(_currentUser!.id, {
        'phone': phoneNumber,
      });

      // Update local user object
      setState(() {
        _currentUser = _currentUser!.copyWith(phone: phoneNumber);
        _isLoading = false;
      });

      if (mounted) {
        Helpers.showSuccessSnackbar(
          context,
          'Phone number updated successfully',
        );
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
      });

      if (mounted) {
        Helpers.showErrorSnackbar(
          context,
          'Error updating phone number: ${e.toString()}',
        );
      }
    }
  }
}

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/user_model.dart';
import '../models/custom_role_model.dart';
import '../services/auth_service.dart';
import '../services/custom_role_service.dart';
import '../services/permission_service.dart';
import '../models/permission_model_v2.dart';
import '../utils/constants.dart';
import '../utils/helpers.dart';
import '../widgets/custom_button.dart';
import '../widgets/custom_text_field.dart';
import '../widgets/loading_indicator.dart';
import '../widgets/navigation_back_button.dart';

class EditUserScreen extends StatefulWidget {
  final UserModel user;
  final void Function(UserModel) onUserUpdated;

  const EditUserScreen({
    super.key,
    required this.user,
    required this.onUserUpdated,
  });

  @override
  State<EditUserScreen> createState() => _EditUserScreenState();
}

class _EditUserScreenState extends State<EditUserScreen> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _firstNameController;
  late TextEditingController _lastNameController;
  late TextEditingController _emailController;
  late TextEditingController _contactNumberController;

  bool _isAdmin = false;
  bool _isActive = true;
  bool _isLoading = false;
  String? _errorMessage;

  // Role assignment
  final CustomRoleService _roleService = CustomRoleService();
  final PermissionService _permissionService = PermissionService();
  List<CustomRoleModel> _availableRoles = [];
  String? _selectedRoleId;
  bool _canChangeRole = false;

  @override
  void initState() {
    super.initState();
    _firstNameController = TextEditingController(text: widget.user.firstName);
    _lastNameController = TextEditingController(text: widget.user.lastName);
    _emailController = TextEditingController(text: widget.user.email ?? '');
    _contactNumberController = TextEditingController(
      text: widget.user.contactNumber ?? '',
    );
    _isAdmin = widget.user.isAdmin;
    _isActive = widget.user.isActive;
    _loadRolesAndPermissions();
  }

  Future<void> _loadRolesAndPermissions() async {
    try {
      // Check if user has permission to change roles
      final canChange = await _permissionService.hasPermission(
        Permission.changeUserRole,
      );

      // Load available roles
      final roles = await _roleService.getActiveRoles();

      // Get user's current role
      final userRoles = await _roleService.getUserRoles(widget.user.id);

      if (mounted) {
        setState(() {
          _canChangeRole = canChange;
          _availableRoles = roles;
          _selectedRoleId = userRoles.isNotEmpty ? userRoles.first.id : null;
        });
      }
    } catch (e) {
      debugPrint('Error loading roles: $e');
    }
  }

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _emailController.dispose();
    _contactNumberController.dispose();
    super.dispose();
  }

  Future<void> _saveUser() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final authService = Provider.of<AuthService>(context, listen: false);
      final currentUser = await authService.getCurrentUser();

      // Prepare user data
      final userData = {
        'first_name': _firstNameController.text.trim(),
        'last_name': _lastNameController.text.trim(),
        'email': _emailController.text.trim().isEmpty
            ? null
            : _emailController.text.trim(),
        'contact_number': _contactNumberController.text.trim().isEmpty
            ? null
            : _contactNumberController.text.trim(),
        'is_admin': _isAdmin,
        'is_active': _isActive,
      };

      // Update user in database
      await authService.updateUserProfile(widget.user.id, userData);

      // Update role assignment if changed and user has permission
      if (_canChangeRole && _selectedRoleId != null && currentUser != null) {
        // Get current roles
        final currentRoles = await _roleService.getUserRoles(widget.user.id);
        final currentRoleId = currentRoles.isNotEmpty
            ? currentRoles.first.id
            : null;

        // Only update if role changed
        if (currentRoleId != _selectedRoleId) {
          // Remove old role assignment
          if (currentRoleId != null) {
            await _roleService.removeRoleFromUser(
              widget.user.id,
              currentRoleId,
            );
          }

          // Add new role assignment
          await _roleService.assignRoleToUser(
            widget.user.id,
            _selectedRoleId!,
            currentUser.id,
          );
        }
      }

      // Create updated user model
      final updatedUser = widget.user.copyWith(
        firstName: _firstNameController.text.trim(),
        lastName: _lastNameController.text.trim(),
        email: _emailController.text.trim().isEmpty
            ? null
            : _emailController.text.trim(),
        contactNumber: _contactNumberController.text.trim().isEmpty
            ? null
            : _contactNumberController.text.trim(),
        isAdmin: _isAdmin,
        isActive: _isActive,
      );

      // Call the callback with the updated user
      widget.onUserUpdated(updatedUser);

      if (mounted) {
        Helpers.showSuccessSnackbar(context, 'User updated successfully');
        Navigator.pop(context);
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Error updating user: ${e.toString()}';
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Edit ${widget.user.fullName}'),
        backgroundColor: const Color(0xFFEF6C00), // Orange color
      ),
      body: Stack(
        children: [
          // Background image - ignore pointer events to prevent mouse tracking issues
          IgnorePointer(
            child: SizedBox.expand(
              child: Container(
                decoration: BoxDecoration(
                  image: DecorationImage(
                    image: AssetImage(AppConstants.coverPath),
                    fit: BoxFit.cover,
                    colorFilter: ColorFilter.mode(
                      Colors.black.withValues(alpha: 0.7 * 255),
                      BlendMode.darken,
                    ),
                  ),
                ),
              ),
            ),
          ),
          // Content layer
          _isLoading
              ? const LoadingIndicator(message: 'Updating user...')
              : SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16.0, 60, 16.0, 16.0),
                  child: Center(
                    child: Container(
                      constraints: const BoxConstraints(maxWidth: 600),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // User avatar
                            Center(
                              child: CircleAvatar(
                                radius: 50,
                                backgroundColor: AppConstants.primaryColor,
                                backgroundImage: Helpers.getProfileImageProvider(
                                  widget.user.profilePicture,
                                ),
                                child: widget.user.profilePicture == null
                                    ? const Icon(
                                        Icons.person,
                                        size: 50,
                                        color: Colors.white,
                                      )
                                    : null,
                              ),
                            ),

                            const SizedBox(height: 24),

                            // First Name
                            CustomTextField(
                              label: 'First Name',
                              hint: 'Enter first name',
                              controller: _firstNameController,
                              validator: (value) {
                                if (value == null || value.isEmpty) {
                                  return 'Please enter a first name';
                                }
                                return null;
                              },
                            ),

                            const SizedBox(height: 16),

                            // Last Name
                            CustomTextField(
                              label: 'Last Name',
                              hint: 'Enter last name',
                              controller: _lastNameController,
                              validator: (value) {
                                if (value == null || value.isEmpty) {
                                  return 'Please enter a last name';
                                }
                                return null;
                              },
                            ),

                            const SizedBox(height: 16),

                            // Email
                            CustomTextField(
                              label: 'Email',
                              hint: 'Enter email address',
                              controller: _emailController,
                              keyboardType: TextInputType.emailAddress,
                              validator: (value) {
                                if (value != null &&
                                    value.isNotEmpty &&
                                    !Helpers.isValidEmail(value)) {
                                  return 'Please enter a valid email address';
                                }
                                return null;
                              },
                            ),

                            const SizedBox(height: 16),

                            // Contact Number (Mobile)
                            CustomTextField(
                              label: 'Contact Number (Mobile)',
                              hint: 'Enter mobile/contact number (used in quotes)',
                              controller: _contactNumberController,
                              keyboardType: TextInputType.phone,
                            ),

                            const SizedBox(height: 24),

                            // Role Selection
                            if (_canChangeRole && _availableRoles.isNotEmpty)
                              Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.3),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: AppConstants.accentColor.withValues(
                                      alpha: 0.3,
                                    ),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Icon(
                                          Icons.admin_panel_settings_rounded,
                                          color: AppConstants.accentColor,
                                          size: 20,
                                        ),
                                        const SizedBox(width: 8),
                                        const Text(
                                          'User Role',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 16,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 12),
                                    DropdownButtonFormField<String>(
                                      initialValue: _selectedRoleId,
                                      decoration: InputDecoration(
                                        filled: true,
                                        fillColor: Colors.grey[850],
                                        border: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                          borderSide: BorderSide.none,
                                        ),
                                        contentPadding:
                                            const EdgeInsets.symmetric(
                                              horizontal: 16,
                                              vertical: 12,
                                            ),
                                      ),
                                      dropdownColor: Colors.grey[850],
                                      style: const TextStyle(
                                        color: Colors.white,
                                      ),
                                      hint: const Text(
                                        'Select a role',
                                        style: TextStyle(color: Colors.grey),
                                      ),
                                      items: _availableRoles.map((role) {
                                        return DropdownMenuItem<String>(
                                          value: role.id,
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                role.isSystemRole
                                                    ? Icons
                                                          .verified_user_rounded
                                                    : Icons.person_rounded,
                                                size: 18,
                                                color: role.isSystemRole
                                                    ? AppConstants.primaryColor
                                                    : AppConstants.accentColor,
                                              ),
                                              const SizedBox(width: 8),
                                              Flexible(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    Text(
                                                      role.name,
                                                      style: const TextStyle(
                                                        fontWeight:
                                                            FontWeight.bold,
                                                      ),
                                                      overflow: TextOverflow.ellipsis,
                                                    ),
                                                    Text(
                                                      '${role.permissionIds.length} permissions',
                                                      style: TextStyle(
                                                        fontSize: 12,
                                                        color: Colors.grey[400],
                                                      ),
                                                      overflow: TextOverflow.ellipsis,
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ],
                                          ),
                                        );
                                      }).toList(),
                                      onChanged: (value) {
                                        setState(() {
                                          _selectedRoleId = value;
                                        });
                                      },
                                    ),
                                    if (_selectedRoleId != null)
                                      Padding(
                                        padding: const EdgeInsets.only(top: 8),
                                        child: Text(
                                          _availableRoles
                                              .firstWhere(
                                                (r) => r.id == _selectedRoleId,
                                              )
                                              .description,
                                          style: TextStyle(
                                            color: Colors.grey[400],
                                            fontSize: 12,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),

                            if (_canChangeRole && _availableRoles.isNotEmpty)
                              const SizedBox(height: 16),

                            // Admin Status
                            SwitchListTile(
                              title: const Text(
                                'Administrator',
                                style: TextStyle(color: Colors.white),
                              ),
                              subtitle: const Text(
                                'Grant admin privileges',
                                style: TextStyle(color: Colors.white70),
                              ),
                              value: _isAdmin,
                              onChanged: (value) {
                                setState(() {
                                  _isAdmin = value;
                                });
                              },
                              activeThumbColor: AppConstants.accentColor,
                            ),

                            // Active Status
                            SwitchListTile(
                              title: const Text(
                                'Active',
                                style: TextStyle(color: Colors.white),
                              ),
                              subtitle: const Text(
                                'User can log in when active',
                                style: TextStyle(color: Colors.white70),
                              ),
                              value: _isActive,
                              onChanged: (value) {
                                setState(() {
                                  _isActive = value;
                                });
                              },
                              activeThumbColor: Colors.green,
                            ),

                            const SizedBox(height: 24),

                            // Error Message
                            if (_errorMessage != null)
                              Container(
                                padding: const EdgeInsets.all(12),
                                margin: const EdgeInsets.only(bottom: 16),
                                decoration: BoxDecoration(
                                  color: Colors.red.withValues(
                                    alpha: 0.1 * 255,
                                  ),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: Colors.red.withValues(
                                      alpha: 0.5 * 255,
                                    ),
                                  ),
                                ),
                                child: Text(
                                  _errorMessage!,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ),

                            // Save Button
                            CustomButton(
                              text: 'Save Changes',
                              onPressed: _saveUser,
                              icon: Icons.save,
                            ),

                            const SizedBox(height: 16),

                            // Cancel Button
                            TextButton(
                              onPressed: () => Navigator.pop(context),
                              child: const Text(
                                'Cancel',
                                style: TextStyle(color: Colors.white),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
          // Back button at top right
          const NavigationBackButton(
            backText: 'Back to Admin Panel',
          ),
        ],
      ),
    );
  }
}

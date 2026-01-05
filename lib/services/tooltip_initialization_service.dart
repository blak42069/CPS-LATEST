import '../models/user_model.dart';
import '../utils/logger.dart';
import 'auth_service.dart';
import 'permission_service.dart';
import 'tooltip_service.dart';

/// Service to initialize tooltips for users on login
/// This service checks for new permissions and shows relevant tooltips
class TooltipInitializationService {
  static final Logger _logger = Logger.getLogger('TooltipInitializationService');
  final TooltipService _tooltipService = TooltipService();
  final PermissionService _permissionService = PermissionService();
  final AuthService _authService = AuthService();

  /// Initialize tooltips for the current user
  /// This should be called after login
  Future<void> initializeTooltipsForCurrentUser() async {
    try {
      final user = await _authService.getCurrentUser();
      if (user == null) {
        _logger.w('No current user, skipping tooltip initialization');
        return;
      }

      await initializeTooltipsForUser(user);
    } catch (e) {
      _logger.e('Error initializing tooltips for current user: $e');
    }
  }

  /// Initialize tooltips for a specific user
  Future<void> initializeTooltipsForUser(UserModel user) async {
    try {
      _logger.d('Initializing tooltips for user: ${user.id}');

      // Set user in permission service
      _permissionService.setCurrentUser(user);
      await _permissionService.loadAndCachePermissions();

      // Check if tooltips are enabled
      final enabled = await _tooltipService.areTooltipsEnabled(user.id);
      if (!enabled) {
        _logger.d('Tooltips are disabled for user: ${user.id}');
        return;
      }

      // Get new permissions that need tooltips
      final newPermissions = await _tooltipService.getNewPermissionsForTooltips(
        user,
      );

      if (newPermissions.isEmpty) {
        _logger.d('No new permissions found for user: ${user.id}');
        return;
      }

      _logger.i(
        'Found ${newPermissions.length} new permissions for user: ${user.id}',
      );

      // Tooltips will be shown automatically by PermissionTooltip widgets
      // when they are rendered in the UI
    } catch (e) {
      _logger.e('Error initializing tooltips for user ${user.id}: $e');
    }
  }

  /// Check for new permissions and notify user if tooltips are enabled
  /// This can be called periodically or when permissions are updated
  Future<void> checkForNewPermissions(UserModel user) async {
    try {
      final enabled = await _tooltipService.areTooltipsEnabled(user.id);
      if (!enabled) {
        return;
      }

      final newPermissions = await _tooltipService.getNewPermissionsForTooltips(
        user,
      );

      if (newPermissions.isNotEmpty) {
        _logger.i(
          'User ${user.id} has ${newPermissions.length} new permissions',
        );
        // Tooltips will be shown when UI elements are rendered
      }
    } catch (e) {
      _logger.e('Error checking for new permissions: $e');
    }
  }
}


import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/user_model.dart';
import '../models/user_request_model.dart';
import '../utils/helpers.dart';
import '../utils/supabase_config.dart';
import '../utils/model_adapter.dart';
import '../utils/error_handler.dart';
import '../utils/logger.dart';
import 'storage/storage_provider.dart';
import 'storage/storage_provider_factory.dart';
import 'auth_service.dart';
import 'notification_service.dart';
import 'email_service.dart';

class UserRequestService {
  late StorageProvider _storageProvider;
  final StorageProviderFactory _factory = StorageProviderFactory();
  static final Logger _logger = Logger.getLogger('UserRequestService');
  bool _initialized = false;
  final AuthService _authService = AuthService();
  final NotificationService _notificationService = NotificationService();
  final EmailService _emailService = EmailService();

  // Initialize the storage provider
  Future<void> _initializeProvider() async {
    if (!_initialized) {
      _storageProvider = await _factory.getCurrentProvider();
      await _storageProvider.initialize();
      _initialized = true;
    }
  }

  // Create a new user access request
  Future<UserRequestModel> createUserRequest(
    String firstName,
    String lastName,
    String email,
    String phone,
    String pin,
  ) async {
    try {
      await _initializeProvider();

      // Validate PIN
      if (!Helpers.isValidPin(pin)) {
        throw Exception('PIN must be 4 digits');
      }

      // Validate email (must be @cprotections.co.za for regular users)
      if (!Helpers.isValidEmail(email)) {
        throw Exception('Email must be a valid @cprotections.co.za address');
      }

      // Store unhashed PIN in user_requests table
      // This is temporary data that will be used to create the user account
      // The PIN will be hashed when the user account is created upon approval
      // Note: user_requests table should have appropriate RLS policies to protect this data

      // Create user request data
      final requestData = {
        'first_name': firstName,
        'last_name': lastName,
        'email': email,
        'phone': phone,
        'pin':
            pin, // Store unhashed PIN (temporary, will be hashed on user creation)
        'request_date': DateTime.now().toIso8601String(),
        'status': 'pending',
      };

      final response = await _storageProvider.insert(
        SupabaseConfig.userRequestsTable,
        requestData,
      );

      // Notify all admin users about the new request
      await _notifyAdminsAboutNewRequest(firstName, lastName);

      _logger.i('User request created successfully for: $email');
      return ModelAdapter.dbToUserRequest(response);
    } catch (e) {
      _logger.e('Error creating user request: $e');
      rethrow;
    }
  }

  // Get all user requests
  Future<List<UserRequestModel>> getAllUserRequests() async {
    return await ErrorHandler.handleAsync(() async {
      await _initializeProvider();
      _logger.d('Fetching all user requests');

      final response = await _storageProvider.select(
        SupabaseConfig.userRequestsTable,
      );

      final requests = response
          .map<UserRequestModel>((data) => ModelAdapter.dbToUserRequest(data))
          .toList();
      _logger.i('Fetched ${requests.length} user requests');
      return requests;
    }, context: 'Fetching user requests');
  }

  // Get pending user requests
  Future<List<UserRequestModel>> getPendingUserRequests() async {
    return await ErrorHandler.handleAsync(() async {
      await _initializeProvider();
      _logger.d('Fetching pending user requests');

      final response = await _storageProvider.select(
        SupabaseConfig.userRequestsTable,
        equalTo: {'status': 'pending'},
      );

      final requests = response
          .map<UserRequestModel>((data) => ModelAdapter.dbToUserRequest(data))
          .toList();
      _logger.i('Fetched ${requests.length} pending user requests');
      return requests;
    }, context: 'Fetching pending user requests');
  }

  // Approve a user request
  Future<void> approveUserRequest(String requestId) async {
    return await ErrorHandler.handleAsync(() async {
      await _initializeProvider();
      _logger.i('Approving user request: $requestId');

      // Get current user to verify admin status
      final currentUser = await _authService.getCurrentUser();
      if (currentUser == null || !currentUser.isAdmin) {
        throw Exception('Only administrators can approve user requests');
      }

      // Get the request
      final requestResponse = await _storageProvider.selectSingle(
        SupabaseConfig.userRequestsTable,
        equalTo: {'id': requestId},
      );

      if (requestResponse == null) {
        throw Exception('User request not found');
      }

      final request = ModelAdapter.dbToUserRequest(requestResponse);

      // Use database function to handle approval
      // This function handles all edge cases including orphaned auth users
      // Note: The database function will update the status to 'approved'
      try {
        final supabase = Supabase.instance.client;

        // Call the database function to approve the user
        // This handles: creating user, linking orphaned auth users, notifications, audit logs
        final result = await supabase.rpc<dynamic>(
          'approve_user_request',
          params: {'p_request_id': requestId, 'p_admin_id': currentUser.id},
        );

        if (result != null && result is Map) {
          final success = result['success'] as bool?;
          if (success == true) {
            _logger.i(
              'User request approved successfully via database function: ${request.email}',
            );

            // Delete notifications related to this request
            try {
              await _notificationService.deleteNotificationsByRelatedId(
                requestId,
              );
              _logger.i(
                'Deleted notifications for approved request: $requestId',
              );
            } catch (e) {
              _logger.w('Warning: Failed to delete notifications: $e');
              // Don't rethrow - notification deletion failure shouldn't block approval
            }
          } else {
            final error = result['error'] as String? ?? 'Unknown error';
            throw Exception('Approval failed: $error');
          }
        } else {
          throw Exception('Unexpected response from approval function');
        }
      } catch (e) {
        _logger.e('Error approving user request: $e');
        rethrow;
      }

      // Send professional approval email to user
      try {
        await _emailService.sendApprovalEmail(
          request.email,
          request.firstName,
          request.lastName,
        );
        _logger.i('Approval email sent successfully to ${request.email}');
      } catch (e) {
        _logger.w('Warning: Failed to send approval email: $e');
        // Don't rethrow - email failure shouldn't block the approval process
      }
    }, context: 'Approving user request');
  }

  // Reject a user request
  Future<void> rejectUserRequest(String requestId) async {
    return await ErrorHandler.handleAsync(() async {
      await _initializeProvider();
      _logger.i('Rejecting user request: $requestId');

      // Get current user to verify admin status
      final currentUser = await _authService.getCurrentUser();
      if (currentUser == null || !currentUser.isAdmin) {
        throw Exception('Only administrators can reject user requests');
      }

      // Get the request to retrieve user details for email
      final requestResponse = await _storageProvider.selectSingle(
        SupabaseConfig.userRequestsTable,
        equalTo: {'id': requestId},
      );

      if (requestResponse == null) {
        throw Exception('User request not found');
      }

      final request = ModelAdapter.dbToUserRequest(requestResponse);

      // Update request status with actioned_at and actioned_by
      await _storageProvider.update(
        SupabaseConfig.userRequestsTable,
        {
          'status': 'rejected',
          'actioned_at': DateTime.now().toIso8601String(),
          'actioned_by': currentUser.id,
        },
        equalTo: {'id': requestId},
      );

      _logger.i('User request rejected: ${request.email}');

      // Delete notifications related to this request
      try {
        await _notificationService.deleteNotificationsByRelatedId(requestId);
        _logger.i('Deleted notifications for rejected request: $requestId');
      } catch (e) {
        _logger.w('Warning: Failed to delete notifications: $e');
        // Don't rethrow - notification deletion failure shouldn't block rejection
      }

      // Send professional rejection email to user
      try {
        await _emailService.sendRejectionEmail(
          request.email,
          request.firstName,
          request.lastName,
        );
        _logger.i('Rejection email sent successfully to ${request.email}');
      } catch (e) {
        _logger.w('Warning: Failed to send rejection email: $e');
        // Don't rethrow - email failure shouldn't block the rejection process
      }
    }, context: 'Rejecting user request');
  }

  // Notify all admin users about a new request
  Future<void> _notifyAdminsAboutNewRequest(
    String firstName,
    String lastName,
  ) async {
    try {
      // Get all admin users
      final admins = await _getAdminUsers();

      if (admins.isEmpty) {
        _logger.w('No admin users found to notify about new request');
        return;
      }

      _logger.i(
        'Notifying ${admins.length} admin(s) about new user request from $firstName $lastName',
      );

      // Create a notification for each admin
      for (final admin in admins) {
        try {
          await _notificationService.createNotification(
            userId: admin.id,
            title: 'New User Request',
            message: '$firstName $lastName has requested access to the app.',
            type: 'user_request',
          );
          _logger.i('Notification sent to admin: ${admin.email}');
        } catch (notifError) {
          _logger.e(
            'Failed to create notification for admin ${admin.email}: $notifError',
          );
          // Continue to next admin even if one fails
        }
      }
    } catch (e) {
      // Log error but don't rethrow to prevent blocking the request creation
      _logger.e('Error in _notifyAdminsAboutNewRequest: $e');
      if (kDebugMode) {
        print('Error notifying admins: $e');
      }
    }
  }

  // Get all admin users
  Future<List<UserModel>> _getAdminUsers() async {
    try {
      await _initializeProvider();

      final response = await _storageProvider.select(
        SupabaseConfig.usersTable,
        equalTo: {'is_admin': true},
      );

      return response
          .map<UserModel>((data) => ModelAdapter.dbToUser(data))
          .toList();
    } catch (e) {
      return [];
    }
  }
}

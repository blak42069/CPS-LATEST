import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter/foundation.dart' show kDebugMode, debugPrint;
import 'dart:async';
import 'dart:convert';
import 'dart:math';
import '../models/user_model.dart';
import '../models/permission_model_v2.dart';
import '../utils/helpers.dart';
import '../utils/constants.dart';
import '../utils/supabase_config.dart';
import '../utils/model_adapter.dart';
import '../utils/logger.dart';
import '../utils/security_utils.dart';
import 'storage/storage_provider.dart';
import 'storage/storage_provider_factory.dart';
import 'supabase_auth_service.dart';
import 'permission_service.dart';
import 'user_permission_management_service.dart';
import 'email_service.dart';
import 'connectivity_service.dart';
import 'offline_auth_service.dart';
import 'message_delivery_service.dart';
import 'presence_service.dart';
import 'session_persistence_service.dart';
import 'tooltip_initialization_service.dart';

class AuthService {
  late StorageProvider _storageProvider;
  final StorageProviderFactory _factory = StorageProviderFactory();
  final SupabaseAuthService _supabaseAuth = SupabaseAuthService();
  final PermissionService _permissionService = PermissionService();
  final UserPermissionManagementService _permissionManagementService =
      UserPermissionManagementService();
  static final Logger _logger = Logger.getLogger('AuthService');
  bool _initialized = false;

  // Cache for current user to avoid duplicate database calls
  UserModel? _cachedCurrentUser;
  DateTime? _cacheTimestamp;
  static const Duration _cacheValidityDuration = Duration(minutes: 5);

  // Initialize the storage provider and Supabase Auth
  Future<void> _initializeProvider() async {
    if (!_initialized) {
      _storageProvider = await _factory.getCurrentProvider();
      await _storageProvider.initialize();
      await _supabaseAuth.initialize();
      _initialized = true;
    }
  }

  // Sign in with email and password
  // Uses Supabase Auth with PIN converted to password
  // Supports offline authentication when no internet connection
  Future<UserModel?> signInWithEmailAndPassword(
    String email,
    String password,
  ) async {
    await _initializeProvider();
    if (kDebugMode) {
      debugPrint(
        'AuthService.signInWithEmailAndPassword called with email="$email"',
      );
    }

    // Check connectivity
    final connectivityService = ConnectivityService();
    await connectivityService.initialize();
    final isOnline = connectivityService.isOnline;

    // Look up user by email (works offline with local storage)
    final response = await _storageProvider.selectSingle(
      SupabaseConfig.usersTable,
      equalTo: {'email': email},
    );

    if (response == null) {
      if (kDebugMode) debugPrint('AuthService: no user found with that email');
      if (!isOnline) {
        throw Exception(
          'User not found in offline cache. Please connect to internet to sync user data.',
        );
      }
      throw Exception('Invalid credentials');
    }

    final user = ModelAdapter.dbToUser(response);
    if (kDebugMode) {
      debugPrint(
        'AuthService: found user email=${user.email} isAdmin=${user.isAdmin}',
      );
    }

    // Check if user is locked
    if (user.isLocked ||
        (user.lockedUntil != null &&
            user.lockedUntil!.isAfter(DateTime.now()))) {
      final remainingMinutes = user.lockedUntil != null
          ? user.lockedUntil!.difference(DateTime.now()).inMinutes + 1
          : 30;
      throw Exception(
        'Account is locked. Please try again in $remainingMinutes minutes or contact an administrator.',
      );
    }

    // Verify password matches the user's PIN (hashed or plain text for backward compatibility)
    // Check if PIN is hashed (64 chars for SHA-256) or plain text (4 digits)
    final bool pinMatches;
    if (user.pin.length == 64 && RegExp(r'^[a-f0-9]{64}$').hasMatch(user.pin)) {
      // PIN is hashed, use normal verification
      pinMatches = SecurityUtils.verifyPin(password, user.pin);
    } else {
      // PIN is plain text (old format), compare directly
      pinMatches = password == user.pin;
      // If match, update to hashed format for future logins
      if (pinMatches) {
        final hashedPin = SecurityUtils.hashPin(password);
        await _storageProvider.update(
          SupabaseConfig.usersTable,
          {'pin': hashedPin},
          equalTo: {'id': user.id},
        );
        if (kDebugMode) {
          debugPrint('Updated plain text PIN to hashed format for user: ${user.email}');
        }
      }
    }
    
    if (!pinMatches) {
      if (kDebugMode) {
        debugPrint('AuthService: password did not match user PIN');
      }

      // Increment failed attempts
      int failedAttempts = user.failedAttempts + 1;
      DateTime? lockedUntil;
      bool isLocked = false;

      // Lock account if max attempts reached
      if (failedAttempts >= AppConstants.maxFailedAttempts) {
        // Lock for 30 minutes
        lockedUntil = DateTime.now().add(const Duration(minutes: 30));
        isLocked = true;
      }

      // Update user document
      await _storageProvider.update(
        SupabaseConfig.usersTable,
        {
          'failed_attempts': failedAttempts,
          'locked_until': lockedUntil?.toIso8601String(),
          'is_locked': isLocked,
        },
        equalTo: {'id': user.id},
      );

      if (isLocked) {
        throw Exception(
          'Too many failed attempts. Your account has been locked for 30 minutes. Please try again later or contact an administrator.',
        );
      } else {
        final attemptsRemaining =
            AppConstants.maxFailedAttempts - failedAttempts;
        throw Exception(
          'Incorrect PIN. $attemptsRemaining ${attemptsRemaining == 1 ? 'attempt' : 'attempts'} remaining before your account is locked.',
        );
      }
    }

    // Authenticate with Supabase Auth using PIN (skip if offline)
    AuthResponse? authResponse;
    
    if (isOnline) {
      try {
        // Try to sign in first
        try {
          authResponse = await _supabaseAuth.signInWithPin(email, password);
          if (kDebugMode) {
            debugPrint(
              'User authenticated with Supabase Auth: ${authResponse.user?.id}',
            );
          }
        } catch (signInError) {
        // If sign in fails, check if it's because user doesn't exist in Supabase Auth
        final errorString = signInError.toString().toLowerCase();
        final errorMessage = signInError is Exception 
            ? signInError.toString() 
            : signInError.toString();
        
        if (kDebugMode) {
          debugPrint('SignIn error: $errorMessage');
          debugPrint('Error type: ${signInError.runtimeType}');
        }
        
        // Check for various error conditions
        final isInvalidCredentials = errorString.contains('invalid login credentials') ||
            errorString.contains('invalid credentials') ||
            errorString.contains('wrong password') ||
            errorString.contains('incorrect password');
        final isUserNotFound = errorString.contains('user not found') ||
            errorString.contains('email not found');
        final isEmailNotConfirmed = errorString.contains('email not confirmed') ||
            errorString.contains('email_not_confirmed');
        
        // Only try to create account if:
        // 1. User not found in Supabase Auth, OR
        // 2. User has no auth_id in database (never created in Supabase Auth), OR
        // 3. Email not confirmed (user exists but needs confirmation)
        // If invalid credentials but user has auth_id, password is wrong - don't create account
        if ((isUserNotFound || user.authId == null || isEmailNotConfirmed) && 
            !(isInvalidCredentials && user.authId != null)) {
          // User doesn't have a Supabase Auth account yet, create one
          if (kDebugMode) {
            debugPrint(
              'User not found in Supabase Auth, creating account for: $email',
            );
          }
          
          try {
            authResponse = await _supabaseAuth.signUpWithPin(
              email,
              password,
              user.firstName,
              user.lastName,
            );
            if (kDebugMode) {
              debugPrint(
                'Created Supabase Auth account: ${authResponse.user?.id}',
              );
            }
          } catch (signUpError) {
            // If signup also fails, check the error type
            final signUpErrorString = signUpError.toString().toLowerCase();
            if (kDebugMode) {
              debugPrint(
                'Signup failed: $signUpError',
              );
            }
            
            // If email already exists in Supabase Auth, the user account exists
            // but the password might be wrong. If user has auth_id, we can proceed.
            if (signUpErrorString.contains('email') && 
                (signUpErrorString.contains('already') || 
                 signUpErrorString.contains('exists') ||
                 signUpErrorString.contains('registered'))) {
              // User exists in Supabase Auth but password doesn't match
              // This could mean the PIN was changed. We need to update the password.
              // However, we can't update without admin access. 
              // For now, throw a helpful error.
              if (kDebugMode) {
                debugPrint(
                  'User exists in Supabase Auth but password mismatch. User may need password reset.',
                );
              }
              throw Exception(
                'Authentication failed. Your PIN may have been changed. Please contact an administrator to reset your password.',
              );
            }
            
            // Re-throw the original sign-in error with more context
            throw Exception(
              'Unable to authenticate. Please contact an administrator.',
            );
          }
        } else {
          // Re-throw other errors
          rethrow;
        }
      }

        // Update auth_id if it's not set (for existing users)
        if (authResponse.user?.id != null &&
            user.authId != authResponse.user!.id) {
          await _storageProvider.update(
            SupabaseConfig.usersTable,
            {'auth_id': authResponse.user!.id},
            equalTo: {'id': user.id},
          );
          if (kDebugMode) {
            debugPrint('Updated user auth_id: ${authResponse.user!.id}');
          }
        }
      } catch (e) {
        if (kDebugMode) {
          debugPrint('Error: Supabase Auth authentication failed: $e');
        }
        throw Exception('Authentication failed. Please try again.');
      }
    } else {
      // Offline mode - skip Supabase Auth, use local authentication only
      if (kDebugMode) {
        debugPrint('Offline mode: Skipping Supabase Auth authentication');
      }
    }

    // Reset failed attempts on successful login
    if (user.failedAttempts > 0) {
      await _storageProvider.update(
        SupabaseConfig.usersTable,
        {'failed_attempts': 0, 'locked_until': null, 'is_locked': false},
        equalTo: {'id': user.id},
      );
    }

    // Save current user to shared preferences (non-blocking)
    SharedPreferences.getInstance().then((prefs) {
      prefs.setString('currentUserId', user.id);
    }).catchError((Object e) {
      _logger.w('Failed to save user ID to preferences: $e');
    });

    // Save session for persistence across app restarts/page reloads
    final sessionService = SessionPersistenceService();
    sessionService.saveSession(user.id).catchError((Object e) {
      _logger.w('Failed to save session: $e');
    });

    // Sync users to local storage for offline access (non-blocking)
    if (isOnline) {
      // Sync in background to not block login
      Future.microtask(() async {
        try {
          final offlineAuthService = OfflineAuthService();
          // Get all users and cache them
          final allUsers = await _storageProvider.select(SupabaseConfig.usersTable);
          final users = allUsers.map((data) => ModelAdapter.dbToUser(data)).toList();
          await offlineAuthService.cacheUsersLocally(users);
          
          // Also sync to local SQLite
          await offlineAuthService.syncUsersToLocalDb();
        } catch (e) {
          _logger.w('Failed to sync users for offline access: $e');
        }
      });
    }

    // Update permission service with current user
    _permissionService.setCurrentUser(user);

    // Load and cache permissions in background (non-blocking)
    // This prevents repeated database queries on every permission check
    // Using unawaited to not block login return
    _permissionService.loadAndCachePermissions().catchError((Object e) {
      _logger.w(
        'Failed to cache permissions on login, will load on-demand: $e',
      );
    });

    // Initialize tooltips for new permissions (non-blocking)
    Future.microtask(() async {
      try {
        final tooltipInitService = TooltipInitializationService();
        await tooltipInitService.initializeTooltipsForUser(user);
      } catch (e) {
        _logger.w('Failed to initialize tooltips on login: $e');
      }
    });

    // Initialize chat services after successful login
    await initializeChatServices();

    return user;
  }

  /// Initialize chat services (Presence and Message Delivery)
  /// This should be called after successful login or session restoration
  Future<void> initializeChatServices() async {
    try {
      // Start presence tracking to show online status
      final presenceService = PresenceService();
      await presenceService.startTracking();
      if (kDebugMode) {
        debugPrint('Presence tracking started');
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error starting presence tracking: $e');
      }
    }

    try {
      // Start global message delivery service to mark incoming messages as delivered
      debugPrint('🔄 Attempting to start MessageDeliveryService...');
      final deliveryService = MessageDeliveryService();
      await deliveryService.startListening();
      if (kDebugMode) {
        debugPrint('✅ Global message delivery service started successfully');
      }
    } catch (e, stackTrace) {
      if (kDebugMode) {
        debugPrint('❌ Error starting message delivery service: $e');
        debugPrint('Stack trace: $stackTrace');
      }
    }

    // Mark all existing undelivered messages to this user as delivered
    // (since they're now online/logged in)
    try {
      await _markAllUndeliveredMessagesAsDelivered();
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error marking existing messages as delivered: $e');
      }
    }
  }

  // Sign out
  Future<void> signOut() async {
    try {
      await _initializeProvider();

      // Clear current user from permission service and cache
      clearUserCache();
      _permissionService.setCurrentUser(null);
      _permissionService.clearCache();

      // Stop chat services on logout
      try {
        final presenceService = PresenceService();
        await presenceService.stopTracking();
        if (kDebugMode) {
          debugPrint('Presence tracking stopped');
        }
      } catch (e) {
        if (kDebugMode) {
          debugPrint('Error stopping presence tracking: $e');
        }
      }

      try {
        final deliveryService = MessageDeliveryService();
        await deliveryService.stopListening();
        if (kDebugMode) {
          debugPrint('Message delivery service stopped');
        }
      } catch (e) {
        if (kDebugMode) {
          debugPrint('Error stopping message delivery service: $e');
        }
      }


      // Sign out from Supabase Auth
      try {
        await _supabaseAuth.signOut();
        if (kDebugMode) {
          debugPrint('User signed out from Supabase Auth');
        }
      } catch (e) {
        if (kDebugMode) {
          debugPrint('Warning: Supabase Auth signout failed: $e');
        }
      }

      // Clear shared preferences
      final prefs = await SharedPreferences.getInstance();
      prefs.remove('currentUserId');

      // Clear persistent session
      final sessionService = SessionPersistenceService();
      await sessionService.clearSession();
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error during signout: $e');
      }
    }
  }

  // Create a new user (regular user with PIN)
  Future<UserModel> createUser(
    String firstName,
    String lastName,
    String pin,
    String email, {
    bool isAdmin = false,
  }) async {
    try {
      // Permission check removed - handled at UI level and by RLS policies
      // The user approval flow already verifies admin status before calling this method

      await _initializeProvider();

      // Validate PIN
      if (!Helpers.isValidPin(pin)) {
        throw Exception('PIN must be 4 digits');
      }

      // Allow any user to be admin (removed Jean Burger restriction)

      // Validate email (must be @cprotections.co.za for all users)
      if (!email.endsWith('@cprotections.co.za')) {
        throw Exception('Email must be a valid @cprotections.co.za address');
      }

      // Create Supabase Auth account first
      String? authId;
      try {
        final authResponse = await _supabaseAuth.signUpWithPin(
          email,
          pin,
          firstName,
          lastName,
        );
        authId = authResponse.user?.id;
        if (kDebugMode) {
          debugPrint('User created in Supabase Auth with ID: $authId');
        }
      } catch (e) {
        if (kDebugMode) {
          debugPrint('Error: Supabase Auth signup failed: $e');
        }
        // Rethrow - we need Supabase Auth to work for full integration
        throw Exception('Failed to create user in authentication system: $e');
      }

      // Hash the PIN before storing
      final hashedPin = SecurityUtils.hashPin(pin);

      // Create user data in database
      final userData = {
        'first_name': firstName,
        'last_name': lastName,
        'pin': hashedPin, // Store hashed PIN
        'email': email,
        'auth_id': authId, // Link to Supabase Auth user
        // Allow any created user to be an admin if isAdmin is true
        'is_admin': isAdmin,
        'failed_attempts': 0,
        'locked_until': null,
        'is_locked': false,
      };

      final response = await _storageProvider.insert(
        SupabaseConfig.usersTable,
        userData,
      );

      final newUser = ModelAdapter.dbToUser(response);

      // Automatically assign a default role to the new user
      try {
        final defaultRole = isAdmin ? 'Admin' : 'Manager';
        await _permissionManagementService.assignRole(
          userId: newUser.id,
          roleName: defaultRole,
          reason: 'Automatic role assignment on user creation',
        );
        _logger.i(
          'Assigned default role "$defaultRole" to new user: ${newUser.email}',
        );
      } catch (e) {
        _logger.w('Warning: Failed to assign default role to user: $e');
        // Don't rethrow - user creation should succeed even if role assignment fails
      }

      return newUser;
    } catch (e) {
      rethrow;
    }
  }

  // Verify user PIN with Supabase Auth integration
  Future<UserModel?> verifyUserPin(String fullName, String pin) async {
    try {
      await _initializeProvider();

      // Split full name into first and last name
      final nameParts = fullName.trim().split(' ');
      if (nameParts.isEmpty) {
        throw Exception('Invalid name format');
      }

      // Allow single-word names (where last name is empty)
      final firstName = nameParts[0];
      final lastName = nameParts.length > 1
          ? nameParts.sublist(1).join(' ')
          : '';

      // Query for user with better error handling
      Map<String, dynamic>? response;
      try {
        response = await _storageProvider
            .selectSingle(
              SupabaseConfig.usersTable,
              equalTo: {'first_name': firstName, 'last_name': lastName},
            )
            .timeout(
              const Duration(seconds: 10),
              onTimeout: () {
                throw Exception(
                  'Connection timeout. Please check your internet connection and try again.',
                );
              },
            );
      } catch (e) {
        // Handle network errors gracefully
        final errorString = e.toString().toLowerCase();
        if (errorString.contains('failed to fetch') ||
            errorString.contains('clientexception') ||
            errorString.contains('network') ||
            errorString.contains('connection')) {
          throw Exception(
            'Unable to connect to the server. Please check your internet connection and try again. If the problem persists, try logging in with your email address instead.',
          );
        }
        // Re-throw other errors
        rethrow;
      }

      if (response == null) {
        return null;
      }

      final user = ModelAdapter.dbToUser(response);

      // Check if user is locked
      if (user.isLocked ||
          (user.lockedUntil != null &&
              user.lockedUntil!.isAfter(DateTime.now()))) {
        final remainingMinutes = user.lockedUntil != null
            ? user.lockedUntil!.difference(DateTime.now()).inMinutes + 1
            : 30;
        throw Exception(
          'Account is locked. Please try again in $remainingMinutes minutes or contact an administrator.',
        );
      }

      // Verify PIN using secure hash comparison (with backward compatibility for plain text PINs)
      // Check if PIN is hashed (64 chars for SHA-256) or plain text (4 digits)
      final bool pinMatches;
      if (user.pin.length == 64 && RegExp(r'^[a-f0-9]{64}$').hasMatch(user.pin)) {
        // PIN is hashed, use normal verification
        pinMatches = SecurityUtils.verifyPin(pin, user.pin);
      } else {
        // PIN is plain text (old format), compare directly
        pinMatches = pin == user.pin;
        // If match, update to hashed format for future logins
        if (pinMatches) {
          final hashedPin = SecurityUtils.hashPin(pin);
          await _storageProvider.update(
            SupabaseConfig.usersTable,
            {'pin': hashedPin},
            equalTo: {'id': user.id},
          );
          if (kDebugMode) {
            debugPrint('Updated plain text PIN to hashed format for user: ${user.email}');
          }
        }
      }
      
      if (!pinMatches) {
        // Increment failed attempts
        int failedAttempts = user.failedAttempts + 1;
        DateTime? lockedUntil;
        bool isLocked = false;

        // Lock account if max attempts reached
        if (failedAttempts >= AppConstants.maxFailedAttempts) {
          // Lock for 30 minutes
          lockedUntil = DateTime.now().add(const Duration(minutes: 30));
          isLocked = true;
        }

        // Update user document
        await _storageProvider.update(
          SupabaseConfig.usersTable,
          {
            'failed_attempts': failedAttempts,
            'locked_until': lockedUntil?.toIso8601String(),
            'is_locked': isLocked,
          },
          equalTo: {'id': user.id},
        );

        if (isLocked) {
          throw Exception(
            'Too many failed attempts. Your account has been locked for 30 minutes. Please try again later or contact an administrator.',
          );
        } else {
          final attemptsRemaining =
              AppConstants.maxFailedAttempts - failedAttempts;
          throw Exception(
            'Incorrect PIN. $attemptsRemaining ${attemptsRemaining == 1 ? 'attempt' : 'attempts'} remaining before your account is locked.',
          );
        }
      }

      // Authenticate with Supabase Auth using PIN
      // This provides a JWT token for RLS policies
      try {
        AuthResponse? authResponse;
        
        // Try to sign in first
        try {
          authResponse = await _supabaseAuth.signInWithPin(
            user.email ?? '',
            pin,
          );
          if (kDebugMode) {
            debugPrint(
              'User authenticated with Supabase Auth: ${authResponse.user?.id}',
            );
          }
        } catch (signInError) {
          // If sign in fails, check if it's because user doesn't exist in Supabase Auth
          final errorString = signInError.toString().toLowerCase();
          final errorMessage = signInError is Exception 
              ? signInError.toString() 
              : signInError.toString();
          
          if (kDebugMode) {
            debugPrint('SignIn error: $errorMessage');
            debugPrint('Error type: ${signInError.runtimeType}');
          }
          
          // Check for various error conditions
          final isInvalidCredentials = errorString.contains('invalid login credentials') ||
              errorString.contains('invalid credentials') ||
              errorString.contains('wrong password') ||
              errorString.contains('incorrect password');
          final isUserNotFound = errorString.contains('user not found') ||
              errorString.contains('email not found');
          final isEmailNotConfirmed = errorString.contains('email not confirmed') ||
              errorString.contains('email_not_confirmed');
          
          // Only try to create account if:
          // 1. User not found in Supabase Auth, OR
          // 2. User has no auth_id in database (never created in Supabase Auth), OR
          // 3. Email not confirmed (user exists but needs confirmation)
          // If invalid credentials but user has auth_id, password is wrong - don't create account
          if ((isUserNotFound || user.authId == null || isEmailNotConfirmed) && 
              !(isInvalidCredentials && user.authId != null)) {
            // User doesn't have a Supabase Auth account yet, create one
            if (kDebugMode) {
              debugPrint(
                'User not found in Supabase Auth, creating account for: ${user.email}',
              );
            }
            
            try {
              if (user.email == null || user.email!.isEmpty) {
                throw Exception('User email is required for authentication');
              }
              authResponse = await _supabaseAuth.signUpWithPin(
                user.email!,
                pin,
                user.firstName,
                user.lastName,
              );
              if (kDebugMode) {
                debugPrint(
                  'Created Supabase Auth account: ${authResponse.user?.id}',
                );
              }
            } catch (signUpError) {
              // If signup also fails, check the error type
              final signUpErrorString = signUpError.toString().toLowerCase();
              if (kDebugMode) {
                debugPrint(
                  'Signup failed: $signUpError',
                );
              }
              
              // If email already exists in Supabase Auth, the user account exists
              // but the password might be wrong. If user has auth_id, we can proceed.
              if (signUpErrorString.contains('email') && 
                  (signUpErrorString.contains('already') || 
                   signUpErrorString.contains('exists') ||
                   signUpErrorString.contains('registered'))) {
                // User exists in Supabase Auth but password doesn't match
                // This could mean the PIN was changed. We need to update the password.
                // However, we can't update without admin access. 
                // For now, throw a helpful error.
                if (kDebugMode) {
                  debugPrint(
                    'User exists in Supabase Auth but password mismatch. User may need password reset.',
                  );
                }
                throw Exception(
                  'Authentication failed. Your PIN may have been changed. Please contact an administrator to reset your password.',
                );
              }
              
              // Re-throw the original sign-in error with more context
              throw Exception(
                'Unable to authenticate. Please contact an administrator.',
              );
            }
          } else {
            // Re-throw other errors
            rethrow;
          }
        }

        // Update auth_id if it's not set (for existing users)
        if (authResponse.user?.id != null &&
            user.authId != authResponse.user!.id) {
          await _storageProvider.update(
            SupabaseConfig.usersTable,
            {'auth_id': authResponse.user!.id},
            equalTo: {'id': user.id},
          );
          if (kDebugMode) {
            debugPrint('Updated user auth_id: ${authResponse.user!.id}');
          }
        }
      } catch (e) {
        if (kDebugMode) {
          debugPrint('Error: Supabase Auth authentication failed: $e');
        }
        // Rethrow - we need Supabase Auth to work for full integration
        throw Exception('Authentication failed. Please try again.');
      }

      // Reset failed attempts on successful login
      if (user.failedAttempts > 0) {
        await _storageProvider.update(
          SupabaseConfig.usersTable,
          {'failed_attempts': 0, 'locked_until': null, 'is_locked': false},
          equalTo: {'id': user.id},
        );
      }

      // Save current user to shared preferences
      final prefs = await SharedPreferences.getInstance();
      prefs.setString('currentUserId', user.id);

      // Save session for persistence across app restarts/page reloads
      final sessionService = SessionPersistenceService();
      await sessionService.saveSession(user.id);

      // Update permission service with current user
      _permissionService.setCurrentUser(user);

      // Load and cache permissions immediately for instant access
      // This prevents repeated database queries on every permission check
      _permissionService.loadAndCachePermissions().catchError((Object e) {
        _logger.w(
          'Failed to cache permissions on login, will load on-demand: $e',
        );
      });

      // Start presence and message delivery services after name-based login
      try {
        await initializeChatServices();
      } catch (_) {}

      return user;
    } catch (e) {
      rethrow;
    }
  }

  // Unlock a user account
  Future<void> unlockUserAccount(String userId) async {
    try {
      // Check permission
      await _permissionService.requirePermission(Permission.activateUser);

      await _initializeProvider();

      // Update user document to unlock
      await _storageProvider.update(
        SupabaseConfig.usersTable,
        {'failed_attempts': 0, 'locked_until': null, 'is_locked': false},
        equalTo: {'id': userId},
      );
    } catch (e) {
      rethrow;
    }
  }

  // Reset password (for admin users with email/password auth)
  Future<void> resetPassword(String email) async {
    throw Exception('Password reset is not supported in local mode.');
  }

  // Reset PIN (for regular users with PIN auth)
  Future<void> resetPin(String userId, String newPin) async {
    try {
      await _initializeProvider();

      // Check permission
      await _permissionService.requirePermission(Permission.resetUserPassword);

      // Get current user to verify admin status
      final currentUser = await getCurrentUser();
      if (currentUser == null || !currentUser.isAdmin) {
        throw Exception('Only administrators can reset PINs');
      }

      // Validate PIN
      if (!Helpers.isValidPin(newPin)) {
        throw Exception('PIN must be 4 digits');
      }

      // Get user details for email notification
      final users = await _storageProvider.select(
        SupabaseConfig.usersTable,
        equalTo: {'id': userId},
      );

      if (users.isEmpty) {
        throw Exception('User not found');
      }

      final user = UserModel.fromMap(users.first, users.first['id'] as String);

      // Update user document with new PIN
      await _storageProvider.update(
        SupabaseConfig.usersTable,
        {
          'pin': newPin,
          'failed_attempts': 0,
          'locked_until': null,
          'is_locked': false,
        },
        equalTo: {'id': userId},
      );

      // Send email notification if user has email
      if (user.email != null && user.email!.isNotEmpty) {
        try {
          await _sendPasswordResetNotification(user, newPin, currentUser);
        } catch (emailError) {
          // Log email error but don't fail the PIN reset
          debugPrint('Failed to send password reset email: $emailError');
        }
      }
    } catch (e) {
      rethrow;
    }
  }

  // Request PIN reset via email
  // Returns true if email exists and reset link was sent
  // Throws exception with specific message if email doesn't exist
  Future<bool> requestPinReset(String email) async {
    try {
      await _initializeProvider();

      // Check if email exists in the system
      final users = await _storageProvider.select(
        SupabaseConfig.usersTable,
        equalTo: {'email': email},
      );

      if (users.isEmpty) {
        // Email doesn't exist - throw specific error message
        throw Exception(
          'Oops! No record of that email. Please re-enter your email or contact jjb@cprotections.co.za',
        );
      }

      // Email exists - send reset link
      // Generate a verification token valid for 7 minutes
      final verificationToken = _generateVerificationToken();
      final expiresAt = DateTime.now().add(const Duration(minutes: 7));

      // Store the reset request with token
      await _storageProvider.insert('pin_reset_requests', {
        'email': email,
        'token': verificationToken,
        'requested_at': DateTime.now().toIso8601String(),
        'expires_at': expiresAt.toIso8601String(),
        'status': 'pending',
      });

      // Send reset email with verification link
      try {
        await _sendPinResetEmail(email, verificationToken);
        if (kDebugMode) {
          debugPrint('PIN reset email sent to: $email');
        }
      } catch (e) {
        if (kDebugMode) {
          debugPrint('Warning: Failed to send PIN reset email: $e');
        }
        // Continue - request is logged even if email fails
      }

      return true;
    } catch (e) {
      rethrow;
    }
  }

  /// Generate a unique verification token for PIN reset
  String _generateVerificationToken() {
    final random = Random.secure();
    final values = List<int>.generate(32, (i) => random.nextInt(256));
    return base64Url.encode(values).replaceAll('=', '');
  }

  /// Send PIN reset email with verification link
  Future<void> _sendPinResetEmail(String email, String token) async {
    try {
      // Build the reset link
      final resetLink =
          'https://cps-smart-central.app/reset-pin?token=$token&email=${Uri.encodeComponent(email)}';

      // Build HTML email body
      final htmlBody = _buildPinResetEmailHtml(email, resetLink);

      // Call Supabase Edge Function to send email
      final response = await http.post(
        Uri.parse('${SupabaseConfig.supabaseUrl}/functions/v1/send-email'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${SupabaseConfig.supabaseAnonKey}',
        },
        body: jsonEncode({
          'to': email,
          'subject': 'Reset Your CPS Smart Central PIN - Valid for 7 Minutes',
          'html': htmlBody,
          'type': 'pin_reset',
        }),
      );

      if (response.statusCode != 200) {
        throw Exception(
          'Failed to send PIN reset email: ${response.statusCode}',
        );
      }
    } catch (e) {
      _logger.e('Error sending PIN reset email: $e');
      rethrow;
    }
  }

  /// Build HTML email body for PIN reset
  String _buildPinResetEmailHtml(String email, String resetLink) {
    return '''
    <!DOCTYPE html>
    <html>
    <head>
        <meta charset="UTF-8">
        <style>
            body { font-family: Arial, sans-serif; line-height: 1.6; color: #333; }
            .container { max-width: 600px; margin: 0 auto; padding: 20px; }
            .header { background-color: #1a1a1a; color: white; padding: 20px; text-align: center; border-radius: 8px 8px 0 0; }
            .content { background-color: #f9f9f9; padding: 20px; border: 1px solid #ddd; }
            .button { display: inline-block; background-color: #007bff; color: white; padding: 12px 24px; text-decoration: none; border-radius: 4px; margin: 20px 0; }
            .warning { background-color: #fff3cd; border: 1px solid #ffc107; padding: 12px; border-radius: 4px; margin: 20px 0; }
            .footer { background-color: #f0f0f0; padding: 15px; text-align: center; font-size: 12px; color: #666; border-radius: 0 0 8px 8px; }
        </style>
    </head>
    <body>
        <div class="container">
            <div class="header">
                <h1>Reset Your PIN</h1>
            </div>
            <div class="content">
                <p>Hello,</p>
                <p>We received a request to reset your PIN for your CPS Smart Central account.</p>

                <div class="warning">
                    <strong>⏱️ Important:</strong> This link is valid for <strong>7 minutes only</strong>. After that, you'll need to request a new reset link.
                </div>

                <p>Click the button below to reset your PIN:</p>
                <center>
                    <a href="$resetLink" class="button">Reset PIN</a>
                </center>

                <p>Or copy and paste this link in your browser:</p>
                <p style="word-break: break-all; background-color: #f0f0f0; padding: 10px; border-radius: 4px;">
                    $resetLink
                </p>

                <p><strong>Didn't request this?</strong></p>
                <p>If you didn't request a PIN reset, you can safely ignore this email. Your account is secure.</p>

                <p>Best regards,<br>CPS Smart Central Team</p>
            </div>
            <div class="footer">
                <p>This is an automated email. Please do not reply to this message.</p>
                <p>For support, contact: jjb@cprotections.co.za</p>
            </div>
        </div>
    </body>
    </html>
    ''';
  }

  // Verify PIN reset token and update PIN
  Future<void> verifyAndResetPin(
    String resetToken,
    String email,
    String newPin,
  ) async {
    try {
      await _initializeProvider();

      // Validate PIN
      if (!Helpers.isValidPin(newPin)) {
        throw Exception('PIN must be 4 digits');
      }

      // Verify the reset token
      await _verifyResetToken(resetToken, email);

      // Find user by email
      final users = await _storageProvider.select(
        SupabaseConfig.usersTable,
        equalTo: {'email': email},
      );

      if (users.isEmpty) {
        throw Exception('User not found');
      }

      final user = ModelAdapter.dbToUser(users.first);

      // Update PIN in database
      await _storageProvider.update(
        SupabaseConfig.usersTable,
        {
          'pin': newPin,
          'failed_attempts': 0,
          'locked_until': null,
          'is_locked': false,
        },
        equalTo: {'id': user.id},
      );

      // Mark the reset request as used
      await _storageProvider.update(
        'pin_reset_requests',
        {'status': 'used'},
        equalTo: {'token': resetToken},
      );

      // Update PIN in Supabase Auth
      try {
        await _supabaseAuth.updatePin(newPin);

        if (kDebugMode) {
          debugPrint('PIN updated successfully for user: $email');
        }
      } catch (e) {
        if (kDebugMode) {
          debugPrint('Warning: Supabase Auth PIN update failed: $e');
        }
        // Continue - PIN was updated in database
      }

      if (kDebugMode) {
        debugPrint('PIN reset completed for user: $email');
      }
    } catch (e) {
      rethrow;
    }
  }

  /// Public method to verify reset token (used by PIN reset screen)
  Future<void> verifyResetToken(String token, String email) async {
    await _verifyResetToken(token, email);
  }

  /// Verify that the reset token is valid and not expired
  Future<void> _verifyResetToken(String token, String email) async {
    try {
      // Find the reset request by token
      final resetRequests = await _storageProvider.select(
        'pin_reset_requests',
        equalTo: {'token': token, 'email': email},
      );

      if (resetRequests.isEmpty) {
        throw Exception(
          'Invalid or expired reset link. Please request a new PIN reset.',
        );
      }

      final resetRequest = resetRequests.first;
      final status = resetRequest['status'] as String?;
      final expiresAtStr = resetRequest['expires_at'] as String?;

      // Check if token has already been used
      if (status == 'used') {
        throw Exception(
          'This reset link has already been used. Please request a new PIN reset.',
        );
      }

      // Check if token has expired
      if (expiresAtStr != null) {
        final expiresAt = DateTime.parse(expiresAtStr);
        if (DateTime.now().isAfter(expiresAt)) {
          throw Exception(
            'This reset link has expired. Please request a new PIN reset.',
          );
        }
      }

      if (kDebugMode) {
        debugPrint('Reset token verified successfully for email: $email');
      }
    } catch (e) {
      _logger.e('Error verifying reset token: $e');
      rethrow;
    }
  }

  // Update user profile
  Future<void> updateUserProfile(
    String userId,
    Map<String, dynamic> data,
  ) async {
    try {
      await _initializeProvider();

      // Get current user to verify it's the same user or has permission
      final currentUser = await getCurrentUser();
      if (currentUser == null) {
        throw Exception('You must be logged in to update a profile');
      }

      // Check permission if editing another user's profile
      if (currentUser.id != userId) {
        await _permissionService.requirePermission(Permission.editUser);
      }

      // Update user document with the provided data
      await _storageProvider.update(
        SupabaseConfig.usersTable,
        data,
        equalTo: {'id': userId},
      );
    } catch (e) {
      rethrow;
    }
  }

  // Get current user from shared preferences (with caching)
  Future<UserModel?> getCurrentUser({bool forceRefresh = false}) async {
    try {
      // Return cached user if available and not expired
      if (!forceRefresh &&
          _cachedCurrentUser != null &&
          _cacheTimestamp != null &&
          DateTime.now().difference(_cacheTimestamp!) <
              _cacheValidityDuration) {
        return _cachedCurrentUser;
      }

      await _initializeProvider();
      final prefs = await SharedPreferences.getInstance();
      final userId = prefs.getString('currentUserId');
      if (userId == null) {
        _cachedCurrentUser = null;
        _cacheTimestamp = null;
        _permissionService.setCurrentUser(null);
        _permissionService.clearCache();
        return null;
      }
      final response = await _storageProvider.selectSingle(
        SupabaseConfig.usersTable,
        equalTo: {'id': userId},
      );
      if (response == null) {
        _cachedCurrentUser = null;
        _cacheTimestamp = null;
        _permissionService.setCurrentUser(null);
        _permissionService.clearCache();
        return null;
      }
      final user = ModelAdapter.dbToUser(response);

      // Cache the user
      _cachedCurrentUser = user;
      _cacheTimestamp = DateTime.now();

      // Update permission service with current user
      _permissionService.setCurrentUser(user);

      // Load and cache permissions if not already cached
      // This ensures permissions are available instantly
      _permissionService.loadAndCachePermissions().catchError((Object e) {
        _logger.w('Failed to cache permissions, will load on-demand: $e');
      });

      // Return the user as-is; any user with is_admin=true retains admin privileges.
      return user;
    } catch (e) {
      debugPrint('Error getting current user: $e');
      _cachedCurrentUser = null;
      _cacheTimestamp = null;
      _permissionService.setCurrentUser(null);
      _permissionService.clearCache();
      return null;
    }
  }

  // Clear the cached user (useful after logout or user updates)
  void clearUserCache() {
    _cachedCurrentUser = null;
    _cacheTimestamp = null;
  }

  // Get all users
  Future<List<UserModel>> getAllUsers() async {
    try {
      await _initializeProvider();

      final response = await _storageProvider.select(SupabaseConfig.usersTable);

      return response
          .map<UserModel>((data) => ModelAdapter.dbToUser(data))
          .toList();
    } catch (e) {
      rethrow;
    }
  }

  // Toggle user active status
  Future<void> toggleUserActiveStatus(String userId, bool isActive) async {
    try {
      // Check permission
      await _permissionService.requirePermission(
        isActive ? Permission.activateUser : Permission.deactivateUser,
      );

      await _initializeProvider();

      // Get current user for email notification
      final currentUser = await getCurrentUser();

      // Get user details for email notification
      final users = await _storageProvider.select(
        SupabaseConfig.usersTable,
        equalTo: {'id': userId},
      );

      if (users.isEmpty) {
        throw Exception('User not found');
      }

      final user = UserModel.fromMap(users.first, users.first['id'] as String);

      // Update user document to change active status
      await _storageProvider.update(
        SupabaseConfig.usersTable,
        {'is_active': isActive},
        equalTo: {'id': userId},
      );

      // Send email notification if user has email
      if (user.email != null && user.email!.isNotEmpty && currentUser != null) {
        try {
          await _sendUserStatusChangeNotification(user, isActive, currentUser);
        } catch (emailError) {
          // Log email error but don't fail the status change
          debugPrint('Failed to send status change email: $emailError');
        }
      }
    } catch (e) {
      rethrow;
    }
  }

  // Delete a user - DISABLED per business rules
  // Users should never be deletable except by developers
  // Use deactivateUser instead
  @Deprecated('Users should not be deleted. Use deactivateUser instead.')
  Future<void> deleteUser(String userId) async {
    throw UnsupportedError(
      'Deleting users is not allowed per business rules. Use deactivateUser instead.',
    );
  }

  // Revoke user access
  Future<void> revokeUserAccess(String userId) async {
    try {
      // Check permission
      await _permissionService.requirePermission(Permission.deactivateUser);

      await _initializeProvider();

      // Update user document to revoke access
      await _storageProvider.update(
        SupabaseConfig.usersTable,
        {
          'is_active': false,
          'is_locked': true,
          'locked_until': DateTime.now()
              .add(const Duration(days: 3650))
              .toIso8601String(), // Lock for 10 years
        },
        equalTo: {'id': userId},
      );
    } catch (e) {
      rethrow;
    }
  }

  // ============================================================================
  // EMAIL NOTIFICATION HELPERS
  // ============================================================================

  /// Send password reset notification email
  Future<void> _sendPasswordResetNotification(
    UserModel user,
    String newPin,
    UserModel resetBy,
  ) async {
    try {
      final emailService = EmailService();

      final subject = 'Your PIN has been reset - CPS Smart Central';
      final htmlBody =
          '''
<!DOCTYPE html>
<html>
<head>
    <style>
        body { font-family: Arial, sans-serif; line-height: 1.6; color: #333; }
        .container { max-width: 600px; margin: 0 auto; padding: 20px; }
        .header { background-color: #EB8937; color: white; padding: 20px; text-align: center; }
        .content { background-color: #f9f9f9; padding: 20px; border: 1px solid #ddd; }
        .pin-box { background-color: #fff; border: 2px solid #EB8937; padding: 15px; margin: 20px 0; text-align: center; font-size: 24px; font-weight: bold; letter-spacing: 5px; }
        .footer { text-align: center; margin-top: 20px; font-size: 12px; color: #666; }
        .warning { background-color: #fff3cd; border-left: 4px solid #ffc107; padding: 10px; margin: 15px 0; }
    </style>
</head>
<body>
    <div class="container">
        <div class="header">
            <h1>PIN Reset Notification</h1>
        </div>
        <div class="content">
            <p>Hello ${user.fullName},</p>
            
            <p>Your PIN for CPS Smart Central has been reset by <strong>${resetBy.fullName}</strong>.</p>
            
            <p>Your new PIN is:</p>
            <div class="pin-box">$newPin</div>
            
            <div class="warning">
                <strong>⚠️ Important Security Notice:</strong>
                <ul>
                    <li>Please change this PIN after your next login</li>
                    <li>Do not share your PIN with anyone</li>
                    <li>If you did not request this reset, contact your administrator immediately</li>
                </ul>
            </div>
            
            <p>You can now log in to CPS Smart Central using your email and this new PIN.</p>
            
            <p>If you have any questions or concerns, please contact your system administrator.</p>
            
            <p>Best regards,<br>
            <strong>CPS Smart Central Team</strong></p>
        </div>
        <div class="footer">
            <p>This is an automated message from CPS Smart Central. Please do not reply to this email.</p>
            <p>&copy; ${DateTime.now().year} Canyon Protection Services (Pty) Ltd. All rights reserved.</p>
        </div>
    </div>
</body>
</html>
''';

      await emailService.sendEmail(
        to: user.email!,
        subject: subject,
        htmlBody: htmlBody,
        type: 'password_reset',
      );
    } catch (e) {
      debugPrint('Error sending password reset notification: $e');
      rethrow;
    }
  }

  /// Send user status change notification email
  Future<void> _sendUserStatusChangeNotification(
    UserModel user,
    bool isActive,
    UserModel changedBy,
  ) async {
    try {
      final emailService = EmailService();

      final subject = isActive
          ? 'Your account has been activated - CPS Smart Central'
          : 'Your account has been deactivated - CPS Smart Central';

      final htmlBody =
          '''
<!DOCTYPE html>
<html>
<head>
    <style>
        body { font-family: Arial, sans-serif; line-height: 1.6; color: #333; }
        .container { max-width: 600px; margin: 0 auto; padding: 20px; }
        .header { background-color: ${isActive ? '#28a745' : '#dc3545'}; color: white; padding: 20px; text-align: center; }
        .content { background-color: #f9f9f9; padding: 20px; border: 1px solid #ddd; }
        .status-box { background-color: ${isActive ? '#d4edda' : '#f8d7da'}; border: 2px solid ${isActive ? '#28a745' : '#dc3545'}; padding: 15px; margin: 20px 0; text-align: center; }
        .footer { text-align: center; margin-top: 20px; font-size: 12px; color: #666; }
        .info { background-color: #d1ecf1; border-left: 4px solid #0c5460; padding: 10px; margin: 15px 0; }
    </style>
</head>
<body>
    <div class="container">
        <div class="header">
            <h1>Account Status Update</h1>
        </div>
        <div class="content">
            <p>Hello ${user.fullName},</p>
            
            <p>Your account status for CPS Smart Central has been updated by <strong>${changedBy.fullName}</strong>.</p>
            
            <div class="status-box">
                <h2 style="margin: 0; color: ${isActive ? '#28a745' : '#dc3545'};">
                    ${isActive ? '✓ Account Activated' : '✗ Account Deactivated'}
                </h2>
            </div>
            
            ${isActive ? '''
            <div class="info">
                <strong>ℹ️ What this means:</strong>
                <ul>
                    <li>You can now log in to CPS Smart Central</li>
                    <li>All your previous data and settings are intact</li>
                    <li>You have full access to your assigned features</li>
                </ul>
            </div>
            
            <p>Welcome back! You can log in using your email and PIN.</p>
            ''' : '''
            <div class="info">
                <strong>ℹ️ What this means:</strong>
                <ul>
                    <li>You will not be able to log in to CPS Smart Central</li>
                    <li>Your data remains in the system</li>
                    <li>Contact your administrator if you believe this is an error</li>
                </ul>
            </div>
            
            <p>If you have any questions about this change, please contact your system administrator.</p>
            '''}
            
            <p>Best regards,<br>
            <strong>CPS Smart Central Team</strong></p>
        </div>
        <div class="footer">
            <p>This is an automated message from CPS Smart Central. Please do not reply to this email.</p>
            <p>&copy; ${DateTime.now().year} Canyon Protection Services (Pty) Ltd. All rights reserved.</p>
        </div>
    </div>
</body>
</html>
''';

      await emailService.sendEmail(
        to: user.email!,
        subject: subject,
        htmlBody: htmlBody,
      );
    } catch (e) {
      debugPrint('Error sending status change notification: $e');
      rethrow;
    }
  }

  /// Mark all undelivered messages to the current user as delivered
  /// This is called when user logs in (they're now online)
  Future<void> _markAllUndeliveredMessagesAsDelivered() async {
    try {
      final supabase = Supabase.instance.client;
      final authUser = supabase.auth.currentUser;
      final authUserId = authUser?.id;
      if (authUserId == null) return;

      final now = DateTime.now().toIso8601String();

      String? myUsersTableId;
      try {
        final byAuthId = await supabase
            .from('users')
            .select('id')
            .eq('auth_id', authUserId)
            .maybeSingle();
        if (byAuthId != null && byAuthId['id'] != null) {
          myUsersTableId = byAuthId['id'] as String;
        }
      } catch (_) {}

      if (myUsersTableId == null) {
        try {
          final byId = await supabase
              .from('users')
              .select('id')
              .eq('id', authUserId)
              .maybeSingle();
          if (byId != null && byId['id'] != null) {
            myUsersTableId = byId['id'] as String;
          }
        } catch (_) {}
      }

      if (myUsersTableId == null && authUser?.email != null) {
        try {
          final byEmail = await supabase
              .from('users')
              .select('id')
              .eq('email', authUser!.email!)
              .maybeSingle();
          if (byEmail != null && byEmail['id'] != null) {
            myUsersTableId = byEmail['id'] as String;
          }
        } catch (_) {}
      }

      if (myUsersTableId == null) return;

      await supabase
          .from('messages')
          .update({'delivered_at': now})
          .eq('receiver_id', myUsersTableId)
          .isFilter('delivered_at', null);

      if (kDebugMode) {
        debugPrint('Marked all undelivered messages as delivered for user: $myUsersTableId');
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error marking undelivered messages as delivered: $e');
      }
    }
  }
}

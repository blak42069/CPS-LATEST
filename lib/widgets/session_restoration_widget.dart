import 'package:flutter/foundation.dart' show kIsWeb, kDebugMode;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/auth_service.dart';
import '../services/session_persistence_service.dart';
import '../utils/platform_helper.dart';
import '../screens/home_screen.dart';
import '../widgets/loading_indicator.dart';

/// Widget that checks for existing session and auto-logs in users
/// 
/// Platform behavior:
/// - Web: Checks session but still shows login screen (user must manually log in)
/// - Mobile/Desktop: Auto-logs in if valid session exists
class SessionRestorationWidget extends StatefulWidget {
  final Widget child;

  const SessionRestorationWidget({
    super.key,
    required this.child,
  });

  @override
  State<SessionRestorationWidget> createState() =>
      _SessionRestorationWidgetState();
}

class _SessionRestorationWidgetState extends State<SessionRestorationWidget> {
  bool _isCheckingSession = true;

  @override
  void initState() {
    super.initState();
    _checkSession();
  }

  Future<void> _checkSession() async {
    // Get authService before async operations to avoid BuildContext issues
    if (!mounted) return;
    final authService = Provider.of<AuthService>(context, listen: false);
    
    try {
      final sessionService = SessionPersistenceService();
      final hasValidSession = await sessionService.hasValidSession();

      if (hasValidSession) {
        // Try to restore the session
        final userId = await sessionService.getSessionUserId();
        if (userId != null && mounted) {
          // Verify the user still exists and is valid
          final user = await authService.getCurrentUser(forceRefresh: true);
          
          if (user != null && user.id == userId && mounted) {
            // Valid session exists
            if (kDebugMode) {
              debugPrint('Valid session found, user: ${user.email}');
            }
            
            // Initialize chat services (Presence & Message Delivery)
            // This ensures messages are marked as delivered even if user is not on chat screen
            authService.initializeChatServices().catchError((Object e) {
              if (kDebugMode) {
                debugPrint('Failed to initialize chat services during restoration: $e');
              }
            });
            
            setState(() {
              _isCheckingSession = false;
            });

            // For mobile/desktop: Auto-login by navigating to home
            // For web: Stay on login screen but session is ready
            if (!kIsWeb && (PlatformHelper.isMobile || PlatformHelper.isDesktop)) {
              // Auto-login for mobile/desktop
              if (mounted) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted) {
                    Navigator.pushReplacement(
                      context,
                      MaterialPageRoute<void>(
                        builder: (context) => const HomeScreen(),
                      ),
                    );
                  }
                });
              }
            } else {
              // Web: Session exists but user still needs to see login screen
              // The login screen will handle auto-filling or auto-login
              // State already updated above
            }
            return;
          } else {
            // User doesn't exist or session is invalid
            if (kDebugMode) {
              debugPrint('Session user not found or invalid, clearing session');
            }
            await sessionService.clearSession();
          }
        }
      }

      // No valid session
      if (mounted) {
        setState(() {
          _isCheckingSession = false;
        });
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error checking session: $e');
      }
      if (mounted) {
        setState(() {
          _isCheckingSession = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isCheckingSession) {
      return const Scaffold(
        body: LoadingIndicator(message: 'Checking session...'),
      );
    }

    return widget.child;
  }
}


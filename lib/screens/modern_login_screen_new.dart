import 'dart:io' show Platform;
import 'dart:ui';
import 'package:flutter/foundation.dart' show kIsWeb, kDebugMode;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/auth_service.dart';
import '../models/user_model.dart';
import '../utils/constants.dart';
import '../widgets/johannesburg_clock.dart';
import '../widgets/forgot_password_dialog.dart';
import '../providers/theme_provider.dart';
import '../services/session_persistence_service.dart';
import 'home_screen.dart';
import 'request_access_screen.dart';

class ModernLoginScreen extends StatefulWidget {
  const ModernLoginScreen({super.key});

  @override
  State<ModernLoginScreen> createState() => _ModernLoginScreenState();
}

class _ModernLoginScreenState extends State<ModernLoginScreen>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _pinController = TextEditingController();
  bool _isLoading = false;
  String? _errorMessage;
  int _failedAttempts = 0;
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;
  final FocusNode _nameFocusNode = FocusNode();
  final FocusNode _pinFocusNode = FocusNode();
  late FocusNode _keyboardListenerFocusNode;
  bool _obscurePin = true;
  bool _rememberMe = false;
  static const String _rememberMeKey = 'remember_me_name';
  static const String _rememberMeEnabledKey = 'remember_me_enabled';

  @override
  void initState() {
    super.initState();
    _keyboardListenerFocusNode = FocusNode();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: const Interval(0.0, 0.65, curve: Curves.easeOut),
      ),
    );
    _slideAnimation =
        Tween<Offset>(begin: const Offset(0, 0.3), end: Offset.zero).animate(
          CurvedAnimation(
            parent: _animationController,
            curve: const Interval(0.0, 0.65, curve: Curves.easeOut),
          ),
        );
    _animationController.forward();
    _loadRememberedName();
    _checkAndRestoreSession();
  }

  /// Check for existing session and auto-login (especially for web reloads)
  Future<void> _checkAndRestoreSession() async {
    // Get services before async operations to avoid BuildContext issues
    if (!mounted) return;
    final authService = Provider.of<AuthService>(context, listen: false);
    
    try {
      final sessionService = SessionPersistenceService();
      final hasValidSession = await sessionService.hasValidSession();

      if (hasValidSession && mounted) {
        final userId = await sessionService.getSessionUserId();
        if (userId != null && mounted) {
          // Verify the user still exists
          final user = await authService.getCurrentUser(forceRefresh: true);
          
          if (user != null && user.id == userId && mounted) {
            // Valid session exists - auto-login
            if (kDebugMode) {
              debugPrint('Auto-logging in user from session: ${user.email}');
            }
            
            // Navigate to home screen immediately
            Navigator.pushReplacement(
              context,
              PageRouteBuilder<void>(
                pageBuilder: (context, animation, secondaryAnimation) =>
                    const HomeScreen(),
                transitionsBuilder:
                    (context, animation, secondaryAnimation, child) {
                  return FadeTransition(opacity: animation, child: child);
                },
                transitionDuration: const Duration(milliseconds: 300),
              ),
            );

            // Initialize theme from user preferences in background
            if (mounted) {
              final themeProvider = Provider.of<ThemeProvider>(
                context,
                listen: false,
              );
              themeProvider.initializeTheme(user.id).catchError((e) {
                // Ignore theme initialization errors
              });
            }
            return;
          } else {
            // User doesn't exist - clear invalid session
            await sessionService.clearSession();
          }
        }
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error checking session for auto-login: $e');
      }
      // Continue to show login screen if session check fails
    }
  }

  Future<void> _loadRememberedName() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final rememberMeEnabled = prefs.getBool(_rememberMeEnabledKey) ?? false;
      final savedName = prefs.getString(_rememberMeKey) ?? '';

      if (mounted) {
        setState(() {
          _rememberMe = rememberMeEnabled;
          if (rememberMeEnabled && savedName.isNotEmpty) {
            _nameController.text = savedName;
          }
        });
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error loading remembered name: $e');
      }
    }
  }

  Future<void> _saveRememberedName(String name) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (_rememberMe) {
        await prefs.setString(_rememberMeKey, name);
        await prefs.setBool(_rememberMeEnabledKey, true);
      } else {
        await prefs.remove(_rememberMeKey);
        await prefs.setBool(_rememberMeEnabledKey, false);
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error saving remembered name: $e');
      }
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _pinController.dispose();
    _animationController.dispose();
    _nameFocusNode.dispose();
    _pinFocusNode.dispose();
    _keyboardListenerFocusNode.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final authService = Provider.of<AuthService>(context, listen: false);
      final input = _nameController.text.trim();
      final pin = _pinController.text.trim();

      // Detect if input is an email or a name
      final isEmail = RegExp(r'^[^@]+@[^@]+\.[^@]+').hasMatch(input);

      UserModel? user;
      if (isEmail) {
        // Login with email
        user = await authService.signInWithEmailAndPassword(input, pin);
      } else {
        // Login with first and last name
        user = await authService.verifyUserPin(input, pin);
      }

      if (user == null) {
        setState(() {
          _errorMessage = 'User not found';
          _isLoading = false;
        });
        return;
      }

      // Ensure presence and delivery services start for all login paths
      try {
        await authService.initializeChatServices();
      } catch (_) {}

      // Save remembered name/email if Remember Me is checked (non-blocking)
      _saveRememberedName(input).catchError((e) {
        // Ignore errors in saving remembered name
      });

      // Navigate to home screen immediately with a fade transition
      if (mounted) {
        Navigator.pushReplacement(
          context,
          PageRouteBuilder<void>(
            pageBuilder: (context, animation, secondaryAnimation) =>
                const HomeScreen(),
            transitionsBuilder:
                (context, animation, secondaryAnimation, child) {
                  return FadeTransition(opacity: animation, child: child);
                },
            transitionDuration: const Duration(milliseconds: 300),
          ),
        );
      }

      // Initialize theme from user preferences in background (non-blocking)
      if (mounted) {
        final themeProvider = Provider.of<ThemeProvider>(
          context,
          listen: false,
        );
        themeProvider.initializeTheme(user.id).catchError((e) {
          // Ignore theme initialization errors
        });
      }
    } catch (e) {
      // Clean up error message
      String errorMessage = e.toString();
      if (errorMessage.startsWith('Exception: ')) {
        errorMessage = errorMessage.substring('Exception: '.length);
      }

      setState(() {
        _errorMessage = errorMessage;
        _failedAttempts++;
        _isLoading = false;
      });

      // Lock user out after 3 failed attempts
      if (_failedAttempts >= AppConstants.maxFailedAttempts) {
        setState(() {
          _errorMessage =
              'Too many failed attempts. Please try again later or contact an administrator.';
        });
      }
    }
  }

  void _appendPin(String digit) {
    if (_pinController.text.length < 4) {
      _pinController.text = _pinController.text + digit;
      // Don't validate here - let the form validate when user tries to login
      // This prevents unnecessary rebuilds that cause focus loss

      // Ensure keyboard listener maintains focus after appending
      Future.microtask(() {
        _keyboardListenerFocusNode.requestFocus();
      });
    }
  }

  void _deletePin() {
    if (_pinController.text.isNotEmpty) {
      _pinController.text = _pinController.text.substring(
        0,
        _pinController.text.length - 1,
      );
      // Ensure keyboard listener maintains focus after deletion
      Future.microtask(() {
        _keyboardListenerFocusNode.requestFocus();
      });
    }
  }

  // Note: _togglePinVisibility is now implemented inline in the UI

  Widget _buildPinDots() {
    // Show dots for PIN
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(4, (index) {
        bool isFilled = index < _pinController.text.length;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          margin: const EdgeInsets.symmetric(horizontal: 14),
          width: isFilled ? 28 : 26,
          height: isFilled ? 28 : 26,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isFilled
                ? AppConstants.accentColor
                : Colors.white.withValues(alpha: 40),
            border: Border.all(
              color: isFilled
                  ? AppConstants.accentColor
                  : Colors.white.withValues(alpha: 100),
              width: 2,
            ),
            boxShadow: isFilled
                ? [
                    BoxShadow(
                      color: AppConstants.accentColor.withValues(alpha: 128),
                      blurRadius: 8,
                      spreadRadius: 1,
                    ),
                  ]
                : null,
          ),
        );
      }),
    );
  }

  Widget _buildNumericKeypad() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _buildKeypadButton('1'),
              _buildKeypadButton('2'),
              _buildKeypadButton('3'),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _buildKeypadButton('4'),
              _buildKeypadButton('5'),
              _buildKeypadButton('6'),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _buildKeypadButton('7'),
              _buildKeypadButton('8'),
              _buildKeypadButton('9'),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _buildKeypadButton('', isEnabled: false),
              _buildKeypadButton('0'),
              _buildKeypadButton('⌫', isDelete: true),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildKeypadButton(
    String digit, {
    bool isDelete = false,
    bool isEnabled = true,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: isEnabled
            ? () {
                if (isDelete) {
                  _deletePin();
                } else {
                  _appendPin(digit);
                }
              }
            : null,
        borderRadius: BorderRadius.circular(35),
        splashColor: Colors.transparent,
        highlightColor: Colors.transparent,
        child: Container(
          width: 60,
          height: 60,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.transparent,
            border: Border.all(
              color: isEnabled
                  ? Colors.white.withValues(alpha: 60)
                  : Colors.transparent,
              width: 2,
            ),
            boxShadow: isEnabled
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 40),
                      blurRadius: 8,
                      spreadRadius: 1,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Center(
            child: isDelete
                ? Icon(Icons.backspace_rounded, color: Colors.white, size: 20)
                : Text(
                    digit,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
          ),
        ),
      ),
    );
  }

  // Handle keyboard events
  void _handleKeyEvent(KeyEvent event) {
    if (event is KeyDownEvent) {
      // Don't intercept keyboard events if a text field has focus
      // This allows normal text editing in username and PIN fields
      if (_nameFocusNode.hasFocus || _pinFocusNode.hasFocus) {
        // Only handle Enter key when text fields have focus
        if (event.logicalKey == LogicalKeyboardKey.enter ||
            event.logicalKey == LogicalKeyboardKey.numpadEnter) {
          if (!_isLoading && _formKey.currentState?.validate() == true) {
            _login();
          }
        }
        return;
      }

      bool handled = false;

      // Handle numeric keys for PIN entry (only when keyboard listener has focus)
      if (event.logicalKey == LogicalKeyboardKey.digit0 ||
          event.logicalKey == LogicalKeyboardKey.numpad0) {
        _appendPin('0');
        handled = true;
      } else if (event.logicalKey == LogicalKeyboardKey.digit1 ||
          event.logicalKey == LogicalKeyboardKey.numpad1) {
        _appendPin('1');
        handled = true;
      } else if (event.logicalKey == LogicalKeyboardKey.digit2 ||
          event.logicalKey == LogicalKeyboardKey.numpad2) {
        _appendPin('2');
        handled = true;
      } else if (event.logicalKey == LogicalKeyboardKey.digit3 ||
          event.logicalKey == LogicalKeyboardKey.numpad3) {
        _appendPin('3');
        handled = true;
      } else if (event.logicalKey == LogicalKeyboardKey.digit4 ||
          event.logicalKey == LogicalKeyboardKey.numpad4) {
        _appendPin('4');
        handled = true;
      } else if (event.logicalKey == LogicalKeyboardKey.digit5 ||
          event.logicalKey == LogicalKeyboardKey.numpad5) {
        _appendPin('5');
        handled = true;
      } else if (event.logicalKey == LogicalKeyboardKey.digit6 ||
          event.logicalKey == LogicalKeyboardKey.numpad6) {
        _appendPin('6');
        handled = true;
      } else if (event.logicalKey == LogicalKeyboardKey.digit7 ||
          event.logicalKey == LogicalKeyboardKey.numpad7) {
        _appendPin('7');
        handled = true;
      } else if (event.logicalKey == LogicalKeyboardKey.digit8 ||
          event.logicalKey == LogicalKeyboardKey.numpad8) {
        _appendPin('8');
        handled = true;
      } else if (event.logicalKey == LogicalKeyboardKey.digit9 ||
          event.logicalKey == LogicalKeyboardKey.numpad9) {
        _appendPin('9');
        handled = true;
      } else if (event.logicalKey == LogicalKeyboardKey.backspace) {
        _deletePin();
        handled = true;
      } else if (event.logicalKey == LogicalKeyboardKey.enter ||
          event.logicalKey == LogicalKeyboardKey.numpadEnter) {
        // Only trigger login if not already loading and form is valid
        if (!_isLoading && _formKey.currentState?.validate() == true) {
          _login();
        }
        handled = true;
      }

      // Keep focus on keyboard listener if event was handled
      if (handled) {
        Future.microtask(() {
          _keyboardListenerFocusNode.requestFocus();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: KeyboardListener(
        focusNode: _keyboardListenerFocusNode,
        autofocus: false,
        onKeyEvent: _handleKeyEvent,
        child: Container(
          decoration: BoxDecoration(
            image: DecorationImage(
              image: AssetImage(AppConstants.coverPath),
              fit: BoxFit.cover,
              alignment: const Alignment(
                -0.3,
                0,
              ), // Positioning the "C" at the green marked area
              colorFilter: ColorFilter.mode(
                Colors.black.withAlpha(150),
                BlendMode.darken,
              ),
            ),
          ),
          child: Stack(
            children: [
              // Clock in top-right corner - only show on web and Windows (not Android)
              if (kIsWeb || (!kIsWeb && !Platform.isAndroid))
                Positioned(
                  top: 20,
                  right: 20,
                  child: const JohannesburgClock(
                    fontSize: 48,
                    showBackground: true,
                  ),
                ),

              // Calendar removed to fix layout issues

              // Main content
              SafeArea(
                child: Center(
                  child: FadeTransition(
                    opacity: _fadeAnimation,
                    child: SlideTransition(
                      position: _slideAnimation,
                      child: ScrollConfiguration(
                        behavior: ScrollConfiguration.of(
                          context,
                        ).copyWith(scrollbars: false),
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              // Logo with glow effect
                              Container(
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.white.withValues(
                                        alpha: 0.2,
                                      ),
                                      blurRadius: 30,
                                      spreadRadius: 5,
                                    ),
                                  ],
                                ),
                                child: Hero(
                                  tag: 'logo',
                                  child: Image.asset(
                                    AppConstants.companyLogoPath,
                                    height: 70,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 16),

                              // Glassmorphism card with responsive width
                              LayoutBuilder(
                                builder: (context, constraints) {
                                  final screenWidth = MediaQuery.of(context).size.width;
                                  // Use responsive width: fixed for large screens, percentage for small screens
                                  final cardWidth = screenWidth > 600
                                      ? 380.0
                                      : (screenWidth * 0.9).clamp(280.0, 380.0);
                                  
                                  return SizedBox(
                                    width: cardWidth,
                                    child: ClipRRect(
                                  borderRadius: BorderRadius.circular(18),
                                  child: BackdropFilter(
                                    filter: ImageFilter.blur(
                                      sigmaX: 10,
                                      sigmaY: 10,
                                    ),
                                    child: Container(
                                      padding: const EdgeInsets.all(18),
                                      decoration: BoxDecoration(
                                        color: Colors.white.withValues(
                                          alpha: 0.15,
                                        ),
                                        borderRadius: BorderRadius.circular(16),
                                        border: Border.all(
                                          color: Colors.white.withValues(
                                            alpha: 0.77,
                                          ), // Match PIN field border
                                          width: 1.5,
                                        ),
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.black.withValues(
                                              alpha: 0.1,
                                            ),
                                            blurRadius: 10,
                                            spreadRadius: 1,
                                          ),
                                        ],
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          const Text(
                                            'Welcome Back',
                                            style: TextStyle(
                                              fontSize: 20,
                                              fontWeight: FontWeight.bold,
                                              color: Colors.white,
                                            ),
                                            textAlign: TextAlign.center,
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            'Sign in to continue',
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: Colors.white.withValues(
                                                alpha: 0.8,
                                              ),
                                            ),
                                            textAlign: TextAlign.center,
                                          ),
                                          const SizedBox(height: 12),

                                          if (_errorMessage != null) ...[
                                            Container(
                                              padding: const EdgeInsets.all(10),
                                              decoration: BoxDecoration(
                                                color: AppConstants.errorColor
                                                    .withValues(alpha: 0.2),
                                                borderRadius:
                                                    BorderRadius.circular(10),
                                                border: Border.all(
                                                  color: AppConstants.errorColor
                                                      .withValues(alpha: 0.5),
                                                ),
                                              ),
                                              child: Text(
                                                _errorMessage!,
                                                style: TextStyle(
                                                  color: Colors.white
                                                      .withValues(alpha: 0.9),
                                                  fontWeight: FontWeight.w500,
                                                  fontSize: 12,
                                                ),
                                                textAlign: TextAlign.center,
                                              ),
                                            ),
                                            const SizedBox(height: 12),
                                          ],

                                          Form(
                                            key: _formKey,
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.stretch,
                                              children: [
                                                // Email or Name field with modern design
                                                TextFormField(
                                                  key: const Key('login_name_field'),
                                                  controller: _nameController,
                                                  focusNode: _nameFocusNode,
                                                  textInputAction: TextInputAction.next,
                                                  autofillHints: const [AutofillHints.username, AutofillHints.email],
                                                  style: const TextStyle(
                                                    color: Colors.white,
                                                  ),
                                                  decoration: InputDecoration(
                                                    labelText:
                                                        'Email or First & Last Name',
                                                    hintText:
                                                        'Enter email or name',
                                                    labelStyle: TextStyle(
                                                      color: Colors.white
                                                          .withValues(
                                                            alpha: 0.8,
                                                          ),
                                                    ),
                                                    hintStyle: TextStyle(
                                                      color: Colors.white
                                                          .withValues(
                                                            alpha: 0.5,
                                                          ),
                                                    ),
                                                    prefixIcon: const Icon(
                                                      Icons.person_outline,
                                                      color: Colors.white70,
                                                    ),
                                                    enabledBorder: OutlineInputBorder(
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            12,
                                                          ),
                                                      borderSide: BorderSide(
                                                        color: Colors.white
                                                            .withValues(
                                                              alpha: 0.77,
                                                            ), // Match PIN border
                                                        width: 1.5,
                                                      ),
                                                    ),
                                                    focusedBorder:
                                                        OutlineInputBorder(
                                                          borderRadius:
                                                              BorderRadius.circular(
                                                                12,
                                                              ),
                                                          borderSide:
                                                              const BorderSide(
                                                                color: Colors
                                                                    .white,
                                                                width: 2,
                                                              ),
                                                        ),
                                                    errorBorder: OutlineInputBorder(
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            12,
                                                          ),
                                                      borderSide: BorderSide(
                                                        color: AppConstants
                                                            .errorColor,
                                                      ),
                                                    ),
                                                    filled: true,
                                                    fillColor: Colors.black
                                                        .withValues(
                                                          alpha: 0.3,
                                                        ), // Match PIN background
                                                    hoverColor:
                                                        Colors.transparent,
                                                  ),
                                                  validator: (value) {
                                                    if (value == null ||
                                                        value.isEmpty) {
                                                      return 'Please enter your email or name';
                                                    }
                                                    // Check if it's an email or a name
                                                    final isEmail = RegExp(
                                                      r'^[^@]+@[^@]+\.[^@]+',
                                                    ).hasMatch(value);
                                                    // Name can be single word or multiple words (verifyUserPin handles both)
                                                    final isName = value
                                                        .trim()
                                                        .isNotEmpty;

                                                    if (!isEmail && !isName) {
                                                      return 'Please enter a valid email or name';
                                                    }
                                                    return null;
                                                  },
                                                ),
                                                const SizedBox(height: 12),

                                                // Remember Me checkbox
                                                Row(
                                                  children: [
                                                    Checkbox(
                                                      value: _rememberMe,
                                                      onChanged: (value) {
                                                        setState(() {
                                                          _rememberMe =
                                                              value ?? false;
                                                        });
                                                      },
                                                      fillColor:
                                                          WidgetStateProperty.all(
                                                            Colors.white
                                                                .withValues(
                                                                  alpha: 0.3,
                                                                ),
                                                          ),
                                                      checkColor: Colors.white,
                                                      side: BorderSide(
                                                        color: Colors.white
                                                            .withValues(
                                                              alpha: 0.5,
                                                            ),
                                                      ),
                                                    ),
                                                    const Text(
                                                      'Remember Me',
                                                      style: TextStyle(
                                                        color: Colors.white,
                                                        fontSize: 12,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                                const SizedBox(height: 12),

                                                // PIN field with improved styling
                                                TextFormField(
                                                  key: const Key('login_pin_field'),
                                                  controller: _pinController,
                                                  focusNode: _pinFocusNode,
                                                  obscureText: _obscurePin,
                                                  textInputAction: TextInputAction.done,
                                                  autofillHints: const [AutofillHints.password],
                                                  keyboardType: TextInputType.number,
                                                  style: const TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 18,
                                                    letterSpacing:
                                                        4, // Add spacing for better readability
                                                  ),
                                                  decoration: InputDecoration(
                                                    labelText: 'PIN',
                                                    labelStyle: TextStyle(
                                                      color: Colors.white
                                                          .withValues(
                                                            alpha: 0.8,
                                                          ),
                                                      fontWeight:
                                                          FontWeight.w500,
                                                    ),
                                                    prefixIcon: const Icon(
                                                      Icons.pin_outlined,
                                                      color: Colors.white70,
                                                    ),
                                                    suffixIcon: IconButton(
                                                      icon: Icon(
                                                        _obscurePin
                                                            ? Icons
                                                                  .visibility_off
                                                            : Icons.visibility,
                                                        color: Colors.white,
                                                      ),
                                                      onPressed: () {
                                                        setState(() {
                                                          _obscurePin =
                                                              !_obscurePin;
                                                          // Request focus to ensure the field is still active
                                                          _pinFocusNode
                                                              .requestFocus();
                                                        });
                                                      },
                                                      tooltip: _obscurePin
                                                          ? 'Show PIN'
                                                          : 'Hide PIN',
                                                    ),
                                                    filled: true,
                                                    fillColor: Colors.black
                                                        .withValues(
                                                          alpha: 0.3,
                                                        ), // Match email field
                                                    enabledBorder: OutlineInputBorder(
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            12,
                                                          ),
                                                      borderSide: BorderSide(
                                                        color: Colors.white
                                                            .withValues(
                                                              alpha: 0.77,
                                                            ), // Match email field
                                                        width: 1.5,
                                                      ),
                                                    ),
                                                    focusedBorder:
                                                        OutlineInputBorder(
                                                          borderRadius:
                                                              BorderRadius.circular(
                                                                12,
                                                              ),
                                                          borderSide:
                                                              const BorderSide(
                                                                color: Colors
                                                                    .white,
                                                                width: 2,
                                                              ),
                                                        ),
                                                    errorBorder: OutlineInputBorder(
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            12,
                                                          ),
                                                      borderSide: BorderSide(
                                                        color: AppConstants
                                                            .errorColor,
                                                      ),
                                                    ),
                                                    hoverColor:
                                                        Colors.transparent,
                                                  ),
                                                  maxLength: 4,
                                                  validator: (value) {
                                                    if (value == null ||
                                                        value.isEmpty) {
                                                      return 'Please enter your PIN';
                                                    }
                                                    if (value.length != 4) {
                                                      return 'PIN must be 4 digits';
                                                    }
                                                    return null;
                                                  },
                                                ),

                                                // Keep PIN dots visualization for visual feedback
                                                Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    const SizedBox(height: 8),
                                                    _buildPinDots(),
                                                    const SizedBox(height: 2),
                                                    if (_pinController
                                                                .text
                                                                .length !=
                                                            4 &&
                                                        _pinController
                                                            .text
                                                            .isNotEmpty)
                                                      Center(
                                                        child: Text(
                                                          'Please enter a 4-digit PIN',
                                                          style: TextStyle(
                                                            color: AppConstants
                                                                .errorColor
                                                                .withValues(
                                                                  alpha: 0.9,
                                                                ),
                                                            fontSize: 10,
                                                          ),
                                                        ),
                                                      ),
                                                  ],
                                                ),
                                                const SizedBox(height: 8),

                                                // Numeric keypad for PIN entry
                                                _buildNumericKeypad(),
                                                const SizedBox(height: 8),

                                                // Forgot PIN button
                                                Center(
                                                  child: TextButton(
                                                    onPressed: () {
                                                      showDialog<void>(
                                                        context: context,
                                                        builder: (context) =>
                                                            ForgotPasswordDialog(
                                                              onResetPassword: (email) async {
                                                                final authService =
                                                                    Provider.of<
                                                                      AuthService
                                                                    >(
                                                                      context,
                                                                      listen:
                                                                          false,
                                                                    );
                                                                await authService
                                                                    .requestPinReset(
                                                                      email,
                                                                    );
                                                              },
                                                            ),
                                                      );
                                                    },
                                                    child: const Text(
                                                      'Forgot PIN?',
                                                      style: TextStyle(
                                                        color: Colors.white,
                                                        fontSize: 10,
                                                        decoration:
                                                            TextDecoration
                                                                .underline,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(height: 8),

                                                // Login button with improved styling
                                                Container(
                                                        width: double.infinity,
                                                        height:
                                                            48, // Fixed height for better visibility
                                                        decoration: BoxDecoration(
                                                          borderRadius:
                                                              BorderRadius.circular(
                                                                12,
                                                              ),
                                                          gradient:
                                                              const LinearGradient(
                                                                colors: [
                                                                  Color(
                                                                    0xFFEB8937,
                                                                  ), // Orange
                                                                  Color(
                                                                    0xFFC44C27,
                                                                  ), // Red
                                                                ],
                                                                begin: Alignment
                                                                    .centerLeft,
                                                                end: Alignment
                                                                    .centerRight,
                                                              ),
                                                          boxShadow: [
                                                            BoxShadow(
                                                              color: Colors
                                                                  .black
                                                                  .withValues(
                                                                    alpha: 77,
                                                                  ), // 0.3 opacity
                                                              blurRadius: 8,
                                                              offset:
                                                                  const Offset(
                                                                    0,
                                                                    4,
                                                                  ),
                                                            ),
                                                          ],
                                                        ),
                                                        child: Material(
                                                          color: Colors
                                                              .transparent,
                                                          child: InkWell(
                                                            onTap: _isLoading ? null : _login,
                                                            borderRadius:
                                                                BorderRadius.circular(
                                                                  12,
                                                                ),
                                                            child: Opacity(
                                                              opacity: _isLoading ? 0.6 : 1.0,
                                                              child: Center(
                                                                child: Row(
                                                                  mainAxisSize:
                                                                      MainAxisSize
                                                                          .min,
                                                                  children: [
                                                                    const Icon(
                                                                      Icons
                                                                          .login_rounded,
                                                                      color: Colors
                                                                          .white,
                                                                      size: 18,
                                                                    ),
                                                                    const SizedBox(
                                                                      width: 8,
                                                                    ),
                                                                    const Text(
                                                                      'LOGIN',
                                                                      style: TextStyle(
                                                                        color: Colors
                                                                            .white,
                                                                        fontSize:
                                                                            14,
                                                                        fontWeight:
                                                                            FontWeight
                                                                                .bold,
                                                                        letterSpacing:
                                                                            1,
                                                                      ),
                                                                    ),
                                                                  ],
                                                                ),
                                                              ),
                                                            ),
                                                          ),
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
                              );
                            },
                          ),
                              const SizedBox(height: 10),

                              // Request Access button with responsive width
                              LayoutBuilder(
                                builder: (context, constraints) {
                                  final screenWidth = MediaQuery.of(context).size.width;
                                  // Use responsive width: fixed for large screens, percentage for small screens
                                  final buttonWidth = screenWidth > 600
                                      ? 380.0
                                      : (screenWidth * 0.9).clamp(280.0, 380.0);
                                  
                                  return SizedBox(
                                    width: buttonWidth,
                                    child: TextButton.icon(
                                  onPressed: () {
                                    Navigator.push<void>(
                                      context,
                                      MaterialPageRoute<void>(
                                        builder: (context) =>
                                            const RequestAccessScreen(),
                                      ),
                                    );
                                  },
                                  icon: const Icon(
                                    Icons.person_add,
                                    color: Colors.white,
                                    size: 18,
                                  ),
                                  label: const Text(
                                    'Request Access',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w500,
                                      fontSize: 12,
                                    ),
                                  ),
                                  style: TextButton.styleFrom(
                                    backgroundColor: Colors.white.withValues(
                                      alpha: 0.1,
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 10,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                      side: BorderSide(
                                        color: Colors.white.withValues(
                                          alpha: 0.77,
                                        ), // Match PIN field border
                                        width: 1.5,
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),

              // Version number at bottom
              Positioned(
                bottom: 16,
                left: 0,
                right: 0,
                child: Center(
                  child: Text(
                    'Version ${AppConstants.appVersion} (Build ${AppConstants.appBuildNumber})',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.5),
                      fontSize: 11,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

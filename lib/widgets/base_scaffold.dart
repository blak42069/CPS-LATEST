import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/user_model.dart';
import '../services/auth_service.dart';
import 'app_drawer.dart';
import 'home_button.dart';
import 'navigation_app_bar.dart';
import 'cps_loading_screen.dart';
import 'global_chat_button.dart';
import 'expressive_navigation_rail.dart';

/// A base scaffold that includes the app drawer and ensures consistent navigation
/// throughout the app.
class BaseScaffold extends StatefulWidget {
  final String title;
  final Widget body;
  final List<Widget>? actions;
  final Widget? floatingActionButton;
  final FloatingActionButtonLocation? floatingActionButtonLocation;
  final PreferredSizeWidget? bottom;
  final String currentScreen;
  final bool automaticallyImplyLeading;
  final Color? backgroundColor;
  final double? elevation;
  final bool showHomeButton;

  const BaseScaffold({
    super.key,
    required this.title,
    required this.body,
    this.actions,
    this.floatingActionButton,
    this.floatingActionButtonLocation,
    this.bottom,
    this.currentScreen = 'home',
    this.automaticallyImplyLeading = true,
    this.backgroundColor,
    this.elevation,
    this.showHomeButton = true,
  });

  @override
  State<BaseScaffold> createState() => _BaseScaffoldState();
}

class _BaseScaffoldState extends State<BaseScaffold> {
  UserModel? _currentUser;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadCurrentUser();
  }

  Future<void> _loadCurrentUser() async {
    try {
      final authService = Provider.of<AuthService>(context, listen: false);
      final user = await authService.getCurrentUser();

      if (mounted) {
        setState(() {
          _currentUser = user;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: NavigationAppBar(
        title: widget.title,
        actions: widget.actions,
        bottom: widget.bottom,
        automaticallyImplyLeading: widget.automaticallyImplyLeading,
        backgroundColor: widget.backgroundColor,
        elevation: widget.elevation,
        currentScreen: widget.currentScreen,
      ),
      drawer: AppDrawer(
        currentUser: _currentUser,
        currentScreen: widget.currentScreen,
      ),
      body: _isLoading
          ? const CPSLoadingScreen()
          : Stack(
              children: [
                widget.body,
                if (widget.showHomeButton && widget.currentScreen != 'home')
                  const HomeButton(),
                // Global chat button - only show for authenticated users
                if (_currentUser != null) const GlobalChatButton(),
              ],
            ),
      floatingActionButton: widget.floatingActionButton,
      floatingActionButtonLocation: widget.floatingActionButtonLocation,
    );
  }
}

/// A global key to access the scaffold state from anywhere in the app
/// This allows opening the drawer from any screen
final GlobalKey<ScaffoldState> scaffoldKey = GlobalKey<ScaffoldState>();

/// A base scaffold that uses the global key to allow opening the drawer from anywhere
class GlobalBaseScaffold extends StatefulWidget {
  final String title;
  final Widget body;
  final List<Widget>? actions;
  final Widget? floatingActionButton;
  final FloatingActionButtonLocation? floatingActionButtonLocation;
  final PreferredSizeWidget? bottom;
  final String currentScreen;
  final bool automaticallyImplyLeading;
  final Color? backgroundColor;
  final double? elevation;
  final bool showHomeButton;

  const GlobalBaseScaffold({
    super.key,
    required this.title,
    required this.body,
    this.actions,
    this.floatingActionButton,
    this.floatingActionButtonLocation,
    this.bottom,
    this.currentScreen = 'home',
    this.automaticallyImplyLeading = true,
    this.backgroundColor,
    this.elevation,
    this.showHomeButton = true,
  });

  @override
  State<GlobalBaseScaffold> createState() => _GlobalBaseScaffoldState();
}

class _GlobalBaseScaffoldState extends State<GlobalBaseScaffold> {
  UserModel? _currentUser;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadCurrentUser();
  }

  Future<void> _loadCurrentUser() async {
    try {
      final authService = Provider.of<AuthService>(context, listen: false);
      final user = await authService.getCurrentUser();

      if (mounted) {
        setState(() {
          _currentUser = user;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: scaffoldKey,
      appBar: NavigationAppBar(
        title: widget.title,
        actions: widget.actions,
        bottom: widget.bottom,
        automaticallyImplyLeading:
            false, // No drawer button needed with Navigation Rail
        backgroundColor: widget.backgroundColor,
        elevation: widget.elevation,
        currentScreen: widget.currentScreen,
      ),
      body: _isLoading
          ? const CPSLoadingScreen()
          : ExpressiveNavigationRail(
              currentUser: _currentUser,
              currentScreen: widget.currentScreen,
              child: Stack(
                children: [
                  widget.body,
                  if (widget.showHomeButton && widget.currentScreen != 'home')
                    const HomeButton(),
                  // Global chat button - only show for authenticated users
                  if (_currentUser != null) const GlobalChatButton(),
                ],
              ),
            ),
      floatingActionButton: widget.floatingActionButton,
      floatingActionButtonLocation: widget.floatingActionButtonLocation,
    );
  }
}

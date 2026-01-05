import 'package:flutter/material.dart';

/// Utility to ensure a user with full name 'admin' and pin '12345' exists in local storage.
/// NOTE: This is now a no-op since ensureJeanBurgerAdmin() in main.dart handles admin user creation.
/// Keeping this for backward compatibility.
Future<void> ensureAdminUserExists() async {
  // Admin user creation is now handled by ensureJeanBurgerAdmin() in main.dart
  // This function is kept for backward compatibility but does nothing
  debugPrint(
    'ensureAdminUserExists called - admin user creation is handled in main.dart',
  );
}

/// Standalone widget to call the utility on app startup
class EnsureAdminUserWidget extends StatefulWidget {
  final Widget child;
  const EnsureAdminUserWidget({required this.child, super.key});
  @override
  State<EnsureAdminUserWidget> createState() => _EnsureAdminUserWidgetState();
}

class _EnsureAdminUserWidgetState extends State<EnsureAdminUserWidget> {
  @override
  void initState() {
    super.initState();
    ensureAdminUserExists();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

// To use: Wrap your MaterialApp with EnsureAdminUserWidget in main.dart
// Example:
// void main() {
//   runApp(EnsureAdminUserWidget(child: MyApp()));
// }

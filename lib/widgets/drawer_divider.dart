import 'package:flutter/material.dart';

/// A reusable divider for the app drawer
class DrawerDivider extends StatelessWidget {
  const DrawerDivider({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 12,
      ), // Reduced from 16 to 12
      height: 2,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Colors.white.withValues(alpha: 26), // 0.1 opacity
            Colors.white.withValues(alpha: 77), // 0.3 opacity
            Colors.white.withValues(alpha: 26), // 0.1 opacity
          ],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 51), // 0.2 opacity
            blurRadius: 2,
            spreadRadius: 0,
          ),
        ],
      ),
    );
  }
}

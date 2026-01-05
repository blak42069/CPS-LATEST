import 'package:flutter/material.dart';
import '../utils/constants.dart';

/// A reusable menu item for the app drawer
class DrawerMenuItem extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color iconColor;
  final bool isSelected;
  final VoidCallback onTap;
  final double verticalPadding;

  const DrawerMenuItem({
    super.key,
    required this.title,
    required this.icon,
    required this.iconColor,
    required this.isSelected,
    required this.onTap,
    this.verticalPadding = 6.0, // Reduced from 8.0 to make menu more compact
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: EdgeInsets.symmetric(horizontal: 16, vertical: verticalPadding),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: isSelected
            ? AppConstants.primaryColor.withValues(
                alpha: 102,
              ) // More visible when selected
            : Colors.black.withValues(
                alpha: 102,
              ), // Dark background when not selected
        border: Border.all(
          color: isSelected
              ? AppConstants.primaryColor.withValues(alpha: 102) // 0.4 opacity
              : Colors.white.withValues(alpha: 38), // 0.15 opacity
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 51), // 0.2 opacity
            blurRadius: 4,
            spreadRadius: 1,
          ),
        ],
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 6,
        ), // Reduced from 8 to 6
        leading: Icon(
          icon,
          color: iconColor,
          size: 28, // Slightly reduced from 30
        ),
        title: Text(
          title,
          style: TextStyle(
            color: Colors.white,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
            fontSize: 17, // Slightly reduced from 18
          ),
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        onTap: onTap,
      ),
    );
  }
}

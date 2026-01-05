import 'package:flutter/material.dart';
import '../utils/constants.dart';
import 'base_scaffold.dart';

/// A button that opens the app drawer from anywhere in the app
class GlobalDrawerButton extends StatelessWidget {
  final Color? color;
  final double size;
  final EdgeInsetsGeometry padding;

  const GlobalDrawerButton({
    super.key,
    this.color,
    this.size = 24.0,
    this.padding = const EdgeInsets.all(8.0),
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: IconButton(
        icon: Icon(
          Icons.menu,
          color: color ?? AppConstants.primaryColor,
          size: size,
        ),
        onPressed: () {
          // Open the drawer using the global scaffold key
          if (scaffoldKey.currentState != null) {
            scaffoldKey.currentState!.openDrawer();
          } else {
            // Fallback if the global key is not available
            Scaffold.of(context).openDrawer();
          }
        },
        tooltip: 'Menu',
      ),
    );
  }
}

/// A floating drawer button that can be positioned anywhere on the screen
class FloatingDrawerButton extends StatelessWidget {
  final double size;
  final EdgeInsetsGeometry margin;

  const FloatingDrawerButton({
    super.key,
    this.size = 56.0,
    this.margin = const EdgeInsets.all(16.0),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin,
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppConstants.primaryColor,
        borderRadius: const BorderRadius.only(
          topRight: Radius.circular(8),
          bottomRight: Radius.circular(8),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 51),
            blurRadius: 4,
            spreadRadius: 1,
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            // Open the drawer using the global scaffold key
            if (scaffoldKey.currentState != null) {
              scaffoldKey.currentState!.openDrawer();
            } else {
              // Fallback if the global key is not available
              Scaffold.of(context).openDrawer();
            }
          },
          child: const Icon(Icons.menu, color: Colors.white),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'cps_loading_screen.dart';

/// Custom loading indicator that uses the unified CPS loading screen design
class CustomLoadingIndicator extends StatelessWidget {
  final String? message;
  final double size;
  final Color? color;

  const CustomLoadingIndicator({
    super.key,
    this.message,
    this.size = 50.0,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return CPSLoadingScreen(message: message, showFullScreen: true);
  }
}

import 'package:flutter/material.dart';
import 'cps_loading_screen.dart';

/// Loading indicator that uses the unified CPS loading screen design
class LoadingIndicator extends StatelessWidget {
  final String? message;
  final double size;
  final Color? color;

  const LoadingIndicator({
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

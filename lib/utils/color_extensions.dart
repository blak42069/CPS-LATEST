import 'package:flutter/material.dart';

/// Extension methods for Color class
extension ColorExtensions on Color {
  /// Creates a new color with the given alpha value
  Color withValues({required double alpha}) {
    return Color.fromARGB(
      (alpha * 255).round(),
      (r * 255).round(),
      (g * 255).round(),
      (b * 255).round(),
    );
  }
}

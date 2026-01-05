import 'package:flutter/material.dart';
import 'package:cps_quote_invoice/utils/constants.dart';

/// A widget that displays the company logo with a fallback mechanism.
/// If the primary logo path fails to load, it will try the fallback path.
class CompanyLogo extends StatelessWidget {
  /// The height of the logo.
  final double height;

  /// Whether to show a glow effect around the logo.
  final bool showGlow;

  /// The color of the glow effect.
  final Color? glowColor;

  /// The blur radius of the glow effect.
  final double glowBlurRadius;

  /// The spread radius of the glow effect.
  final double glowSpreadRadius;

  /// Creates a CompanyLogo widget.
  const CompanyLogo({
    super.key,
    required this.height,
    this.showGlow = false,
    this.glowColor,
    this.glowBlurRadius = 30,
    this.glowSpreadRadius = 5,
  });

  @override
  Widget build(BuildContext context) {
    Widget logoWidget = Image.asset(
      'assets/logo/thecpslogo.png', // Use direct path instead of constant
      height: height,
      errorBuilder: (context, error, stackTrace) {
        // If the primary logo fails to load, try the fallback
        return Image.asset(
          AppConstants.companyLogoPathFallback,
          height: height,
          errorBuilder: (context, error, stackTrace) {
            // If both logos fail to load, show a placeholder
            return Container(
              height: height,
              width: height * 1.5, // Approximate aspect ratio
              color: Colors.grey.shade200,
              child: Center(
                child: Icon(
                  Icons.image_not_supported,
                  size: height * 0.5,
                  color: Colors.grey.shade600,
                ),
              ),
            );
          },
        );
      },
    );

    // Apply glow effect if requested
    if (showGlow) {
      return Container(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: glowColor ?? Colors.white.withValues(alpha: 0.2),
              blurRadius: glowBlurRadius,
              spreadRadius: glowSpreadRadius,
            ),
          ],
        ),
        child: logoWidget,
      );
    }

    return logoWidget;
  }
}

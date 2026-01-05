import 'package:flutter/material.dart';
import '../utils/constants.dart';

/// Unified CPS loading screen that matches the initial splash screen design
/// This widget displays the CPS logo, "Smart Central" text, and an orange spinner
class CPSLoadingScreen extends StatefulWidget {
  final String? message;
  final bool showFullScreen;
  final Color? backgroundColor;

  const CPSLoadingScreen({
    super.key,
    this.message,
    this.showFullScreen = true,
    this.backgroundColor,
  });

  @override
  State<CPSLoadingScreen> createState() => _CPSLoadingScreenState();
}

class _CPSLoadingScreenState extends State<CPSLoadingScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _breatheController;
  late Animation<double> _breatheAnimation;

  @override
  void initState() {
    super.initState();
    _breatheController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    )..repeat(reverse: true);

    _breatheAnimation = Tween<double>(begin: 0.7, end: 1.0).animate(
      CurvedAnimation(parent: _breatheController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _breatheController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final backgroundColor = widget.backgroundColor ?? const Color(0xFF303030);

    final content = Column(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        // Logo with breathe animation
        AnimatedBuilder(
          animation: _breatheAnimation,
          builder: (context, child) {
            return Transform.scale(
              scale: _breatheAnimation.value,
              child: Opacity(
                opacity: _breatheAnimation.value,
                child: Image.asset(
                  'assets/images/test2__1_-removebg.png',
                  width: 375,
                  height: null,
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) {
                    // Fallback to company logo if main logo fails
                    return Image.asset(
                      AppConstants.companyLogoPath,
                      width: 375,
                      height: null,
                      fit: BoxFit.contain,
                      errorBuilder: (context, error, stackTrace) {
                        // Final fallback - show text logo
                        return const Text(
                          'CPS',
                          style: TextStyle(
                            fontSize: 64,
                            fontWeight: FontWeight.bold,
                            color: AppConstants.orangeColor,
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 20),

        // "Smart Central" text
        AnimatedBuilder(
          animation: _breatheAnimation,
          builder: (context, child) {
            return Opacity(
              opacity: _breatheAnimation.value,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Smart',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w300,
                      color: AppConstants.darkOrangeColor,
                      fontFamily: 'Segoe UI',
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'Central',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w300,
                      color: AppConstants.orangeColor,
                      fontFamily: 'Segoe UI',
                    ),
                  ),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 30),

        // Orange circular spinner
        SizedBox(
          width: 50,
          height: 50,
          child: CircularProgressIndicator(
            strokeWidth: 4,
            valueColor: const AlwaysStoppedAnimation<Color>(
              AppConstants.primaryColor, // #EF6C00
            ),
            backgroundColor: Colors.white.withValues(alpha: 0.3),
          ),
        ),

        // Optional message
        if (widget.message != null) ...[
          const SizedBox(height: 24),
          Text(
            widget.message!,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w500,
              fontFamily: 'Segoe UI',
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ],
    );

    if (widget.showFullScreen) {
      return Container(
        color: backgroundColor,
        child: Center(child: content),
      );
    } else {
      return Container(
        color: backgroundColor,
        child: Center(child: content),
      );
    }
  }
}

/// Loading overlay that shows CPS loading screen over content
class CPSLoadingOverlay extends StatelessWidget {
  final bool isLoading;
  final Widget child;
  final String? message;
  final Color? backgroundColor;

  const CPSLoadingOverlay({
    super.key,
    required this.isLoading,
    required this.child,
    this.message,
    this.backgroundColor,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        child,
        if (isLoading)
          Container(
            color: (backgroundColor ?? const Color(0xFF303030)).withValues(
              alpha: 0.95,
            ),
            child: CPSLoadingScreen(
              message: message,
              showFullScreen: false,
              backgroundColor: Colors.transparent,
            ),
          ),
      ],
    );
  }
}

import 'package:flutter/material.dart';
import 'dart:math' as math;
import '../utils/constants.dart';

class AnimatedBackground extends StatefulWidget {
  final Widget child;

  const AnimatedBackground({super.key, required this.child});

  @override
  State<AnimatedBackground> createState() => _AnimatedBackgroundState();
}

class _AnimatedBackgroundState extends State<AnimatedBackground>
    with TickerProviderStateMixin {
  late AnimationController _controller1;
  late AnimationController _controller2;

  @override
  void initState() {
    super.initState();

    _controller1 = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 45),
    )..repeat();

    _controller2 = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 60),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller1.dispose();
    _controller2.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

    return Stack(
      children: [
        // Animated gradient background
        AnimatedBuilder(
          animation: _controller1,
          builder: (context, child) {
            return Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    AppConstants.primaryColor.withValues(alpha: 0.2),
                    AppConstants.accentColor.withValues(alpha: 0.3),
                  ],
                  transform: GradientRotation(_controller1.value * 2 * math.pi),
                ),
              ),
            );
          },
        ),

        // Animated floating circles
        AnimatedBuilder(
          animation: _controller2,
          builder: (context, child) {
            return Stack(
              children: [
                // Top right circle
                Positioned(
                  top: -size.height * 0.1 + (_controller2.value * 15),
                  right: -size.width * 0.2 + (_controller1.value * 15),
                  child: Container(
                    width: size.width * 0.6,
                    height: size.width * 0.6,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppConstants.primaryColor.withValues(alpha: 0.3),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.1),
                          blurRadius: 20,
                          spreadRadius: 5,
                        ),
                      ],
                    ),
                  ),
                ),

                // Bottom left circle
                Positioned(
                  bottom: -size.height * 0.1 + (_controller1.value * 15),
                  left: -size.width * 0.2 + (_controller2.value * 15),
                  child: Container(
                    width: size.width * 0.5,
                    height: size.width * 0.5,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppConstants.primaryColor.withValues(alpha: 0.3),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.1),
                          blurRadius: 20,
                          spreadRadius: 5,
                        ),
                      ],
                    ),
                  ),
                ),

                // Middle circle
                Positioned(
                  top: size.height * 0.4 + (_controller1.value * 20 - 10),
                  right: size.width * 0.3 + (_controller2.value * 20 - 10),
                  child: Container(
                    width: size.width * 0.25,
                    height: size.width * 0.25,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppConstants.primaryColor.withValues(alpha: 0.2),
                    ),
                  ),
                ),
              ],
            );
          },
        ),

        // Content
        widget.child,
      ],
    );
  }
}

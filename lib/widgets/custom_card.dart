import 'dart:ui';
import 'package:flutter/material.dart';
import '../utils/constants.dart';

class CustomCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double? elevation;
  final Color? color;
  final Color? shadowColor;
  final BorderRadius? borderRadius;
  final VoidCallback? onTap;
  final double? width;
  final double? height;
  final Border? border;
  final bool useGlassmorphism;
  final double? blurAmount;

  const CustomCard({
    super.key,
    required this.child,
    this.padding,
    this.margin,
    this.elevation,
    this.color,
    this.shadowColor,
    this.borderRadius,
    this.onTap,
    this.width,
    this.height,
    this.border,
    this.useGlassmorphism = false,
    this.blurAmount,
  });

  @override
  Widget build(BuildContext context) {
    final cardContent = Container(
      width: width,
      height: height,
      padding: padding ?? const EdgeInsets.all(20), // Increased padding
      child: child,
    );

    final cardWidget = useGlassmorphism
        ? Container(
            margin: margin,
            child: ClipRRect(
              borderRadius: borderRadius ?? BorderRadius.circular(20),
              child: BackdropFilter(
                filter: ImageFilter.blur(
                  sigmaX: blurAmount ?? 10,
                  sigmaY: blurAmount ?? 10,
                ),
                child: Container(
                  decoration: BoxDecoration(
                    color: (color ?? Colors.black.withValues(alpha: 0.5)),
                    borderRadius: borderRadius ?? BorderRadius.circular(20),
                    border:
                        border ??
                        Border.all(
                          color: Colors.white.withValues(alpha: 0.2),
                          width: 1.5,
                        ),
                    boxShadow: [
                      BoxShadow(
                        color:
                            shadowColor ?? Colors.black.withValues(alpha: 0.1),
                        blurRadius: 10,
                        spreadRadius: 1,
                      ),
                    ],
                  ),
                  child: cardContent,
                ),
              ),
            ),
          )
        : Card(
            elevation: elevation ?? 4,
            margin: margin ?? const EdgeInsets.all(8),
            color: color ?? Colors.black.withValues(alpha: 0.7),
            shadowColor: shadowColor ?? AppConstants.shadowColor,
            shape: RoundedRectangleBorder(
              borderRadius: borderRadius ?? BorderRadius.circular(16),
              side: border?.top ?? BorderSide.none,
            ),
            child: cardContent,
          );

    if (onTap != null) {
      return InkWell(
        onTap: onTap,
        borderRadius:
            borderRadius ?? BorderRadius.circular(useGlassmorphism ? 20 : 16),
        splashColor: color != null
            ? Colors.white.withValues(alpha: 40)
            : Theme.of(context).colorScheme.primary.withValues(alpha: 40),
        highlightColor: color != null
            ? Colors.white.withValues(alpha: 20)
            : Theme.of(context).colorScheme.primary.withValues(alpha: 20),
        child: cardWidget,
      );
    }

    return cardWidget;
  }
}

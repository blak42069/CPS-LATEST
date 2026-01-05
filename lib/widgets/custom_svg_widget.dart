import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// A custom SVG widget that allows for dynamic color customization and size control
class CustomSvgWidget extends StatelessWidget {
  final String assetName;
  final Color? color;
  final double? width;
  final double? height;
  final BoxFit fit;
  final String? semanticsLabel;
  final bool matchTextDirection;
  final bool excludeFromSemantics;
  final Clip clipBehavior;
  final ColorFilter? colorFilter;

  const CustomSvgWidget({
    super.key,
    required this.assetName,
    this.color,
    this.width,
    this.height,
    this.fit = BoxFit.contain,
    this.semanticsLabel,
    this.matchTextDirection = false,
    this.excludeFromSemantics = false,
    this.clipBehavior = Clip.hardEdge,
    this.colorFilter,
  });

  @override
  Widget build(BuildContext context) {
    // Create a color filter if a color is provided but no colorFilter is specified
    final ColorFilter? effectiveColorFilter =
        colorFilter ??
        (color != null ? ColorFilter.mode(color!, BlendMode.srcIn) : null);

    return SvgPicture.asset(
      assetName,
      width: width,
      height: height,
      fit: fit,
      colorFilter: effectiveColorFilter,
      semanticsLabel: semanticsLabel,
      matchTextDirection: matchTextDirection,
      excludeFromSemantics: excludeFromSemantics,
      clipBehavior: clipBehavior,
    );
  }

  /// Creates a CustomSvgWidget from a network URL
  static Widget network(
    String url, {
    Color? color,
    double? width,
    double? height,
    BoxFit fit = BoxFit.contain,
    String? semanticsLabel,
    bool matchTextDirection = false,
    bool excludeFromSemantics = false,
    Clip clipBehavior = Clip.hardEdge,
    ColorFilter? colorFilter,
    Map<String, String>? headers,
    Widget Function(BuildContext)? placeholderBuilder,
  }) {
    // Create a color filter if a color is provided but no colorFilter is specified
    final ColorFilter? effectiveColorFilter =
        colorFilter ??
        (color != null ? ColorFilter.mode(color, BlendMode.srcIn) : null);

    return SvgPicture.network(
      url,
      width: width,
      height: height,
      fit: fit,
      colorFilter: effectiveColorFilter,
      semanticsLabel: semanticsLabel,
      matchTextDirection: matchTextDirection,
      excludeFromSemantics: excludeFromSemantics,
      clipBehavior: clipBehavior,
      headers: headers,
      placeholderBuilder: placeholderBuilder,
    );
  }
}

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:visibility_detector/visibility_detector.dart';

/// A widget that lazily loads images only when they become visible in the viewport
/// This improves performance by not loading all images at once
class LazyImage extends StatefulWidget {
  final String imageUrl;
  final BoxFit fit;
  final double? width;
  final double? height;
  final Widget? placeholder;
  final Widget? errorWidget;
  final Map<String, String>? headers;
  final BorderRadius? borderRadius;
  final Color? backgroundColor;

  const LazyImage({
    super.key,
    required this.imageUrl,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
    this.placeholder,
    this.errorWidget,
    this.headers,
    this.borderRadius,
    this.backgroundColor,
  });

  @override
  State<LazyImage> createState() => _LazyImageState();
}

class _LazyImageState extends State<LazyImage> {
  bool _isVisible = false;
  bool _hasError = false;
  String? _processedUrl;
  Future<String?>? _processedUrlFuture;

  @override
  void initState() {
    super.initState();
    // Pre-compute the processed URL future
    _processedUrlFuture = _getProcessedImageUrl();
  }

  @override
  Widget build(BuildContext context) {
    return VisibilityDetector(
      key: Key('lazy_image_${widget.imageUrl}'),
      onVisibilityChanged: (info) {
        // Load image when it becomes at least 10% visible
        if (info.visibleFraction > 0.1 && !_isVisible) {
          setState(() {
            _isVisible = true;
          });
        }
      },
      child: Container(
        width: widget.width,
        height: widget.height,
        color: widget.backgroundColor ?? Colors.black,
        child: _isVisible ? _buildImage() : _buildPlaceholder(),
      ),
    );
  }

  Widget _buildImage() {
    if (_hasError) {
      return _buildErrorWidget();
    }

    // Use the pre-computed future to avoid creating new futures on every build
    return FutureBuilder<String?>(
      future: _processedUrlFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return _buildPlaceholder();
        }

        if (snapshot.hasError || !snapshot.hasData || snapshot.data == null) {
          // Mark error state without setState in build
          if (!_hasError) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted && !_hasError) {
                setState(() {
                  _hasError = true;
                });
              }
            });
          }
          return _buildErrorWidget();
        }

        return ClipRRect(
          borderRadius: widget.borderRadius ?? BorderRadius.zero,
          child: Image.network(
            snapshot.data!,
            fit: widget.fit,
            width: widget.width,
            height: widget.height,
            errorBuilder: (context, error, stackTrace) {
              // Use post-frame callback to avoid setState during build
              if (!_hasError) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted && !_hasError) {
                    setState(() {
                      _hasError = true;
                    });
                  }
                });
              }
              return _buildErrorWidget();
            },
            headers:
                widget.headers ??
                {
                  'Accept': 'image/*',
                  'User-Agent':
                      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36',
                  'Referer': 'https://www.google.com/',
                },
            loadingBuilder: (context, child, loadingProgress) {
              if (loadingProgress == null) {
                return child;
              }
              return _buildPlaceholder();
            },
          ),
        );
      },
    );
  }

  /// Process the image URL
  Future<String?> _getProcessedImageUrl() async {
    // Return cached processed URL if available
    if (_processedUrl != null) {
      return _processedUrl;
    }

    // Validate URL - reject blob URLs as they're not reliable
    final url = widget.imageUrl.trim();
    if (url.startsWith('blob:')) {
      // Blob URLs are temporary and can become invalid
      // Return null to trigger error widget
      return null;
    }

    // Validate URL format
    try {
      final uri = Uri.parse(url);
      if (!uri.isAbsolute && !url.startsWith('data:')) {
        return null;
      }
    } catch (e) {
      return null;
    }

    // Return the original URL
    _processedUrl = url;
    return url;
  }

  Widget _buildPlaceholder() {
    if (widget.placeholder != null) {
      return widget.placeholder!;
    }

    return Container(
      width: widget.width,
      height: widget.height,
      color: widget.backgroundColor ?? Colors.black,
      child: const Center(
        child: CircularProgressIndicator(
          color: Color(0xFFEB8937), // Orange color
          strokeWidth: 2,
        ),
      ),
    );
  }

  Widget _buildErrorWidget() {
    if (widget.errorWidget != null) {
      return widget.errorWidget!;
    }

    return Container(
      width: widget.width,
      height: widget.height,
      color: widget.backgroundColor ?? Colors.black,
      child: const Center(
        child: Icon(Icons.broken_image, size: 48, color: Colors.grey),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import '../models/permission_model_v2.dart';
import '../services/tooltip_service.dart';
import '../utils/tooltip_definitions.dart';

/// Widget that wraps a child with a permission-based tooltip
/// The tooltip will only show if:
/// 1. Tooltips are enabled for the user
/// 2. The user has the required permission
/// 3. The tooltip hasn't been shown before
/// 
/// This is a convenience wrapper around SimplePermissionTooltip
class PermissionTooltip extends StatelessWidget {
  final Widget child;
  final Permission requiredPermission;
  final String? customMessage;
  final bool showOnce;
  final String? userId;

  const PermissionTooltip({
    super.key,
    required this.child,
    required this.requiredPermission,
    this.customMessage,
    this.showOnce = true,
    this.userId,
  });

  @override
  Widget build(BuildContext context) {
    return SimplePermissionTooltip(
      userId: userId,
      requiredPermission: requiredPermission,
      customMessage: customMessage,
      showOnce: showOnce,
      child: child,
    );
  }
}

/// Simplified wrapper that uses Flutter's built-in Tooltip
/// This is a fallback if ShowcaseView is not available
class SimplePermissionTooltip extends StatefulWidget {
  final Widget child;
  final Permission requiredPermission;
  final String? customMessage;
  final bool showOnce;
  final String? userId;

  const SimplePermissionTooltip({
    super.key,
    required this.child,
    required this.requiredPermission,
    this.customMessage,
    this.showOnce = true,
    this.userId,
  });

  @override
  State<SimplePermissionTooltip> createState() =>
      _SimplePermissionTooltipState();
}

class _SimplePermissionTooltipState extends State<SimplePermissionTooltip> {
  final TooltipService _tooltipService = TooltipService();
  bool _shouldShow = false;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _checkShouldShow();
  }

  Future<void> _checkShouldShow() async {
    if (widget.userId == null) {
      setState(() {
        _shouldShow = false;
        _isLoading = false;
      });
      return;
    }

    try {
      final enabled = await _tooltipService.areTooltipsEnabled(widget.userId!);
      if (!enabled) {
        setState(() {
          _shouldShow = false;
          _isLoading = false;
        });
        return;
      }

      final shouldShow = await _tooltipService.shouldShowTooltip(
        widget.userId!,
        widget.requiredPermission,
      );

      setState(() {
        _shouldShow = shouldShow;
        _isLoading = false;
      });

      // Mark as shown if we're showing it
      if (shouldShow && widget.showOnce) {
        await _tooltipService.markTooltipShown(
          widget.userId!,
          widget.requiredPermission.name,
        );
      }
    } catch (e) {
      setState(() {
        _shouldShow = false;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading || !_shouldShow) {
      return widget.child;
    }

    final message = widget.customMessage ??
        TooltipDefinitions.getShortTooltipMessage(widget.requiredPermission);

    return Tooltip(
      message: message,
      preferBelow: false,
      waitDuration: const Duration(seconds: 1),
      child: widget.child,
    );
  }
}


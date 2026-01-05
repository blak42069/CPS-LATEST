import 'package:flutter/material.dart';
import '../services/permission_service.dart';
import '../models/permission_model_v2.dart';
import '../utils/helpers.dart';

/// A button that checks permissions before allowing actions
/// Shows visual feedback when permission is missing
class PermissionAwareButton extends StatefulWidget {
  final Permission requiredPermission;
  final VoidCallback onPressed;
  final Widget child;
  final ButtonStyle? style;
  final String? tooltip;
  final String? deniedMessage;
  final bool isIconButton;

  const PermissionAwareButton({
    super.key,
    required this.requiredPermission,
    required this.onPressed,
    required this.child,
    this.style,
    this.tooltip,
    this.deniedMessage,
    this.isIconButton = false,
  });

  @override
  State<PermissionAwareButton> createState() => _PermissionAwareButtonState();
}

class _PermissionAwareButtonState extends State<PermissionAwareButton> {
  final PermissionService _permissionService = PermissionService();
  bool _hasPermission = false;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _checkPermission();
  }

  Future<void> _checkPermission() async {
    final hasPermission = await _permissionService.hasPermission(
      widget.requiredPermission,
    );
    if (mounted) {
      setState(() {
        _hasPermission = hasPermission;
        _isLoading = false;
      });
    }
  }

  void _handlePress() {
    if (_hasPermission) {
      widget.onPressed();
    } else {
      final message =
          widget.deniedMessage ??
          'You do not have permission to ${_getActionName(widget.requiredPermission)}';
      Helpers.showErrorSnackbar(context, message);
    }
  }

  String _getActionName(Permission permission) {
    final name = permission.name;
    // Convert camelCase to readable text
    return name
        .replaceAllMapped(
          RegExp(r'([A-Z])'),
          (match) => ' ${match.group(0)?.toLowerCase()}',
        )
        .trim();
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return widget.isIconButton
          ? const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const SizedBox.shrink();
    }

    final button = widget.isIconButton
        ? IconButton(
            onPressed: _hasPermission ? widget.onPressed : _handlePress,
            icon: widget.child,
            style: widget.style,
            tooltip: widget.tooltip,
          )
        : ElevatedButton(
            onPressed: _hasPermission ? widget.onPressed : _handlePress,
            style: widget.style?.copyWith(
              backgroundColor: _hasPermission
                  ? null
                  : WidgetStateProperty.all(Colors.grey.shade700),
            ),
            child: widget.child,
          );

    if (!_hasPermission && widget.tooltip != null) {
      return Tooltip(
        message:
            '${widget.tooltip}\n(Permission required: ${_getActionName(widget.requiredPermission)})',
        child: Opacity(opacity: 0.5, child: button),
      );
    }

    return button;
  }
}

/// A FloatingActionButton that checks permissions
class PermissionAwareFloatingActionButton extends StatefulWidget {
  final Permission requiredPermission;
  final VoidCallback onPressed;
  final Widget child;
  final String? tooltip;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final String? heroTag;

  const PermissionAwareFloatingActionButton({
    super.key,
    required this.requiredPermission,
    required this.onPressed,
    required this.child,
    this.tooltip,
    this.backgroundColor,
    this.foregroundColor,
    this.heroTag,
  });

  @override
  State<PermissionAwareFloatingActionButton> createState() =>
      _PermissionAwareFloatingActionButtonState();
}

class _PermissionAwareFloatingActionButtonState
    extends State<PermissionAwareFloatingActionButton> {
  final PermissionService _permissionService = PermissionService();
  bool _hasPermission = false;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _checkPermission();
  }

  Future<void> _checkPermission() async {
    final hasPermission = await _permissionService.hasPermission(
      widget.requiredPermission,
    );
    if (mounted) {
      setState(() {
        _hasPermission = hasPermission;
        _isLoading = false;
      });
    }
  }

  void _handlePress() {
    if (_hasPermission) {
      widget.onPressed();
    } else {
      Helpers.showErrorSnackbar(
        context,
        'You do not have permission to perform this action',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return FloatingActionButton(
        heroTag: widget.heroTag,
        onPressed: null,
        backgroundColor: Colors.grey,
        child: const SizedBox(
          width: 24,
          height: 24,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
          ),
        ),
      );
    }

    return Opacity(
      opacity: _hasPermission ? 1.0 : 0.5,
      child: FloatingActionButton(
        heroTag: widget.heroTag,
        onPressed: _hasPermission ? widget.onPressed : _handlePress,
        backgroundColor: _hasPermission
            ? widget.backgroundColor
            : Colors.grey.shade700,
        foregroundColor: widget.foregroundColor,
        tooltip: widget.tooltip,
        child: widget.child,
      ),
    );
  }
}

// Example usage of PermissionTooltip widget
// 
// This file demonstrates how to use the PermissionTooltip widget
// to wrap UI elements with permission-based tooltips.
// 
// IMPORTANT: The userId parameter is required for the tooltip to work properly.
// You can get the current user ID from AuthService or pass it from a parent widget.

/*
import 'package:flutter/material.dart';
import '../models/permission_model_v2.dart';
import '../widgets/permission_tooltip.dart';
import '../services/auth_service.dart';

// Example 1: Wrapping an IconButton
class ExampleIconButton extends StatelessWidget {
  final String? userId;
  
  const ExampleIconButton({super.key, this.userId});

  @override
  Widget build(BuildContext context) {
    return PermissionTooltip(
      userId: userId,
      requiredPermission: Permission.createQuote,
      child: IconButton(
        icon: const Icon(Icons.add),
        onPressed: () {
          // Handle create quote action
        },
      ),
    );
  }
}

// Example 2: Wrapping an ElevatedButton
class ExampleElevatedButton extends StatelessWidget {
  final String? userId;
  
  const ExampleElevatedButton({super.key, this.userId});

  @override
  Widget build(BuildContext context) {
    return PermissionTooltip(
      userId: userId,
      requiredPermission: Permission.editQuote,
      customMessage: 'Click here to edit quotes. You can modify quote details, items, and pricing.',
      child: ElevatedButton(
        onPressed: () {
          // Handle edit action
        },
        child: const Text('Edit Quote'),
      ),
    );
  }
}

// Example 3: Getting userId from AuthService
class ExampleWithAuthService extends StatefulWidget {
  const ExampleWithAuthService({super.key});

  @override
  State<ExampleWithAuthService> createState() => _ExampleWithAuthServiceState();
}

class _ExampleWithAuthServiceState extends State<ExampleWithAuthService> {
  String? _userId;
  final AuthService _authService = AuthService();

  @override
  void initState() {
    super.initState();
    _loadUserId();
  }

  Future<void> _loadUserId() async {
    final user = await _authService.getCurrentUser();
    if (mounted) {
      setState(() {
        _userId = user?.id;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return PermissionTooltip(
      userId: _userId,
      requiredPermission: Permission.viewReports,
      child: IconButton(
        icon: const Icon(Icons.bar_chart),
        onPressed: () {
          // Navigate to reports
        },
      ),
    );
  }
}

// Example 4: Using in a ListView
class ExampleListView extends StatelessWidget {
  final String? userId;
  final List<Map<String, dynamic>> items;

  const ExampleListView({
    super.key,
    required this.userId,
    required this.items,
  });

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      itemCount: items.length,
      itemBuilder: (context, index) {
        final item = items[index];
        return ListTile(
          title: Text(item['title']),
          trailing: PermissionTooltip(
            userId: userId,
            requiredPermission: Permission.deleteItem,
            child: IconButton(
              icon: const Icon(Icons.delete),
              onPressed: () {
                // Handle delete
              },
            ),
          ),
        );
      },
    );
  }
}
*/


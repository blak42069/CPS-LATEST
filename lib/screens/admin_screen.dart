import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'dart:async';
import 'dart:math';
import '../models/item_model.dart';
import '../models/user_model.dart';
import '../models/filter_models.dart';
import '../services/auth_service.dart';
import '../services/item_service.dart';
import '../services/notification_service.dart';
import '../services/excel_service.dart';
import '../services/advanced_search_service.dart';
import '../services/search_preset_service.dart';
import '../services/cache_service.dart';
import '../services/permission_service.dart';
import '../services/custom_role_service.dart';
import '../services/bulk_edit_service.dart';
import '../services/category_service.dart';
import '../models/category_model.dart';
import '../models/permission_model_v2.dart';
import '../models/custom_role_model.dart';
import 'import_products_screen.dart';
import '../utils/constants.dart';
import '../utils/helpers.dart';
import '../widgets/app_drawer.dart';
import '../widgets/custom_text_field.dart';
import '../widgets/loading_indicator.dart';
import '../widgets/custom_card.dart';
import '../widgets/enhanced_notification_bell_new.dart';
import '../widgets/navigation_app_bar.dart';
import '../widgets/confirmation_dialog.dart' as confirm_dialog;
import '../widgets/filter_widgets.dart';
import 'add_item_screen.dart';
import 'edit_item_screen.dart';
import 'item_detail_screen.dart';
import 'add_user_screen.dart';
import 'modern_login_screen_new.dart';
import 'user_requests_screen.dart';
import 'edit_user_screen.dart';
import 'manage_user_permissions_screen.dart';
import '../providers/dashboard_controller.dart';

class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool _isLoading = true;
  UserModel? _currentUser;
  List<ItemModel> _items = [];
  List<UserModel> _users = [];
  Map<String, CustomRoleModel?> _userRoles = {}; // Cache user roles
  String _searchQuery = '';

  // Multi-select state
  bool _isMultiSelectMode = false;
  final Set<String> _selectedItemIds = {};
  final Set<String> _selectedClientIds = {};
  
  // Export safety tracking
  DateTime? _lastItemsExportTime;

  // Card-based navigation state
  bool _showCardsView = true; // Show cards initially

  // Pagination state for Items
  int _currentPage = 1;
  int _itemsPerPageForPagination = 20; // Default 20 items per page
  final List<int> _itemsPerPageOptions = [20, 30, 40, 50, 100];

  // View mode state for Items
  bool _isGridView = true; // Grid view as default

  // Advanced filter state
  final AdvancedSearchService _advancedSearchService = AdvancedSearchService();
  final SearchPresetService _presetService = SearchPresetService();
  bool _showFilters = false;
  ItemFilterCriteria _filterCriteria = ItemFilterCriteria();
  List<String> _categories = [];
  double _minPrice = 0;
  double _maxPrice = 10000;
  List<SearchPreset> _savedPresets = [];

  // Search box hover state
  bool _isSearchHovered = false;

  // Search TextField controller
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadData();
    _loadNotificationCount();
    _loadFilterMetadata();
    _loadPresets();
    _loadItemsPerPage();
  }

  Future<void> _loadItemsPerPage() async {
    // Note: Items per page is now configurable via the pagination dropdown
    // This method is kept for potential future use
  }

  Future<void> _loadNotificationCount() async {
    try {
      // The NotificationBell widget will handle loading and displaying the count
      await Provider.of<NotificationService>(
        context,
        listen: false,
      ).getUnreadNotificationCount();
    } catch (e) {
      // Silently handle error
      debugPrint('Error loading notification count: $e');
    }
  }


  @override
  void dispose() {
    _searchController.dispose();
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final authService = Provider.of<AuthService>(context, listen: false);
      final itemService = Provider.of<ItemService>(context, listen: false);
      final permissionService = PermissionService();

      // Load current user
      final user = await authService.getCurrentUser();

      // Check if user has admin panel access permission
      if (user == null) {
        if (mounted) {
          setState(() {
            _isLoading = false;
          });
          Helpers.showErrorSnackbar(context, 'User not found');

          Navigator.pushReplacement(
            context,
            MaterialPageRoute<Widget>(
              builder: (context) => const ModernLoginScreen(),
            ),
          );
        }
        return;
      }

      // Set current user for permission service
      permissionService.setCurrentUser(user);
      await permissionService.loadAndCachePermissions();

      // Check granular permission instead of isAdmin
      final hasAccess = await permissionService.hasPermission(
        Permission.accessAdminPanel,
      );
      if (!hasAccess) {
        if (mounted) {
          setState(() {
            _isLoading = false;
          });
          Helpers.showErrorSnackbar(
            context,
            'You do not have permission to access the admin panel',
          );

          Navigator.pushReplacement(
            context,
            MaterialPageRoute<Widget>(
              builder: (context) => const ModernLoginScreen(),
            ),
          );
        }
        return;
      }

      // Load items and users with timeout
      final items = await itemService.getAllItems().timeout(
        const Duration(seconds: 30),
        onTimeout: () {
          throw TimeoutException('Loading items timed out after 30 seconds');
        },
      );

      final users = await authService.getAllUsers().timeout(
        const Duration(seconds: 30),
        onTimeout: () {
          throw TimeoutException('Loading users timed out after 30 seconds');
        },
      );

      // Set main data first to show the UI
      setState(() {
        _currentUser = user;
        _items = items;
        _users = users;
        _userRoles = {}; // Initialize empty, will load in background
        _isLoading = false;
      });

      // Initialize DashboardController for admin users
      if (user.isAdmin && mounted) {
        try {
          final dashboardController = Provider.of<DashboardController>(
            context,
            listen: false,
          );
          await dashboardController.init();
        } catch (e) {
          debugPrint('Error initializing DashboardController: $e');
        }
      }

      // Load user roles in background (non-blocking)
      _loadUserRolesInBackground(users);
    } catch (e) {
      setState(() {
        _isLoading = false;
      });

      if (mounted) {
        Helpers.showErrorSnackbar(
          context,
          'Error loading data: ${e.toString()}',
        );
      }
    }
  }

  Future<void> _loadUserRolesInBackground(List<UserModel> users) async {
    try {
      final roleService = CustomRoleService();
      final userRoles = <String, CustomRoleModel?>{};

      // Load roles with timeout per user to prevent hanging
      for (final user in users) {
        try {
          final roles = await roleService
              .getUserRoles(user.id)
              .timeout(
                const Duration(seconds: 5),
                onTimeout: () {
                  debugPrint('Timeout loading roles for user ${user.id}');
                  return <CustomRoleModel>[];
                },
              );
          userRoles[user.id] = roles.isNotEmpty ? roles.first : null;
        } catch (e) {
          debugPrint('Error loading roles for user ${user.id}: $e');
          userRoles[user.id] = null;
        }
      }

      // Update UI with roles when ready
      if (mounted) {
        setState(() {
          _userRoles = userRoles;
        });
      }
    } catch (e) {
      debugPrint('Error loading user roles in background: $e');
      // Don't show error to user, just log it
    }
  }

  Future<void> _loadFilterMetadata() async {
    try {
      final categories = await _advancedSearchService.getCategories();
      final priceRange = await _advancedSearchService.getPriceRange();

      if (!mounted) return;

      setState(() {
        _categories = categories;
        _minPrice = priceRange['min'] ?? 0;
        _maxPrice = priceRange['max'] ?? 10000;
      });
    } catch (e) {
      debugPrint('Error loading filter metadata: $e');
    }
  }

  Future<void> _loadPresets() async {
    try {
      final presets = await _presetService.getPresets('items');

      if (!mounted) return;

      setState(() {
        _savedPresets = presets;
      });
    } catch (e) {
      debugPrint('Error loading presets: $e');
    }
  }

  void _clearFilters() {
    setState(() {
      _filterCriteria = ItemFilterCriteria();
    });
  }

  Future<void> _saveCurrentFiltersAsPreset() async {
    if (!_filterCriteria.hasActiveFilters) {
      Helpers.showErrorSnackbar(context, 'No active filters to save');
      return;
    }

    final nameController = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.grey[900],
        title: const Text(
          'Save Filter Preset',
          style: TextStyle(color: Colors.white),
        ),
        content: TextField(
          controller: nameController,
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            hintText: 'Enter preset name',
            hintStyle: TextStyle(color: Colors.grey[400]),
            filled: true,
            fillColor: Colors.grey[850],
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(
              backgroundColor: AppConstants.primaryColor,
            ),
            child: const Text('Save', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirmed == true && nameController.text.isNotEmpty) {
      try {
        await _presetService.savePreset(
          name: nameController.text,
          entityType: 'items',
          filterData: _filterCriteria.toJson(),
        );

        await _loadPresets();

        if (!mounted) return;
        Helpers.showSuccessSnackbar(context, 'Filter preset saved');
      } catch (e) {
        if (!mounted) return;
        Helpers.showErrorSnackbar(context, 'Failed to save preset: $e');
      }
    }
  }

  Future<void> _loadPreset(SearchPreset preset) async {
    try {
      final criteria = ItemFilterCriteria.fromJson(preset.filterData);
      setState(() {
        _filterCriteria = criteria;
      });
      Helpers.showSuccessSnackbar(context, 'Preset "${preset.name}" loaded');
    } catch (e) {
      Helpers.showErrorSnackbar(context, 'Failed to load preset: $e');
    }
  }

  Future<void> _deletePreset(SearchPreset preset) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.grey[900],
        title: const Text(
          'Delete Preset',
          style: TextStyle(color: Colors.white),
        ),
        content: Text(
          'Are you sure you want to delete "${preset.name}"?',
          style: const TextStyle(color: Colors.white),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(
              backgroundColor: AppConstants.errorColor,
            ),
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await _presetService.deletePreset(preset.id);
        await _loadPresets();

        if (!mounted) return;
        Helpers.showSuccessSnackbar(context, 'Preset deleted');
      } catch (e) {
        if (!mounted) return;
        Helpers.showErrorSnackbar(context, 'Failed to delete preset: $e');
      }
    }
  }

  List<ItemModel> get _filteredItems {
    var items = _items;

    // Apply search query
    if (_searchQuery.isNotEmpty) {
      items = items.where((item) {
        return item.supplierCode.toLowerCase().contains(
              _searchQuery.toLowerCase(),
            ) ||
            item.description.toLowerCase().contains(
              _searchQuery.toLowerCase(),
            ) ||
            item.supplierName.toLowerCase().contains(
              _searchQuery.toLowerCase(),
            );
      }).toList();
    }

    // Apply advanced filters
    if (_filterCriteria.hasActiveFilters) {
      // Price range
      if (_filterCriteria.minPrice != null) {
        items = items
            .where((item) => item.unitPrice >= _filterCriteria.minPrice!)
            .toList();
      }
      if (_filterCriteria.maxPrice != null) {
        items = items
            .where((item) => item.unitPrice <= _filterCriteria.maxPrice!)
            .toList();
      }

      // Category
      if (_filterCriteria.category != null) {
        items = items
            .where((item) => item.categoryName == _filterCriteria.category)
            .toList();
      }

      // Subcategory
      if (_filterCriteria.subcategory != null) {
        items = items
            .where(
              (item) => item.subcategoryName == _filterCriteria.subcategory,
            )
            .toList();
      }

      // Supplier name
      if (_filterCriteria.supplierName != null) {
        items = items
            .where((item) => item.supplierName == _filterCriteria.supplierName)
            .toList();
      }

      // Has image
      if (_filterCriteria.hasImage != null) {
        items = items.where((item) {
          final hasImage = item.images != null && item.images!.isNotEmpty;
          return hasImage == _filterCriteria.hasImage!;
        }).toList();
      }

      // In stock with supplier
      if (_filterCriteria.inStockWithSupplier != null) {
        items = items.where((item) {
          return item.inStockWithSupplier ==
              _filterCriteria.inStockWithSupplier!;
        }).toList();
      }

      // In stock with us
      if (_filterCriteria.inStockWithUs != null) {
        items = items.where((item) {
          return item.inStockWithUs == _filterCriteria.inStockWithUs!;
        }).toList();
      }
    }

    return items;
  }

  List<UserModel> get _filteredUsers {
    if (_searchQuery.isEmpty) {
      return _users;
    }

    return _users.where((user) {
      return user.fullName.toLowerCase().contains(_searchQuery.toLowerCase());
    }).toList();
  }

  Future<void> _deleteItem(ItemModel item) async {
    // Check permission
    final permissionService = PermissionService();
    final canDelete = await permissionService.hasPermission(
      Permission.deleteItem,
    );
    if (!canDelete) {
      if (mounted) {
        Helpers.showErrorSnackbar(context, 'No permission to delete items');
      }
      return;
    }

    // Show confirmation dialog
    if (!mounted) return;
    final confirmed =
        await confirm_dialog.ConfirmationDialog.showDeleteConfirmation(
          context,
          itemName: item.description,
          additionalMessage:
              'Are you sure you want to delete "${item.description}"? This action cannot be undone.',
        );

    if (!confirmed || !mounted) return;

    try {
      final itemService = Provider.of<ItemService>(context, listen: false);
      await itemService.deleteItem(item.id);

      if (!mounted) return;

      setState(() {
        _items.removeWhere((i) => i.id == item.id);
      });

      if (mounted) {
        Helpers.showSuccessSnackbar(context, 'Item deleted successfully');
      }
    } catch (e) {
      if (mounted) {
        Helpers.showErrorSnackbar(
          context,
          'Error deleting item: ${e.toString()}',
        );
      }
    }
  }

  Future<void> _unlockUserAccount(UserModel user) async {
    // Check permission
    final permissionService = PermissionService();
    final canActivate = await permissionService.hasPermission(
      Permission.activateUser,
    );
    if (!canActivate) {
      if (mounted) {
        Helpers.showErrorSnackbar(
          context,
          'No permission to unlock user accounts',
        );
      }
      return;
    }

    try {
      if (!mounted) return;
      final authService = Provider.of<AuthService>(context, listen: false);
      await authService.unlockUserAccount(user.id);

      // Refresh the user list
      if (mounted) {
        await _loadData();
      }

      if (mounted) {
        Helpers.showSuccessSnackbar(
          context,
          '${user.fullName}\'s account has been unlocked',
        );
      }
    } catch (e) {
      if (mounted) {
        Helpers.showErrorSnackbar(
          context,
          'Error unlocking account: ${e.toString()}',
        );
      }
    }
  }

  Future<void> _showResetPinDialog(UserModel user) async {
    // Check permission first
    final permissionService = PermissionService();
    final hasPermission = await permissionService.hasPermission(
      Permission.resetUserPassword,
    );

    if (!hasPermission) {
      if (mounted) {
        Helpers.showErrorSnackbar(
          context,
          'No permission to reset user passwords',
        );
      }
      return;
    }

    if (!mounted) return;

    final formKey = GlobalKey<FormState>();
    final pinController = TextEditingController();
    final confirmPinController = TextEditingController();

    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Reset PIN for ${user.fullName}'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: pinController,
                decoration: const InputDecoration(
                  labelText: 'New PIN',
                  border: OutlineInputBorder(),
                ),
                keyboardType: TextInputType.number,
                obscureText: true,
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please enter a new PIN';
                  }
                  if (!Helpers.isValidPin(value)) {
                    return 'PIN must be 4 digits';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: confirmPinController,
                decoration: const InputDecoration(
                  labelText: 'Confirm PIN',
                  border: OutlineInputBorder(),
                ),
                keyboardType: TextInputType.number,
                obscureText: true,
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please confirm the PIN';
                  }
                  if (value != pinController.text) {
                    return 'PINs do not match';
                  }
                  return null;
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.pop(context);
                _resetUserPin(user, pinController.text);
              }
            },
            child: const Text('Reset PIN'),
          ),
        ],
      ),
    );
  }

  Future<void> _resetUserPin(UserModel user, String newPin) async {
    try {
      final authService = Provider.of<AuthService>(context, listen: false);
      await authService.resetPin(user.id, newPin);

      // Refresh the user list
      await _loadData();

      if (mounted) {
        Helpers.showSuccessSnackbar(context, 'PIN reset for ${user.fullName}');
      }
    } catch (e) {
      if (mounted) {
        Helpers.showErrorSnackbar(
          context,
          'Error resetting PIN: ${e.toString()}',
        );
      }
    }
  }

  Future<void> _navigateToEditItem(ItemModel item) async {
    if (!mounted) return;

    // Check permission
    final permissionService = PermissionService();
    final canEdit = await permissionService.hasPermission(Permission.editItem);
    if (!canEdit) {
      if (!mounted) return;
      Helpers.showErrorSnackbar(context, 'No permission to edit items');
      return;
    }

    if (!mounted) return;
    final updatedItem = await Navigator.push<ItemModel>(
      context,
      MaterialPageRoute(
        builder: (context) => EditItemScreen(
          item: item,
          onItemUpdated: (updated) {
            if (!mounted) return;
            setState(() {
              final index = _items.indexWhere((i) => i.id == updated.id);
              if (index != -1) {
                _items[index] = updated;
              }
            });
          },
        ),
      ),
    );

    if (!mounted) return;
    if (updatedItem != null) {
      // Reload all items to ensure we have the latest data and filtered items update
      _loadData();
    }
  }

  // Removed _updateItemDetails - now handled by EditItemScreen

  // Removed unused image dialog functions - image management is now handled in EditItemScreen

  Future<void> _importProductsFromExcel() async {
    // Check permission
    final permissionService = PermissionService();
    final canImport = await permissionService.hasPermission(
      Permission.importItems,
    );
    if (!canImport) {
      if (mounted) {
        Helpers.showErrorSnackbar(context, 'No permission to import items');
      }
      return;
    }

    if (!mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute<Widget>(
        builder: (context) => const ImportProductsScreen(),
      ),
    ).then((_) {
      // Refresh the items list when returning from the import screen
      if (mounted) {
        _loadData();
      }
    });
  }

  Future<void> _exportItemsToExcel() async {
    // Check permission
    final permissionService = PermissionService();
    final canExport = await permissionService.hasPermission(
      Permission.exportItems,
    );
    if (!canExport) {
      if (mounted) {
        Helpers.showErrorSnackbar(context, 'No permission to export items');
      }
      return;
    }

    try {
      if (!mounted) return;
      if (_filteredItems.isEmpty) {
        Helpers.showErrorSnackbar(context, 'No items to export');
        return;
      }

      await ExcelService.exportItemsToExcel(_filteredItems);

      // Track export time for safety check
      setState(() {
        _lastItemsExportTime = DateTime.now();
      });

      if (mounted) {
        Helpers.showSuccessSnackbar(context, 'Items exported successfully');
      }
    } catch (e) {
      if (mounted) {
        Helpers.showErrorSnackbar(
          context,
          'Error exporting items: ${e.toString()}',
        );
      }
    }
  }

  void _toggleMultiSelectMode() {
    setState(() {
      _isMultiSelectMode = !_isMultiSelectMode;
      if (!_isMultiSelectMode) {
        _selectedItemIds.clear();
        _selectedClientIds.clear();
      }
    });
  }

  void _toggleItemSelection(String itemId) {
    setState(() {
      if (_selectedItemIds.contains(itemId)) {
        _selectedItemIds.remove(itemId);
      } else {
        _selectedItemIds.add(itemId);
      }
    });
  }

  void _selectAllDisplayedItems() {
    setState(() {
      // Get currently displayed items
      final totalItems = _filteredItems.length;
      final startIndex = (_currentPage - 1) * _itemsPerPageForPagination;
      final endIndex = (startIndex + _itemsPerPageForPagination).clamp(
        0,
        totalItems,
      );
      final displayedItems = _filteredItems.sublist(
        startIndex.clamp(0, totalItems),
        endIndex,
      );

      // Check if all displayed items are already selected
      final allSelected = displayedItems.every(
        (item) => _selectedItemIds.contains(item.id),
      );

      if (allSelected) {
        // Deselect all displayed items
        for (final item in displayedItems) {
          _selectedItemIds.remove(item.id);
        }
      } else {
        // Select all displayed items
        for (final item in displayedItems) {
          _selectedItemIds.add(item.id);
        }
      }
    });
  }

  Future<void> _bulkDeleteItems() async {
    // Check permission
    final permissionService = PermissionService();
    final canBulkDelete = await permissionService.hasPermission(
      Permission.bulkDeleteItems,
    );
    if (!canBulkDelete) {
      if (mounted) {
        Helpers.showErrorSnackbar(
          context,
          'No permission to bulk delete items',
        );
      }
      return;
    }

    if (_selectedItemIds.isEmpty) {
      if (mounted) {
        Helpers.showErrorSnackbar(context, 'No items selected');
      }
      return;
    }

    // Safety check: require export first
    if (_lastItemsExportTime == null) {
      if (!mounted) return;
      final proceed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Export Required'),
          content: const Text(
            'For safety, you must export a copy of all items before performing bulk delete operations.\n\n'
            'This ensures you have a backup in case a mistake is made.\n\n'
            'Would you like to export items now?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Export Items'),
            ),
          ],
        ),
      );

      if (proceed == true) {
        await _exportItemsToExcel();
        // After export, show delete confirmation
        if (mounted && _lastItemsExportTime != null) {
          await _confirmAndDeleteItems();
        }
      }
      return;
    }

    // Check if export is older than 24 hours
    final hoursSinceExport = DateTime.now().difference(_lastItemsExportTime!).inHours;
    if (hoursSinceExport > 24) {
      if (!mounted) return;
      final proceed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Export May Be Outdated'),
          content: Text(
            'Your last export was $hoursSinceExport hours ago.\n\n'
            'For safety, it is STRONGLY recommended to export a fresh copy before performing bulk delete operations.\n\n'
            'Would you like to export items now, or proceed with the bulk delete?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              style: TextButton.styleFrom(foregroundColor: Colors.red),
              child: const Text('Proceed Anyway'),
            ),
            FilledButton(
              onPressed: () async {
                Navigator.of(context).pop(true);
                await _exportItemsToExcel();
              },
              child: const Text('Export First'),
            ),
          ],
        ),
      );

      if (proceed != true) return;
    }

    if (!mounted) return;
    await _confirmAndDeleteItems();
  }

  Future<void> _confirmAndDeleteItems() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Items'),
        content: Text(
          'Are you sure you want to delete ${_selectedItemIds.length} selected item(s)? This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    if (!mounted) return;
    final itemService = Provider.of<ItemService>(context, listen: false);

    try {
      int successCount = 0;
      int failCount = 0;

      for (final itemId in _selectedItemIds) {
        try {
          await itemService.deleteItem(itemId);
          successCount++;
        } catch (e) {
          failCount++;
        }
      }

      setState(() {
        _items.removeWhere((item) => _selectedItemIds.contains(item.id));
        _selectedItemIds.clear();
        _isMultiSelectMode = false;
      });

      if (mounted) {
        if (failCount == 0) {
          Helpers.showSuccessSnackbar(
            context,
            'Successfully deleted $successCount item(s)',
          );
        } else {
          Helpers.showErrorSnackbar(
            context,
            'Deleted $successCount item(s), failed to delete $failCount item(s)',
          );
        }
      }
    } catch (e) {
      if (mounted) {
        Helpers.showErrorSnackbar(
          context,
          'Error deleting items: ${e.toString()}',
        );
      }
    }
  }

  Future<void> _bulkEditItems() async {
    // Check permission
    final permissionService = PermissionService();
    final canBulkEdit = await permissionService.hasPermission(
      Permission.bulkEditItems,
    );
    if (!canBulkEdit) {
      if (mounted) {
        Helpers.showErrorSnackbar(context, 'No permission to bulk edit items');
      }
      return;
    }

    if (_selectedItemIds.isEmpty) {
      if (mounted) {
        Helpers.showErrorSnackbar(context, 'No items selected');
      }
      return;
    }

    // Safety check: require export first
    if (_lastItemsExportTime == null) {
      if (!mounted) return;
      final proceed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Export Required'),
          content: const Text(
            'For safety, you must export a copy of all items before performing bulk operations.\n\n'
            'This ensures you have a backup in case a mistake is made.\n\n'
            'Would you like to export items now?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Export Items'),
            ),
          ],
        ),
      );

      if (proceed == true) {
        await _exportItemsToExcel();
        // After export, allow bulk edit
        if (mounted && _lastItemsExportTime != null) {
          await _showBulkEditItemsDialog();
        }
      }
      return;
    }

    // Check if export is older than 24 hours
    final hoursSinceExport = DateTime.now().difference(_lastItemsExportTime!).inHours;
    if (hoursSinceExport > 24) {
      if (!mounted) return;
      final proceed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Export May Be Outdated'),
          content: Text(
            'Your last export was $hoursSinceExport hours ago.\n\n'
            'For safety, it is recommended to export a fresh copy before performing bulk operations.\n\n'
            'Would you like to export items now, or proceed with the bulk edit?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Proceed Anyway'),
            ),
            FilledButton(
              onPressed: () async {
                Navigator.of(context).pop(true);
                await _exportItemsToExcel();
              },
              child: const Text('Export First'),
            ),
          ],
        ),
      );

      if (proceed != true) return;
    }

    if (!mounted) return;

    await _showBulkEditItemsDialog();
  }

  Future<void> _showBulkEditItemsDialog() async {
    final formKey = GlobalKey<FormState>();
    final priceController = TextEditingController();
    String? selectedField;
    String? selectedCategory;
    String? selectedSubcategory;
    List<CategoryModel> categories = [];
    List<SubcategoryModel> subcategories = [];
    List<Map<String, dynamic>> preview = [];
    bool showPreview = false;

    // Load categories
    try {
      final categoryService = CategoryService();
      categories = await categoryService.getAllCategories();
    } catch (e) {
      debugPrint('Error loading categories: $e');
    }

    if (!mounted) return;

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: Colors.grey[900],
          title: Row(
            children: [
              const Icon(Icons.edit, color: Colors.orange),
              const SizedBox(width: 12),
              Text(
                'Bulk Edit ${_selectedItemIds.length} Items',
                style: const TextStyle(color: Colors.white),
              ),
            ],
          ),
          content: SizedBox(
            width: 600,
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Field Selection
                    const Text(
                      'Select field to edit:',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: selectedField,
                      dropdownColor: Colors.grey[850],
                      style: const TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: Colors.grey[850],
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide.none,
                        ),
                        hintText: 'Choose field',
                        hintStyle: TextStyle(color: Colors.grey[400]),
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'category',
                          child: Text('Category'),
                        ),
                        DropdownMenuItem(
                          value: 'subcategory',
                          child: Text('Subcategory'),
                        ),
                        DropdownMenuItem(
                          value: 'price_set',
                          child: Text('Set Price'),
                        ),
                        DropdownMenuItem(
                          value: 'price_add',
                          child: Text('Add to Price'),
                        ),
                        DropdownMenuItem(
                          value: 'price_multiply',
                          child: Text('Multiply Price'),
                        ),
                      ],
                      onChanged: (value) {
                        setDialogState(() {
                          selectedField = value;
                          priceController.clear();
                          showPreview = false;
                        });
                      },
                      validator: (value) {
                        if (value == null) {
                          return 'Please select a field';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 20),

                    // Category Selection
                    if (selectedField == 'category' ||
                        selectedField == 'subcategory') ...[
                      const Text(
                        'Select Category:',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: selectedCategory,
                        dropdownColor: Colors.grey[850],
                        style: const TextStyle(color: Colors.white),
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: Colors.grey[850],
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: BorderSide.none,
                          ),
                          hintText: 'Choose category',
                          hintStyle: TextStyle(color: Colors.grey[400]),
                        ),
                        items: categories.map((cat) {
                          return DropdownMenuItem(
                            value: cat.name,
                            child: Text(cat.name),
                          );
                        }).toList(),
                        onChanged: (value) {
                          setDialogState(() {
                            selectedCategory = value;
                            selectedSubcategory = null;
                            subcategories = categories
                                .firstWhere((cat) => cat.name == value)
                                .subcategories;
                          });
                        },
                        validator: (value) {
                          if (selectedField == 'category' && value == null) {
                            return 'Please select a category';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                    ],

                    // Subcategory Selection
                    if (selectedField == 'subcategory' &&
                        selectedCategory != null) ...[
                      const Text(
                        'Select Subcategory:',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: selectedSubcategory,
                        dropdownColor: Colors.grey[850],
                        style: const TextStyle(color: Colors.white),
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: Colors.grey[850],
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: BorderSide.none,
                          ),
                          hintText: 'Choose subcategory',
                          hintStyle: TextStyle(color: Colors.grey[400]),
                        ),
                        items: subcategories.map((sub) {
                          return DropdownMenuItem(
                            value: sub.name,
                            child: Text(sub.name),
                          );
                        }).toList(),
                        onChanged: (value) {
                          setDialogState(() {
                            selectedSubcategory = value;
                          });
                        },
                        validator: (value) {
                          if (selectedField == 'subcategory' && value == null) {
                            return 'Please select a subcategory';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                    ],

                    // Price Input
                    if (selectedField != null &&
                        selectedField!.startsWith('price')) ...[
                      CustomTextField(
                        label: selectedField == 'price_set'
                            ? 'New Price'
                            : selectedField == 'price_add'
                            ? 'Amount to Add'
                            : 'Multiplier',
                        hint: selectedField == 'price_set'
                            ? 'Enter new price (e.g., 100.00)'
                            : selectedField == 'price_add'
                            ? 'Enter amount to add (e.g., 10.00)'
                            : 'Enter multiplier (e.g., 1.1 for 10% increase)',
                        controller: priceController,
                        keyboardType: TextInputType.number,
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Please enter a value';
                          }
                          final num = double.tryParse(value);
                          if (num == null) {
                            return 'Please enter a valid number';
                          }
                          if (selectedField == 'price_multiply' && num <= 0) {
                            return 'Multiplier must be greater than 0';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),

                      // Preview Button
                      ElevatedButton.icon(
                        onPressed: () async {
                          if (!formKey.currentState!.validate()) return;

                          final value = double.parse(priceController.text);
                          final bulkEditService = BulkEditService();

                          // Capture context before async operation
                          final dialogContext = context;
                          if (!mounted) return;
                          try {
                            final previewData = await bulkEditService
                                .previewBulkEdit(
                                  itemIds: _selectedItemIds.toList(),
                                  newPrice: selectedField == 'price_set'
                                      ? value
                                      : null,
                                  priceAdjustment: selectedField == 'price_add'
                                      ? value
                                      : null,
                                  priceMultiplier:
                                      selectedField == 'price_multiply'
                                      ? value
                                      : null,
                                );

                            setDialogState(() {
                              preview = previewData;
                              showPreview = true;
                            });
                          } catch (e) {
                            if (mounted && dialogContext.mounted) {
                              Helpers.showErrorSnackbar(
                                dialogContext,
                                'Error generating preview: $e',
                              );
                            }
                          }
                        },
                        icon: const Icon(Icons.preview),
                        label: const Text('Preview Changes'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.blue[700],
                          foregroundColor: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],

                    // Preview Table
                    if (showPreview && preview.isNotEmpty) ...[
                      const Divider(color: Colors.white24),
                      const SizedBox(height: 12),
                      const Text(
                        'Preview:',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        constraints: const BoxConstraints(maxHeight: 300),
                        decoration: BoxDecoration(
                          color: Colors.grey[850],
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: SingleChildScrollView(
                          child: DataTable(
                            columnSpacing: 20,
                            headingRowColor: WidgetStateProperty.all(
                              Colors.grey[800],
                            ),
                            columns: const [
                              DataColumn(
                                label: Text(
                                  'Item',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              DataColumn(
                                label: Text(
                                  'Current',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              DataColumn(
                                label: Text(
                                  'New',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              DataColumn(
                                label: Text(
                                  'Change',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                            rows: preview.take(10).map((item) {
                              final change = item['change'] as double;
                              final percentChange =
                                  item['percentage_change'] as double;
                              return DataRow(
                                cells: [
                                  DataCell(
                                    SizedBox(
                                      width: 150,
                                      child: Text(
                                        item['description'] as String,
                                        style: const TextStyle(
                                          color: Colors.white70,
                                          fontSize: 12,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ),
                                  DataCell(
                                    Text(
                                      'R${item['current_price'].toStringAsFixed(2)}',
                                      style: const TextStyle(
                                        color: Colors.white70,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                  DataCell(
                                    Text(
                                      'R${item['new_price'].toStringAsFixed(2)}',
                                      style: const TextStyle(
                                        color: Colors.white70,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                  DataCell(
                                    Text(
                                      '${change >= 0 ? '+' : ''}R${change.toStringAsFixed(2)} (${percentChange.toStringAsFixed(1)}%)',
                                      style: TextStyle(
                                        color: change >= 0
                                            ? Colors.green
                                            : Colors.red,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                ],
                              );
                            }).toList(),
                          ),
                        ),
                      ),
                      if (preview.length > 10)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            'Showing 10 of ${preview.length} items',
                            style: const TextStyle(
                              color: Colors.white54,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      const SizedBox(height: 12),
                    ],
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text(
                'Cancel',
                style: TextStyle(color: Colors.white70),
              ),
            ),
            ElevatedButton(
              onPressed: () {
                if (formKey.currentState!.validate()) {
                  Navigator.pop(context, {
                    'field': selectedField,
                    'category': selectedCategory,
                    'subcategory': selectedSubcategory,
                    'value': priceController.text.isNotEmpty
                        ? priceController.text
                        : null,
                  });
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppConstants.primaryColor,
                foregroundColor: Colors.white,
              ),
              child: const Text('Apply Changes'),
            ),
          ],
        ),
      ),
    );

    if (result == null || !mounted) return;

    // Apply changes using BulkEditService
    await _applyBulkEditItems(result);
  }

  Future<void> _applyBulkEditItems(Map<String, dynamic> result) async {
    final field = result['field'] as String;
    final bulkEditService = BulkEditService();

    try {
      // Show progress indicator
      if (mounted) {
        showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (context) => const Center(
            child: Card(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 16),
                    Text('Updating items...'),
                  ],
                ),
              ),
            ),
          ),
        );
      }

      Map<String, int> updateResult;

      if (field.startsWith('price')) {
        final value = double.parse(result['value'] as String);
        updateResult = await bulkEditService.bulkEditItems(
          itemIds: _selectedItemIds.toList(),
          newPrice: field == 'price_set' ? value : null,
          priceAdjustment: field == 'price_add' ? value : null,
          priceMultiplier: field == 'price_multiply' ? value : null,
        );
      } else {
        updateResult = await bulkEditService.bulkEditItems(
          itemIds: _selectedItemIds.toList(),
          categoryName: field == 'category'
              ? result['category'] as String?
              : null,
          subcategoryName: field == 'subcategory'
              ? result['subcategory'] as String?
              : null,
        );
      }

      // Close progress dialog
      if (mounted) {
        Navigator.pop(context);
      }

      final successCount = updateResult['success'] ?? 0;
      final failCount = updateResult['failed'] ?? 0;

      // Reload data
      await _loadData();

      setState(() {
        _selectedItemIds.clear();
        _isMultiSelectMode = false;
      });

      if (mounted) {
        if (failCount == 0) {
          Helpers.showSuccessSnackbar(
            context,
            'Successfully updated $successCount item(s)',
          );
        } else {
          Helpers.showErrorSnackbar(
            context,
            'Updated $successCount item(s), failed to update $failCount item(s)',
          );
        }
      }
    } catch (e) {
      // Close progress dialog if open
      if (mounted && Navigator.canPop(context)) {
        Navigator.pop(context);
      }

      if (mounted) {
        Helpers.showErrorSnackbar(
          context,
          'Error updating items: ${e.toString()}',
        );
      }
    }
  }

  Future<void> _quickSetInStockWithSupplier() async {
    if (_selectedItemIds.isEmpty) {
      Helpers.showErrorSnackbar(context, 'No items selected');
      return;
    }

    // Check permission
    final permissionService = PermissionService();
    final canEdit = await permissionService.hasPermission(Permission.editItem);
    if (!canEdit) {
      if (mounted) {
        Helpers.showErrorSnackbar(context, 'No permission to edit items');
      }
      return;
    }

    if (!mounted) return;

    // Confirm action
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.grey[900],
        title: const Text(
          'Set In Stock With Supplier',
          style: TextStyle(color: Colors.white),
        ),
        content: Text(
          'Set "In Stock With Supplier" to Yes for ${_selectedItemIds.length} selected item(s)?',
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppConstants.primaryColor,
            ),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final bulkEditService = BulkEditService();

    try {
      // Show progress indicator
      if (mounted) {
        showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (context) => const Center(
            child: Card(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 16),
                    Text('Updating items...'),
                  ],
                ),
              ),
            ),
          ),
        );
      }

      final updateResult = await bulkEditService.bulkEditItems(
        itemIds: _selectedItemIds.toList(),
        inStockWithSupplier: true,
      );

      // Close progress dialog
      if (mounted) {
        Navigator.pop(context);
      }

      final successCount = updateResult['success'] ?? 0;
      final failCount = updateResult['failed'] ?? 0;

      // Reload data
      await _loadData();

      setState(() {
        _selectedItemIds.clear();
        _isMultiSelectMode = false;
      });

      if (mounted) {
        if (failCount == 0) {
          Helpers.showSuccessSnackbar(
            context,
            'Successfully set "In Stock With Supplier" to Yes for $successCount item(s)',
          );
        } else {
          Helpers.showErrorSnackbar(
            context,
            'Updated $successCount item(s), failed to update $failCount item(s)',
          );
        }
      }
    } catch (e) {
      // Close progress dialog if open
      if (mounted && Navigator.canPop(context)) {
        Navigator.pop(context);
      }

      if (mounted) {
        Helpers.showErrorSnackbar(
          context,
          'Error updating items: ${e.toString()}',
        );
      }
    }
  }

  // Removed old _showEditItemDialog - now using EditItemScreen for comprehensive editing

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: LoadingIndicator(message: 'Loading admin panel...'),
      );
    }

    return Scaffold(
      appBar: NavigationAppBar(
        title: 'Admin Panel',
        currentScreen: 'admin',
        backgroundColor: const Color(0xFFEF6C00), // Orange color as requested
        actions: [
          EnhancedNotificationBellNew(),
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white),
            onPressed: () {
              // Clear all cache before refreshing
              CacheService().clear();

              // If searchbox is empty, clear search and reset to show all items
              if (_searchQuery.isEmpty) {
                setState(() {
                  _searchQuery = '';
                  _searchController.clear();
                  _currentPage = 1; // Reset to first page
                });
              }

              _loadData();
              _loadNotificationCount();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Cache cleared and data refreshed'),
                  duration: Duration(seconds: 2),
                ),
              );
            },
            tooltip: 'Refresh & Clear Cache',
          ),
        ],
      ),
      drawer: AppDrawer(currentUser: _currentUser, currentScreen: 'admin'),
      body: Stack(
        children: [
          Column(
            children: [
              // Only show search bar when not in cards view and on Items tab
              if (!_showCardsView && _tabController.index == 0) ...[
                // Search Bar with Filter Button
                Padding(
                  padding: const EdgeInsets.fromLTRB(16.0, 16.0, 16.0, 16.0),
                  child: Row(
                    children: [
                      // Back button to return to cards view
                      IconButton(
                        icon: const Icon(
                          Icons.arrow_back,
                          color: Colors.white70,
                        ),
                        onPressed: () {
                          setState(() {
                            _showCardsView = true;
                            _currentPage = 1;
                          });
                        },
                        tooltip: 'Back to Admin Panel',
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.grey[900],
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: MouseRegion(
                          cursor: SystemMouseCursors.text,
                          onEnter: (_) {
                            setState(() {
                              _isSearchHovered = true;
                            });
                          },
                          onExit: (_) {
                            setState(() {
                              _isSearchHovered = false;
                            });
                          },
                          child: TextField(
                            controller: _searchController,
                            decoration: InputDecoration(
                              hintText: 'Search...',
                              prefixIcon: const Icon(
                                Icons.search,
                                color: Colors.white70,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: BorderSide(
                                  color: _isSearchHovered
                                      ? AppConstants.primaryColor.withValues(
                                          alpha: 0.5,
                                        )
                                      : Colors.grey.shade700,
                                ),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: BorderSide(
                                  color: _isSearchHovered
                                      ? AppConstants.primaryColor.withValues(
                                          alpha: 0.5,
                                        )
                                      : Colors.grey.shade700,
                                ),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: BorderSide(
                                  color: AppConstants.primaryColor,
                                  width: 2,
                                ),
                              ),
                              hoverColor: Colors.transparent,
                              filled: true,
                              fillColor: Colors.black,
                              hintStyle: const TextStyle(color: Colors.white70),
                            ),
                            style: const TextStyle(color: Colors.white),
                            onChanged: (value) {
                              setState(() {
                                _searchQuery = value;
                                _currentPage =
                                    1; // Reset to first page on search
                              });
                            },
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      // Filter button
                      Stack(
                        children: [
                          IconButton(
                            icon: Icon(
                              _showFilters
                                  ? Icons.filter_alt
                                  : Icons.filter_alt_outlined,
                              color: _filterCriteria.hasActiveFilters
                                  ? AppConstants.primaryColor
                                  : Colors.white70,
                            ),
                            onPressed: () {
                              setState(() {
                                _showFilters = !_showFilters;
                              });
                            },
                            tooltip: 'Filters',
                            style: IconButton.styleFrom(
                              backgroundColor: Colors.grey[900],
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                          ),
                          if (_filterCriteria.hasActiveFilters)
                            Positioned(
                              right: 8,
                              top: 8,
                              child: Container(
                                padding: const EdgeInsets.all(4),
                                decoration: const BoxDecoration(
                                  color: AppConstants.primaryColor,
                                  shape: BoxShape.circle,
                                ),
                                child: Text(
                                  _filterCriteria.activeFilterCount.toString(),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ] else if (!_showCardsView) ...[
                // Back button for Users and Requests tabs
                Padding(
                  padding: const EdgeInsets.fromLTRB(16.0, 16.0, 16.0, 16.0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      IconButton(
                        icon: const Icon(
                          Icons.arrow_back,
                          color: Colors.white70,
                        ),
                        onPressed: () {
                          setState(() {
                            _showCardsView = true;
                          });
                        },
                        tooltip: 'Back to Admin Panel',
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.grey[900],
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              // Filter Panel
              if (_showFilters && _tabController.index == 0)
                _buildFilterPanel(),

              // Tab Content or Cards View
              Expanded(
                child: _showCardsView
                    ? _buildCardsView()
                    : TabBarView(
                        controller: _tabController,
                        children: [
                          // Items Tab
                          _buildItemsTab(),

                          // Users Tab
                          _buildUsersTab(),

                          // User Requests Tab
                          const UserRequestsScreen(),
                        ],
                      ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // Removed _getImageUrl - no longer needed

  Widget _buildFilterPanel() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey[900],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppConstants.primaryColor.withValues(alpha: 0.3 * 255),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Advanced Filters',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Row(
                children: [
                  if (_filterCriteria.hasActiveFilters)
                    TextButton.icon(
                      onPressed: _clearFilters,
                      icon: const Icon(Icons.clear_all, size: 18),
                      label: const Text('Clear All'),
                      style: TextButton.styleFrom(
                        foregroundColor: AppConstants.errorColor,
                      ),
                    ),
                  if (_filterCriteria.hasActiveFilters)
                    TextButton.icon(
                      onPressed: _saveCurrentFiltersAsPreset,
                      icon: const Icon(Icons.save, size: 18),
                      label: const Text('Save Preset'),
                      style: TextButton.styleFrom(
                        foregroundColor: AppConstants.successColor,
                      ),
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Price Range Filter
          PriceRangeFilter(
            minPrice: _minPrice,
            maxPrice: _maxPrice,
            currentMin: _filterCriteria.minPrice ?? _minPrice,
            currentMax: _filterCriteria.maxPrice ?? _maxPrice,
            onPriceRangeChanged: (min, max) {
              setState(() {
                _filterCriteria = _filterCriteria.copyWith(
                  minPrice: min,
                  maxPrice: max,
                );
              });
            },
          ),
          const SizedBox(height: 16),

          // Category Filter
          if (_categories.isNotEmpty)
            CategoryFilter(
              selectedCategory: _filterCriteria.category,
              categories: _categories,
              onCategoryChanged: (category) {
                setState(() {
                  _filterCriteria = _filterCriteria.copyWith(
                    category: category,
                    clearCategory: category == null,
                  );
                });
              },
            ),
          const SizedBox(height: 16),

          // Has Image Filter
          Row(
            children: [
              Checkbox(
                value: _filterCriteria.hasImage ?? false,
                onChanged: (value) {
                  setState(() {
                    _filterCriteria = _filterCriteria.copyWith(
                      hasImage: value,
                      clearHasImage: value == null,
                    );
                  });
                },
                activeColor: AppConstants.primaryColor,
              ),
              const Text('Has Image', style: TextStyle(color: Colors.white)),
            ],
          ),
          const SizedBox(height: 16),

          // In Stock With Supplier Filter - Yes
          Row(
            children: [
              Checkbox(
                value: _filterCriteria.inStockWithSupplier == true,
                onChanged: (value) {
                  setState(() {
                    _filterCriteria = _filterCriteria.copyWith(
                      inStockWithSupplier: value == true ? true : null,
                      clearInStockWithSupplier: value != true,
                    );
                  });
                },
                activeColor: AppConstants.primaryColor,
              ),
              const Text(
                'In Stock With Supplier: Yes',
                style: TextStyle(color: Colors.white),
              ),
            ],
          ),

          // In Stock With Supplier Filter - No
          Row(
            children: [
              Checkbox(
                value: _filterCriteria.inStockWithSupplier == false,
                onChanged: (value) {
                  setState(() {
                    _filterCriteria = _filterCriteria.copyWith(
                      inStockWithSupplier: value == true ? false : null,
                      clearInStockWithSupplier: value != true,
                    );
                  });
                },
                activeColor: AppConstants.primaryColor,
              ),
              const Text(
                'In Stock With Supplier: No',
                style: TextStyle(color: Colors.white),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // In Stock With Us Filter - Yes
          Row(
            children: [
              Checkbox(
                value: _filterCriteria.inStockWithUs == true,
                onChanged: (value) {
                  setState(() {
                    _filterCriteria = _filterCriteria.copyWith(
                      inStockWithUs: value == true ? true : null,
                      clearInStockWithUs: value != true,
                    );
                  });
                },
                activeColor: AppConstants.primaryColor,
              ),
              const Text(
                'In Stock With Us: Yes',
                style: TextStyle(color: Colors.white),
              ),
            ],
          ),

          // In Stock With Us Filter - No
          Row(
            children: [
              Checkbox(
                value: _filterCriteria.inStockWithUs == false,
                onChanged: (value) {
                  setState(() {
                    _filterCriteria = _filterCriteria.copyWith(
                      inStockWithUs: value == true ? false : null,
                      clearInStockWithUs: value != true,
                    );
                  });
                },
                activeColor: AppConstants.primaryColor,
              ),
              const Text(
                'In Stock With Us: No',
                style: TextStyle(color: Colors.white),
              ),
            ],
          ),

          // Saved Presets
          if (_savedPresets.isNotEmpty) ...[
            const SizedBox(height: 16),
            const Text(
              'Saved Presets',
              style: TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _savedPresets.map((preset) {
                return InkWell(
                  onTap: () => _loadPreset(preset),
                  borderRadius: BorderRadius.circular(16),
                  child: Chip(
                    label: Text(preset.name),
                    deleteIcon: const Icon(Icons.close, size: 16),
                    onDeleted: () => _deletePreset(preset),
                    backgroundColor: AppConstants.accentColor,
                    labelStyle: const TextStyle(color: Colors.white),
                    deleteIconColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    avatar: const Icon(
                      Icons.filter_alt,
                      color: Colors.white,
                      size: 16,
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCardsView() {
    return Container(
      decoration: BoxDecoration(
        image: DecorationImage(
          image: AssetImage(AppConstants.coverPath),
          fit: BoxFit.cover,
          colorFilter: ColorFilter.mode(
            Colors.black.withAlpha(150),
            BlendMode.darken,
          ),
        ),
      ),
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const SizedBox(height: 40),
                // Title
                Text(
                  'Admin Panel',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 32,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 40),
                // Cards Grid
                LayoutBuilder(
                  builder: (context, constraints) {
                    final screenWidth = constraints.maxWidth;
                    // Account for padding (24.0 on each side = 48.0 total)
                    final availableWidth = screenWidth - 48.0;
                    final width = screenWidth > 900
                        ? 800.0
                        : (availableWidth * 0.95).clamp(0.0, availableWidth);
                    int crossAxisCount = 2;
                    double aspectRatio = 1.2;

                    if (screenWidth < 600) {
                      crossAxisCount = 1;
                      aspectRatio = 1.5;
                    }

                    return Center(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: width),
                        child: GridView.count(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          crossAxisCount: crossAxisCount,
                          crossAxisSpacing: 20,
                          mainAxisSpacing: 20,
                          childAspectRatio: aspectRatio,
                          children: [
                            // Items Card
                            CustomCard(
                              onTap: () {
                                setState(() {
                                  _showCardsView = false;
                                  _tabController.animateTo(0);
                                  _currentPage = 1;
                                });
                              },
                              color: AppConstants.orangeColor,
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.inventory_2,
                                    size: 48,
                                    color: Colors.white,
                                  ),
                                  const SizedBox(height: 16),
                                  Text(
                                    'Items',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    '${_items.length} items',
                                    style: TextStyle(
                                      color: Colors.white.withValues(
                                        alpha: 0.8,
                                      ),
                                      fontSize: 14,
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            // Users Card
                            CustomCard(
                              onTap: () {
                                setState(() {
                                  _showCardsView = false;
                                  _tabController.animateTo(1);
                                });
                              },
                              color: AppConstants.redBrownColor,
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.people,
                                    size: 48,
                                    color: Colors.white,
                                  ),
                                  const SizedBox(height: 16),
                                  Text(
                                    'Users Permissions',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    '${_users.length} users',
                                    style: TextStyle(
                                      color: Colors.white.withValues(
                                        alpha: 0.8,
                                      ),
                                      fontSize: 14,
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            // Requests Card
                            CustomCard(
                              onTap: () {
                                setState(() {
                                  _showCardsView = false;
                                  _tabController.animateTo(2);
                                });
                              },
                              color: AppConstants.darkOrangeColor,
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.pending_actions,
                                    size: 48,
                                    color: Colors.white,
                                  ),
                                  const SizedBox(height: 16),
                                  Text(
                                    'Requests',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildItemsTab() {
    // Calculate pagination
    final totalItems = _filteredItems.length;
    final totalPages = (totalItems / _itemsPerPageForPagination).ceil();
    final startIndex = (_currentPage - 1) * _itemsPerPageForPagination;
    final endIndex = (startIndex + _itemsPerPageForPagination).clamp(
      0,
      totalItems,
    );
    final displayedItems = _filteredItems.sublist(
      startIndex.clamp(0, totalItems),
      endIndex,
    );
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    if (_filteredItems.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.inventory_2_outlined,
              size: 64,
              color: colorScheme.onSurface.withValues(alpha: 0.38),
            ),
            const SizedBox(height: 16),
            Text(
              _searchQuery.isEmpty
                  ? 'No items found'
                  : 'No items match your search',
              style: theme.textTheme.bodyLarge?.copyWith(
                color: colorScheme.onSurface.withValues(alpha: 0.6),
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        // Items Count and Controls - Material 3 Card
        Card(
          margin: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      _searchQuery.isEmpty
                          ? 'Total Items: $totalItems'
                          : 'Found: $totalItems',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurface,
                      ),
                    ),
                    // Action buttons - Material 3 IconButtons
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Multi-select toggle
                        if (_isMultiSelectMode) ...[
                          // Select All button
                          IconButton(
                            icon: const Icon(Icons.select_all),
                            onPressed: _selectAllDisplayedItems,
                            tooltip: 'Select All on Page',
                            style: IconButton.styleFrom(
                              foregroundColor: colorScheme.primary,
                            ),
                          ),
                          // Quick action: Set In Stock With Supplier to Yes
                          IconButton(
                            icon: const Icon(Icons.inventory),
                            onPressed: _selectedItemIds.isEmpty
                                ? null
                                : _quickSetInStockWithSupplier,
                            tooltip:
                                'Set In Stock With Supplier to Yes (${_selectedItemIds.length})',
                            style: IconButton.styleFrom(
                              foregroundColor: Colors.green,
                            ),
                          ),
                          FilledButton.icon(
                            onPressed: _bulkEditItems,
                            icon: const Icon(Icons.edit, size: 18),
                            label: Text('Edit (${_selectedItemIds.length})'),
                            style: FilledButton.styleFrom(
                              backgroundColor: colorScheme.primaryContainer,
                              foregroundColor: colorScheme.onPrimaryContainer,
                            ),
                          ),
                          const SizedBox(width: 8),
                          FilledButton.icon(
                            onPressed: _bulkDeleteItems,
                            icon: const Icon(Icons.delete, size: 18),
                            label: Text('Delete (${_selectedItemIds.length})'),
                            style: FilledButton.styleFrom(
                              backgroundColor: colorScheme.errorContainer,
                              foregroundColor: colorScheme.onErrorContainer,
                            ),
                          ),
                          const SizedBox(width: 8),
                          OutlinedButton.icon(
                            onPressed: _toggleMultiSelectMode,
                            icon: const Icon(Icons.close, size: 18),
                            label: const Text('Cancel'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: colorScheme.onSurface,
                            ),
                          ),
                        ] else ...[
                          // Export button
                          IconButton(
                            icon: const Icon(Icons.download),
                            onPressed: _exportItemsToExcel,
                            tooltip: 'Export Items to Excel',
                            style: IconButton.styleFrom(
                              foregroundColor: colorScheme.onSurface,
                            ),
                          ),
                          // Import button
                          IconButton(
                            icon: const Icon(Icons.upload_file),
                            onPressed: _importProductsFromExcel,
                            tooltip: 'Import Products from Excel',
                            style: IconButton.styleFrom(
                              foregroundColor: colorScheme.onSurface,
                            ),
                          ),
                          // Add Item button - Material 3 FAB style
                          FilledButton.icon(
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute<Widget>(
                                  builder: (context) => AddItemScreen(
                                    onItemAdded: (item) {
                                      setState(() {
                                        _items.add(item);
                                      });
                                    },
                                  ),
                                ),
                              );
                            },
                            icon: const Icon(Icons.add, size: 20),
                            label: const Text('Add Item'),
                            style: FilledButton.styleFrom(
                              backgroundColor: colorScheme.primary,
                              foregroundColor: colorScheme.onPrimary,
                            ),
                          ),
                          const SizedBox(width: 8),
                          // Multi-select toggle
                          OutlinedButton.icon(
                            onPressed: _toggleMultiSelectMode,
                            icon: const Icon(Icons.checklist, size: 18),
                            label: const Text('Select'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: colorScheme.onSurface,
                            ),
                          ),
                          const SizedBox(width: 8),
                          // View toggle - Material 3 SegmentedButton
                          SegmentedButton<bool>(
                            segments: const [
                              ButtonSegment<bool>(
                                value: true,
                                label: Text('Grid'),
                                icon: Icon(Icons.grid_view, size: 18),
                              ),
                              ButtonSegment<bool>(
                                value: false,
                                label: Text('List'),
                                icon: Icon(Icons.list, size: 18),
                              ),
                            ],
                            selected: {_isGridView},
                            onSelectionChanged: (Set<bool> newSelection) {
                              setState(() {
                                _isGridView = newSelection.first;
                                _currentPage = 1;
                              });
                            },
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                // Items per page selector and pagination info
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Items per page dropdown - Material 3 DropdownMenu
                    Row(
                      children: [
                        Text(
                          'Items per page: ',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colorScheme.onSurface,
                          ),
                        ),
                        DropdownMenu<int>(
                          initialSelection: _itemsPerPageForPagination,
                          dropdownMenuEntries: _itemsPerPageOptions
                              .map((int value) => DropdownMenuEntry<int>(
                                    value: value,
                                    label: value.toString(),
                                  ))
                              .toList(),
                          onSelected: (int? newValue) {
                            if (newValue != null) {
                              setState(() {
                                _itemsPerPageForPagination = newValue;
                                _currentPage = 1; // Reset to first page
                              });
                            }
                          },
                          menuStyle: MenuStyle(
                            backgroundColor: WidgetStateProperty.all(
                              colorScheme.surfaceContainerHighest,
                            ),
                          ),
                        ),
                      ],
                    ),
                    // Pagination info
                    if (totalPages > 0)
                      Text(
                        'Page $_currentPage of $totalPages (${startIndex + 1}-$endIndex of $totalItems)',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurface.withValues(alpha: 0.6),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        // Items List or Grid
        Expanded(
          child: RefreshIndicator(
            onRefresh: _loadData,
            color: colorScheme.primary,
            child: _isGridView
                ? _buildGridView(displayedItems)
                : _buildListView(displayedItems),
          ),
        ),
        // Pagination Controls - Material 3
        if (totalPages > 1)
          Card(
            margin: const EdgeInsets.symmetric(
              horizontal: 16.0,
              vertical: 8.0,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    icon: const Icon(Icons.first_page),
                    onPressed: _currentPage > 1
                        ? () {
                            setState(() {
                              _currentPage = 1;
                            });
                          }
                        : null,
                    tooltip: 'First Page',
                    style: IconButton.styleFrom(
                      foregroundColor: colorScheme.onSurface,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.chevron_left),
                    onPressed: _currentPage > 1
                        ? () {
                            setState(() {
                              _currentPage--;
                            });
                          }
                        : null,
                    tooltip: 'Previous Page',
                    style: IconButton.styleFrom(
                      foregroundColor: colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(width: 8),
                  // Page numbers - Material 3 FilledButton for active, OutlinedButton for inactive
                  ...List.generate(totalPages > 10 ? 10 : totalPages, (index) {
                    int pageNumber;
                    if (totalPages <= 10) {
                      pageNumber = index + 1;
                    } else {
                      // Show pages around current page
                      int startPage = (_currentPage - 5).clamp(1, totalPages - 9);
                      pageNumber = startPage + index;
                    }
                    final isSelected = _currentPage == pageNumber;
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4.0),
                      child: isSelected
                          ? FilledButton(
                              onPressed: () {
                                setState(() {
                                  _currentPage = pageNumber;
                                });
                              },
                              style: FilledButton.styleFrom(
                                backgroundColor: colorScheme.primary,
                                foregroundColor: colorScheme.onPrimary,
                                minimumSize: const Size(40, 40),
                                padding: EdgeInsets.zero,
                              ),
                              child: Text(pageNumber.toString()),
                            )
                          : OutlinedButton(
                              onPressed: () {
                                setState(() {
                                  _currentPage = pageNumber;
                                });
                              },
                              style: OutlinedButton.styleFrom(
                                foregroundColor: colorScheme.onSurface,
                                minimumSize: const Size(40, 40),
                                padding: EdgeInsets.zero,
                              ),
                              child: Text(pageNumber.toString()),
                            ),
                    );
                  }),
                  const SizedBox(width: 8),
                  IconButton(
                    icon: const Icon(Icons.chevron_right),
                    onPressed: _currentPage < totalPages
                        ? () {
                            setState(() {
                              _currentPage++;
                            });
                          }
                        : null,
                    tooltip: 'Next Page',
                    style: IconButton.styleFrom(
                      foregroundColor: colorScheme.onSurface,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.last_page),
                    onPressed: _currentPage < totalPages
                        ? () {
                            setState(() {
                              _currentPage = totalPages;
                            });
                          }
                        : null,
                    tooltip: 'Last Page',
                    style: IconButton.styleFrom(
                      foregroundColor: colorScheme.onSurface,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildListView(List<ItemModel> displayedItems) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: displayedItems.length,
      itemBuilder: (context, index) {
        final item = displayedItems[index];
        final isSelected = _selectedItemIds.contains(item.id);
        return Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Card(
            elevation: 2,
            child: InkWell(
              onTap: _isMultiSelectMode
                  ? () => _toggleItemSelection(item.id)
                  : () async {
                      final updatedItem = await Navigator.push<ItemModel>(
                        context,
                        MaterialPageRoute<ItemModel>(
                          builder: (context) => ItemDetailScreen(item: item),
                        ),
                      );
                      // If item was updated, reload the items list
                      if (updatedItem != null && mounted) {
                        _loadData();
                      }
                    },
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Stack(
                  children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Item Image or Icon - Material 3 styling
                        if (item.images != null && item.images!.isNotEmpty)
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.network(
                              item.images!.first,
                              width: 80,
                              height: 80,
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stackTrace) {
                                return Container(
                                  width: 80,
                                  height: 80,
                                  decoration: BoxDecoration(
                                    color: colorScheme.surfaceContainerHighest,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Icon(
                                    Icons.image_not_supported,
                                    color: colorScheme.onSurface.withValues(alpha: 0.38),
                                    size: 40,
                                  ),
                                );
                              },
                            ),
                          )
                        else
                          Container(
                            width: 80,
                            height: 80,
                            decoration: BoxDecoration(
                              color: colorScheme.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              Icons.inventory_2,
                              color: colorScheme.onSurface.withValues(alpha: 0.38),
                              size: 40,
                            ),
                          ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.description,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: colorScheme.onSurface,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                runSpacing: 4,
                                children: [
                                  if (item.modelNumber != null &&
                                      !item.noModelNumber)
                                    FilterChip(
                                      label: Text('Model: ${item.modelNumber}'),
                                      avatar: const Icon(Icons.confirmation_number, size: 16),
                                      selected: false,
                                      onSelected: null,
                                      showCheckmark: false,
                                      backgroundColor: colorScheme.primaryContainer.withValues(alpha: 0.3),
                                      labelStyle: TextStyle(
                                        color: colorScheme.onSurface,
                                        fontSize: 12,
                                      ),
                                    ),
                                  // Discontinued badge - Material 3 Chip
                                  if (item.isDiscontinued)
                                    FilterChip(
                                      label: const Text('Discontinued'),
                                      avatar: const Icon(Icons.cancel, size: 16, color: Colors.red),
                                      selected: false,
                                      onSelected: null,
                                      showCheckmark: false,
                                      backgroundColor: Colors.red.withValues(alpha: 0.1),
                                      labelStyle: const TextStyle(
                                        color: Colors.red,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  // Stock status badges - Material 3 Chips
                                  if (item.inStockWithUs)
                                    FilterChip(
                                      label: Text(
                                        item.stockQuantity != null
                                            ? 'In Stock (${item.stockQuantity})'
                                            : 'In Stock',
                                      ),
                                      avatar: const Icon(Icons.warehouse, size: 16, color: Colors.green),
                                      selected: false,
                                      onSelected: null,
                                      showCheckmark: false,
                                      backgroundColor: Colors.green.withValues(alpha: 0.1),
                                      labelStyle: const TextStyle(
                                        color: Colors.green,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  // Supplier Code - Material 3 Chip
                                  FilterChip(
                                    label: Text(item.supplierCode),
                                    selected: false,
                                    onSelected: null,
                                    showCheckmark: false,
                                    backgroundColor: Colors.orange.withValues(alpha: 0.1),
                                    labelStyle: const TextStyle(
                                      color: Colors.orange,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  // At Supplier - Material 3 Chip
                                  if (item.inStockWithSupplier)
                                    FilterChip(
                                      label: const Text('At Supplier'),
                                      avatar: const Icon(Icons.local_shipping, size: 16, color: Colors.orange),
                                      selected: false,
                                      onSelected: null,
                                      showCheckmark: false,
                                      backgroundColor: Colors.orange.withValues(alpha: 0.1),
                                      labelStyle: const TextStyle(
                                        color: Colors.orange,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Divider(
                                color: colorScheme.outline.withValues(alpha: 0.12),
                                height: 1,
                              ),
                              const SizedBox(height: 8),
                              // Additional Information - Material 3 ListTile style
                              Wrap(
                                spacing: 12,
                                runSpacing: 6,
                                children: [
                                  // Category
                                  if (item.categoryName != null)
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.category,
                                          size: 16,
                                          color: colorScheme.onSurface.withValues(alpha: 0.6),
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          item.categoryName!,
                                          style: theme.textTheme.bodySmall?.copyWith(
                                            color: colorScheme.onSurface.withValues(alpha: 0.7),
                                          ),
                                        ),
                                      ],
                                    ),
                                  // Subcategory
                                  if (item.subcategoryName != null)
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.subdirectory_arrow_right,
                                          size: 16,
                                          color: colorScheme.onSurface.withValues(alpha: 0.6),
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          item.subcategoryName!,
                                          style: theme.textTheme.bodySmall?.copyWith(
                                            color: colorScheme.onSurface.withValues(alpha: 0.7),
                                          ),
                                        ),
                                      ],
                                    ),
                                  // Model Number
                                  if (item.modelNumber != null &&
                                      !item.noModelNumber)
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.confirmation_number,
                                          size: 16,
                                          color: colorScheme.onSurface.withValues(alpha: 0.6),
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          item.modelNumber!,
                                          style: theme.textTheme.bodySmall?.copyWith(
                                            color: colorScheme.onSurface.withValues(alpha: 0.7),
                                          ),
                                        ),
                                      ],
                                    ),
                                  // Supplier Name
                                  if (item.supplierName.isNotEmpty)
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.business,
                                          size: 16,
                                          color: colorScheme.onSurface.withValues(alpha: 0.6),
                                        ),
                                        const SizedBox(width: 4),
                                        Flexible(
                                          child: Text(
                                            item.supplierName,
                                            style: theme.textTheme.bodySmall?.copyWith(
                                              color: colorScheme.onSurface.withValues(alpha: 0.7),
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              // Manufacturer Information Link - Material 3 TextButton
                              if (item.manufacturerUrl != null &&
                                  item.manufacturerUrl!.isNotEmpty)
                                TextButton.icon(
                                  onPressed: () async {
                                    try {
                                      String url = item.manufacturerUrl!;
                                      // Ensure URL has a scheme
                                      if (!url.startsWith('http://') &&
                                          !url.startsWith('https://')) {
                                        url = 'https://$url';
                                      }
                                      final uri = Uri.parse(url);
                                      if (await canLaunchUrl(uri)) {
                                        await launchUrl(
                                          uri,
                                          mode: LaunchMode.externalApplication,
                                        );
                                      } else {
                                        _showErrorSnackbarIfMounted(
                                          'Could not open URL: $url',
                                        );
                                      }
                                    } catch (e) {
                                      _showErrorSnackbarIfMounted(
                                        'Error opening URL: ${e.toString()}',
                                      );
                                    }
                                  },
                                  icon: const Icon(Icons.link, size: 16),
                                  label: const Text('Product manufacturer information'),
                                  style: TextButton.styleFrom(
                                    foregroundColor: colorScheme.primary,
                                  ),
                                ),
                              const SizedBox(height: 8),
                              // Stock status badges - Material 3 Chips
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  // In Stock With Us
                                  if (item.inStockWithUs)
                                    FilterChip(
                                      label: Text(
                                        item.stockQuantity != null
                                            ? 'In Stock: ${item.stockQuantity}'
                                            : 'In Stock',
                                      ),
                                      selected: false,
                                      onSelected: null,
                                      showCheckmark: false,
                                      backgroundColor: Colors.green.withValues(alpha: 0.1),
                                      labelStyle: const TextStyle(
                                        color: Colors.green,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  // At Supplier - Material 3 Chip
                                  if (item.inStockWithSupplier)
                                    FilterChip(
                                      label: const Text('At Supplier'),
                                      selected: false,
                                      onSelected: null,
                                      showCheckmark: false,
                                      backgroundColor: Colors.orange.withValues(alpha: 0.1),
                                      labelStyle: const TextStyle(
                                        color: Colors.orange,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  // Discontinued - Material 3 Chip
                                  if (item.isDiscontinued)
                                    FilterChip(
                                      label: const Text('Discontinued'),
                                      selected: false,
                                      onSelected: null,
                                      showCheckmark: false,
                                      backgroundColor: Colors.red.withValues(alpha: 0.1),
                                      labelStyle: const TextStyle(
                                        color: Colors.red,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              Helpers.formatCurrency(item.unitPrice),
                              style: theme.textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.bold,
                                color: colorScheme.onSurface,
                              ),
                            ),
                            if (item.images != null && item.images!.length > 1)
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Chip(
                                  label: Text('+${item.images!.length - 1} more'),
                                  avatar: const Icon(Icons.image, size: 16),
                                  backgroundColor: Colors.green.withValues(alpha: 0.1),
                                  labelStyle: TextStyle(
                                    color: Colors.green,
                                    fontSize: 10,
                                  ),
                                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0),
                                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                    // Admin Action Buttons - Material 3
                    if (!_isMultiSelectMode) ...[
                      const SizedBox(height: 12),
                      Divider(color: colorScheme.outline.withValues(alpha: 0.12)),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          OutlinedButton.icon(
                            onPressed: () => _navigateToEditItem(item),
                            icon: const Icon(Icons.edit, size: 18),
                            label: const Text('Edit'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: colorScheme.primary,
                            ),
                          ),
                          const SizedBox(width: 8),
                          OutlinedButton.icon(
                            onPressed: () => _deleteItem(item),
                            icon: const Icon(Icons.delete, size: 18),
                            label: const Text('Delete'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: colorScheme.error,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
                // Selection checkbox overlay - Material 3
                if (_isMultiSelectMode)
                  Positioned(
                    top: 8,
                    right: 8,
                    child: Card(
                      elevation: 4,
                      shape: const CircleBorder(),
                      child: Checkbox(
                        value: isSelected,
                        onChanged: (_) => _toggleItemSelection(item.id),
                        fillColor: WidgetStateProperty.resolveWith<Color>((Set<WidgetState> states) {
                          if (states.contains(WidgetState.selected)) {
                            return colorScheme.primary;
                          }
                          return Colors.transparent;
                        }),
                        checkColor: colorScheme.onPrimary,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
      },
    );
  }

  Widget _buildGridView(List<ItemModel> displayedItems) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    
    return LayoutBuilder(
      builder: (context, constraints) {
        // Determine if we should use grid layout
        final useGridLayout = constraints.maxWidth >= 900;

        if (useGridLayout && _isGridView) {
          // Grid layout for larger screens - Material 3 Cards
          return GridView.builder(
            padding: const EdgeInsets.all(16),
            gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 450,
              crossAxisSpacing: 16,
              mainAxisSpacing: 16,
              childAspectRatio: 1.75,
            ),
            itemCount: displayedItems.length,
            itemBuilder: (context, index) {
              final item = displayedItems[index];
              final isSelected = _selectedItemIds.contains(item.id);
              return Card(
                elevation: 2,
                child: InkWell(
                  onTap: _isMultiSelectMode
                      ? () => _toggleItemSelection(item.id)
                      : () async {
                          final updatedItem = await Navigator.push<ItemModel>(
                            context,
                            MaterialPageRoute<ItemModel>(
                              builder: (context) => ItemDetailScreen(item: item),
                            ),
                          );
                          // If item was updated, reload the items list
                          if (updatedItem != null && mounted) {
                            _loadData();
                          }
                        },
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Stack(
                      children: [
                        _buildItemCard(item),
                        if (_isMultiSelectMode)
                          Positioned(
                            top: 4,
                            right: 4,
                            child: Card(
                              elevation: 4,
                              shape: const CircleBorder(),
                              child: Checkbox(
                                value: isSelected,
                                onChanged: (_) => _toggleItemSelection(item.id),
                                fillColor: WidgetStateProperty.resolveWith<Color>((Set<WidgetState> states) {
                                  if (states.contains(WidgetState.selected)) {
                                    return colorScheme.primary;
                                  }
                                  return Colors.transparent;
                                }),
                                checkColor: colorScheme.onPrimary,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              );
            },
          );
        } else {
          // List layout for smaller screens or when list view is selected
          return _buildListView(displayedItems);
        }
      },
    );
  }

  Widget _buildItemCard(ItemModel item) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Item Image or Icon - Material 3 styling
            if (item.images != null && item.images!.isNotEmpty)
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.network(
                  item.images!.first,
                  width: 70,
                  height: 70,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) {
                    return Container(
                      width: 70,
                      height: 70,
                      decoration: BoxDecoration(
                        color: colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        Icons.image_not_supported,
                        color: colorScheme.onSurface.withValues(alpha: 0.38),
                        size: 28,
                      ),
                    );
                  },
                ),
              )
            else
              Container(
                width: 70,
                height: 70,
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.inventory_2,
                  color: colorScheme.onSurface.withValues(alpha: 0.38),
                  size: 28,
                ),
              ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Product Name/Description - Material 3 typography
                  Text(
                    item.description,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: colorScheme.onSurface,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 6),
                  // Price Row - Material 3 typography
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          Helpers.formatCurrency(item.unitPrice),
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: colorScheme.onSurface,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Divider(color: colorScheme.outline.withValues(alpha: 0.12), height: 1),
        const SizedBox(height: 6),
        // Additional Information Section - Material 3 typography
        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: [
            // Category
            if (item.categoryName != null)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.category,
                    size: 14,
                    color: colorScheme.onSurface.withValues(alpha: 0.6),
                  ),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      item.categoryName!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurface.withValues(alpha: 0.7),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            // Subcategory
            if (item.subcategoryName != null)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.subdirectory_arrow_right,
                    size: 14,
                    color: colorScheme.onSurface.withValues(alpha: 0.6),
                  ),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      item.subcategoryName!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurface.withValues(alpha: 0.7),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            // Model Number
            if (item.modelNumber != null &&
                item.modelNumber!.isNotEmpty &&
                !item.noModelNumber)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.confirmation_number,
                    size: 14,
                    color: colorScheme.onSurface.withValues(alpha: 0.6),
                  ),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      item.modelNumber!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurface.withValues(alpha: 0.7),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            // Supplier Name
            if (item.supplierName.isNotEmpty)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.business,
                    size: 14,
                    color: colorScheme.onSurface.withValues(alpha: 0.6),
                  ),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      item.supplierName,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurface.withValues(alpha: 0.7),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
          ],
        ),
        const SizedBox(height: 6),
        // Manufacturer Information Link - Material 3 TextButton
        if (item.manufacturerUrl != null && item.manufacturerUrl!.isNotEmpty)
          TextButton.icon(
            onPressed: () async {
              try {
                String url = item.manufacturerUrl!;
                // Ensure URL has a scheme
                if (!url.startsWith('http://') && !url.startsWith('https://')) {
                  url = 'https://$url';
                }
                final uri = Uri.parse(url);
                if (await canLaunchUrl(uri)) {
                  await launchUrl(uri, mode: LaunchMode.externalApplication);
                } else {
                  _showErrorSnackbarIfMounted('Could not open URL: $url');
                }
              } catch (e) {
                _showErrorSnackbarIfMounted(
                  'Error opening URL: ${e.toString()}',
                );
              }
            },
            icon: const Icon(Icons.link, size: 14),
            label: const Text('Product manufacturer information'),
            style: TextButton.styleFrom(
              foregroundColor: colorScheme.primary,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ),
        const SizedBox(height: 6),
        // Stock status badges - Material 3 Chips
        Wrap(
          spacing: 4,
          runSpacing: 4,
          children: [
            // In Stock With Us
            if (item.inStockWithUs)
              FilterChip(
                label: Text(
                  item.stockQuantity != null
                      ? 'In Stock: ${item.stockQuantity}'
                      : 'In Stock',
                ),
                selected: false,
                onSelected: null,
                showCheckmark: false,
                backgroundColor: Colors.green.withValues(alpha: 0.1),
                labelStyle: const TextStyle(
                  color: Colors.green,
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                ),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 0),
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            // Supplier Code - Material 3 Chip
            FilterChip(
              label: Text(item.supplierCode),
              selected: false,
              onSelected: null,
              showCheckmark: false,
              backgroundColor: Colors.orange.withValues(alpha: 0.1),
              labelStyle: const TextStyle(
                color: Colors.orange,
                fontSize: 10,
                fontWeight: FontWeight.w600,
              ),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 0),
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            // At Supplier - Material 3 Chip
            if (item.inStockWithSupplier)
              FilterChip(
                label: const Text('At Supplier'),
                selected: false,
                onSelected: null,
                showCheckmark: false,
                backgroundColor: Colors.orange.withValues(alpha: 0.1),
                labelStyle: const TextStyle(
                  color: Colors.orange,
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                ),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 0),
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            // Discontinued - Material 3 Chip
            if (item.isDiscontinued)
              FilterChip(
                label: const Text('Discontinued'),
                selected: false,
                onSelected: null,
                showCheckmark: false,
                backgroundColor: Colors.red.withValues(alpha: 0.1),
                labelStyle: const TextStyle(
                  color: Colors.red,
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                ),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 0),
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
          ],
        ),
      ],
    );
  }

  // Method to toggle user active status
  Future<void> _toggleUserActiveStatus(UserModel user) async {
    // Check permission first
    final permissionService = PermissionService();
    final targetPermission = user.isActive
        ? Permission.deactivateUser
        : Permission.activateUser;
    final hasPermission = await permissionService.hasPermission(
      targetPermission,
    );

    if (!hasPermission) {
      if (mounted) {
        Helpers.showErrorSnackbar(
          context,
          'No permission to ${user.isActive ? "deactivate" : "activate"} users',
        );
      }
      return;
    }

    if (!mounted) return;
    // Get the auth service before the async gap
    final authService = Provider.of<AuthService>(context, listen: false);

    try {
      // This is a placeholder - you'll need to implement this method in AuthService
      await authService.toggleUserActiveStatus(user.id, !user.isActive);

      // Refresh the user list
      if (mounted) {
        await _loadData();
      }

      if (mounted) {
        Helpers.showSuccessSnackbar(
          context,
          '${user.fullName}\'s status updated successfully',
        );
      }
    } catch (e) {
      if (mounted) {
        Helpers.showErrorSnackbar(
          context,
          'Error updating user status: ${e.toString()}',
        );
      }
    }
  }

  // Method to delete a user
  Future<void> _deleteUser(UserModel user) async {
    // Get the auth service before any async operations
    final authService = Provider.of<AuthService>(context, listen: false);
    final userName = user.fullName; // Store user name for later use

    // Show confirmation dialog
    final confirmed =
        await confirm_dialog.ConfirmationDialog.showDeleteConfirmation(
          context,
          itemName: userName,
          additionalMessage:
              'This action cannot be undone. The user will be permanently removed from the system.',
        );

    if (!confirmed) return;

    try {
      // Deactivate user instead of deleting (per business rules)
      await authService.revokeUserAccess(user.id);

      // Refresh the user list
      if (mounted) {
        await _loadData();
      }

      if (mounted) {
        Helpers.showSuccessSnackbar(context, '$userName has been deleted');
      }
    } catch (e) {
      if (mounted) {
        Helpers.showErrorSnackbar(
          context,
          'Error deleting user: ${e.toString()}',
        );
      }
    }
  }

  // Method to revoke user access
  Future<void> _revokeUserAccess(UserModel user) async {
    // Get the auth service before any async operations
    final authService = Provider.of<AuthService>(context, listen: false);
    final userName = user.fullName; // Store user name for later use

    // Show confirmation dialog
    final confirmed =
        await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text('Revoke access for $userName?'),
            content: const Text(
              'This will prevent the user from logging in but will keep their account in the system.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              TextButton(
                style: TextButton.styleFrom(foregroundColor: Colors.orange),
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Revoke Access'),
              ),
            ],
          ),
        ) ??
        false;

    if (!confirmed) return;

    try {
      // This is a placeholder - you'll need to implement this method in AuthService
      await authService.revokeUserAccess(user.id);

      // Refresh the user list
      await _loadData();

      if (mounted) {
        Helpers.showSuccessSnackbar(context, 'Access revoked for $userName');
      }
    } catch (e) {
      if (mounted) {
        Helpers.showErrorSnackbar(
          context,
          'Error revoking access: ${e.toString()}',
        );
      }
    }
  }

  // Method to reset user password
  Future<void> _resetUserPassword(UserModel user) async {
    // Check permission first
    final permissionService = PermissionService();
    final hasPermission = await permissionService.hasPermission(
      Permission.resetUserPassword,
    );

    if (!hasPermission) {
      if (mounted) {
        Helpers.showErrorSnackbar(
          context,
          'No permission to reset user passwords',
        );
      }
      return;
    }

    if (!mounted) return;
    // Get the auth service before any async operations
    final authService = Provider.of<AuthService>(context, listen: false);
    final userName = user.fullName;

    // Show confirmation dialog with PIN generation
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      barrierDismissible: false,
      builder: (context) => _ResetPasswordDialog(userName: userName),
    );

    if (result == null || result['confirmed'] != true) return;

    final newPin = result['pin'] as String;

    try {
      // Call the auth service to reset password
      await authService.resetPin(user.id, newPin);

      // Refresh the user list
      await _loadData();

      if (mounted) {
        // Show success dialog with the PIN
        await showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            backgroundColor: Colors.grey[900],
            title: Row(
              children: [
                Icon(Icons.check_circle, color: AppConstants.successColor),
                const SizedBox(width: 8),
                const Text(
                  'Password Reset Successful',
                  style: TextStyle(color: Colors.white),
                ),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'New PIN for $userName:',
                  style: TextStyle(color: Colors.grey[400]),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.black,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppConstants.primaryColor),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        newPin,
                        style: const TextStyle(
                          color: AppConstants.primaryColor,
                          fontSize: 32,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 8,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(
                          Icons.copy,
                          color: AppConstants.primaryColor,
                        ),
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: newPin));
                          Helpers.showSuccessSnackbar(
                            context,
                            'PIN copied to clipboard',
                          );
                        },
                        tooltip: 'Copy PIN',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Please provide this PIN to the user securely.',
                  style: TextStyle(color: Colors.grey[400], fontSize: 12),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Close'),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        Helpers.showErrorSnackbar(
          context,
          'Error resetting password: ${e.toString()}',
        );
      }
    }
  }

  // Method to view user details - Material 3 Design
  void _viewUserDetails(UserModel user) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    
    showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(28),
        ),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 500),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header with gradient
              Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      colorScheme.primary,
                      colorScheme.primaryContainer,
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(28),
                    topRight: Radius.circular(28),
                  ),
                ),
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    // Profile Picture
                    Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: colorScheme.onPrimary,
                          width: 4,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.2),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: CircleAvatar(
                        radius: 50,
                        backgroundColor: colorScheme.surface,
                        backgroundImage: user.profilePicture != null
                            ? NetworkImage(user.profilePicture!)
                            : null,
                        child: user.profilePicture == null
                            ? Icon(
                                Icons.person,
                                size: 50,
                                color: colorScheme.primary,
                              )
                            : null,
                      ),
                    ),
                    const SizedBox(height: 16),
                    // User Name
                    Text(
                      user.fullName,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        color: colorScheme.onPrimary,
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    if (user.email != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        user.email!,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colorScheme.onPrimary.withValues(alpha: 0.9),
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ],
                ),
              ),
              // Content
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Status Badge
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: user.isActive
                              ? colorScheme.primaryContainer
                              : colorScheme.errorContainer,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              user.isActive
                                  ? Icons.check_circle
                                  : Icons.cancel,
                              size: 18,
                              color: user.isActive
                                  ? colorScheme.onPrimaryContainer
                                  : colorScheme.onErrorContainer,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              user.isActive ? 'Active' : 'Inactive',
                              style: theme.textTheme.labelLarge?.copyWith(
                                color: user.isActive
                                    ? colorScheme.onPrimaryContainer
                                    : colorScheme.onErrorContainer,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      // Details Section
                      _buildM3DetailCard(
                        theme,
                        colorScheme,
                        Icons.person_outline,
                        'Personal Information',
                        [
                          _buildM3DetailItem(
                            theme,
                            colorScheme,
                            Icons.badge,
                            'Role',
                            user.isAdmin ? 'Administrator' : 'Standard User',
                          ),
                          if (user.contactNumber != null &&
                              user.contactNumber!.isNotEmpty)
                            _buildM3DetailItem(
                              theme,
                              colorScheme,
                              Icons.phone,
                              'Contact Number',
                              user.contactNumber!,
                            ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      // Security Section
                      _buildM3DetailCard(
                        theme,
                        colorScheme,
                        Icons.security,
                        'Security & Access',
                        [
                          _buildM3DetailItem(
                            theme,
                            colorScheme,
                            Icons.lock_outline,
                            'PIN',
                            '****',
                          ),
                          if (user.isLocked ||
                              Helpers.isUserLocked(user.lockedUntil))
                            _buildM3DetailItem(
                              theme,
                              colorScheme,
                              Icons.lock_clock,
                              'Account Locked',
                              user.lockedUntil != null
                                  ? 'Until ${Helpers.formatDate(user.lockedUntil!)}'
                                  : 'Yes',
                              isWarning: true,
                            ),
                          if (user.failedAttempts > 0)
                            _buildM3DetailItem(
                              theme,
                              colorScheme,
                              Icons.warning_amber_rounded,
                              'Failed Login Attempts',
                              user.failedAttempts.toString(),
                              isWarning: true,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              // Actions
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerHighest,
                  borderRadius: const BorderRadius.only(
                    bottomLeft: Radius.circular(28),
                    bottomRight: Radius.circular(28),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    FilledButton.icon(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close, size: 18),
                      label: const Text('Close'),
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 24,
                          vertical: 12,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Helper method to build Material 3 detail card
  Widget _buildM3DetailCard(
    ThemeData theme,
    ColorScheme colorScheme,
    IconData icon,
    String title,
    List<Widget> children,
  ) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: colorScheme.outline.withValues(alpha: 0.2),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    icon,
                    size: 20,
                    color: colorScheme.onPrimaryContainer,
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: colorScheme.onSurface,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            ...children,
          ],
        ),
      ),
    );
  }

  // Helper method to build Material 3 detail item
  Widget _buildM3DetailItem(
    ThemeData theme,
    ColorScheme colorScheme,
    IconData icon,
    String label,
    String value, {
    bool isWarning = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            icon,
            size: 20,
            color: isWarning
                ? colorScheme.error
                : colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: isWarning
                        ? colorScheme.error
                        : colorScheme.onSurface,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Helper method to safely show error snackbar after async operations
  void _showErrorSnackbarIfMounted(String message) {
    if (mounted) {
      Helpers.showErrorSnackbar(context, message);
    }
  }

  // Method to edit user information
  Future<void> _editUserInfo(UserModel user) async {
    if (!mounted) return;
    
    // Check permission first
    final permissionService = PermissionService();
    final hasPermission = await permissionService.hasPermission(
      Permission.editUser,
    );

    if (!hasPermission) {
      if (mounted) {
        Helpers.showErrorSnackbar(context, 'No permission to edit users');
      }
      return;
    }

    if (!mounted) return;
    
    // Navigate to edit screen
    await Navigator.push(
      context,
      MaterialPageRoute<Widget>(
        builder: (context) => EditUserScreen(
          user: user,
          onUserUpdated: (updatedUser) {
            // Refresh the user list after update
            if (mounted) {
              _loadData();
            }
          },
        ),
      ),
    );
  }

  // Method to manage user permissions
  void _manageUserPermissions(UserModel user) {
    Navigator.push(
      context,
      MaterialPageRoute<Widget>(
        builder: (context) => ManageUserPermissionsScreen(
          user: user,
          onPermissionsUpdated: () {
            // Refresh the user list after permissions update
            _loadData();
          },
        ),
      ),
    );
  }

  Widget _buildUsersTab() {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Stack(
      children: [
        if (_filteredUsers.isEmpty)
          Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.people_outline,
                  size: 64,
                  color: colorScheme.onSurface.withValues(alpha: 0.5),
                ),
                const SizedBox(height: 16),
                Text(
                  'No users found',
                  style: textTheme.headlineSmall?.copyWith(
                    color: colorScheme.onSurface.withValues(alpha: 0.7),
                  ),
                ),
              ],
            ),
          )
        else
          Column(
            children: [
              // Heading
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
                child: Row(
                  children: [
                    Icon(
                      Icons.admin_panel_settings,
                      color: colorScheme.primary,
                      size: 28,
                    ),
                    const SizedBox(width: 12),
                    Text(
                      'Users Permissions',
                      style: textTheme.headlineMedium?.copyWith(
                        color: colorScheme.onSurface,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const Spacer(),
                    Chip(
                      label: Text(
                        '${_filteredUsers.length} ${_filteredUsers.length == 1 ? 'user' : 'users'}',
                        style: TextStyle(
                          color: colorScheme.onSurface,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      backgroundColor: colorScheme.surfaceContainerHighest,
                    ),
                  ],
                ),
              ),

              // Users List
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: _filteredUsers.length,
                  itemBuilder: (context, index) {
                    final user = _filteredUsers[index];
                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      elevation: 2,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // User Header Section
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Avatar
                                CircleAvatar(
                                  radius: 28,
                                  backgroundColor: user.isAdmin
                                      ? colorScheme.primary
                                      : colorScheme.surfaceContainerHighest,
                                  backgroundImage: user.profilePicture != null
                                      ? NetworkImage(user.profilePicture!)
                                      : null,
                                  child: user.profilePicture == null
                                      ? Icon(
                                          Icons.person,
                                          color: user.isAdmin
                                              ? colorScheme.onPrimary
                                              : colorScheme.onSurface,
                                          size: 28,
                                        )
                                      : null,
                                ),
                                const SizedBox(width: 16),
                                // User Info
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        user.fullName,
                                        style: textTheme.titleLarge?.copyWith(
                                          color: colorScheme.onSurface,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Row(
                                        children: [
                                          Icon(
                                            _userRoles[user.id]?.isSystemRole ==
                                                    true
                                                ? Icons.verified_user_rounded
                                                : Icons.person_rounded,
                                            size: 16,
                                            color: user.isAdmin
                                                ? colorScheme.primary
                                                : colorScheme.onSurface
                                                    .withValues(alpha: 0.7),
                                          ),
                                          const SizedBox(width: 4),
                                          Flexible(
                                            child: Text(
                                              _userRoles[user.id]?.name ??
                                                  (user.isAdmin
                                                      ? 'Administrator'
                                                      : 'Standard User'),
                                              style: textTheme.bodyMedium?.copyWith(
                                                color: user.isAdmin
                                                    ? colorScheme.primary
                                                    : colorScheme.onSurface
                                                        .withValues(alpha: 0.7),
                                                fontWeight: FontWeight.w500,
                                              ),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                        ],
                                      ),
                                      if (user.email != null) ...[
                                        const SizedBox(height: 4),
                                        Text(
                                          user.email!,
                                          style: textTheme.bodySmall?.copyWith(
                                            color: colorScheme.onSurface
                                                .withValues(alpha: 0.6),
                                          ),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                // Status Chips
                                Wrap(
                                  spacing: 8,
                                  direction: Axis.vertical,
                                  crossAxisAlignment: WrapCrossAlignment.end,
                                  children: [
                                    if (user.isLocked ||
                                        Helpers.isUserLocked(user.lockedUntil))
                                      Chip(
                                        label: const Text(
                                          'Locked',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        backgroundColor: colorScheme.errorContainer,
                                        labelStyle: TextStyle(
                                          color: colorScheme.onErrorContainer,
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 4,
                                        ),
                                        materialTapTargetSize:
                                            MaterialTapTargetSize.shrinkWrap,
                                      ),
                                    Chip(
                                      label: Text(
                                        user.isActive ? 'Active' : 'Inactive',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      backgroundColor: user.isActive
                                          ? colorScheme.primaryContainer
                                          : colorScheme.surfaceContainerHighest,
                                      labelStyle: TextStyle(
                                        color: user.isActive
                                            ? colorScheme.onPrimaryContainer
                                            : colorScheme.onSurface
                                                .withValues(alpha: 0.7),
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 4,
                                      ),
                                      materialTapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                    ),
                                  ],
                                ),
                              ],
                            ),

                            const SizedBox(height: 16),
                            Divider(
                              color: colorScheme.outline.withValues(alpha: 0.2),
                            ),
                            const SizedBox(height: 16),

                            // User management buttons - Material 3
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              alignment: WrapAlignment.start,
                              children: [
                                // View button
                                FilledButton.tonalIcon(
                                  onPressed: () => _viewUserDetails(user),
                                  icon: const Icon(Icons.visibility, size: 18),
                                  label: const Text('View'),
                                  style: FilledButton.styleFrom(
                                    backgroundColor: Colors.blue.withValues(
                                      alpha: 0.2,
                                    ),
                                    foregroundColor: Colors.blue,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 12,
                                    ),
                                  ),
                                ),

                                // Edit button
                                FilledButton.tonalIcon(
                                  onPressed: () => _editUserInfo(user),
                                  icon: const Icon(Icons.edit, size: 18),
                                  label: const Text('Edit'),
                                  style: FilledButton.styleFrom(
                                    backgroundColor: Colors.orange.withValues(
                                      alpha: 0.2,
                                    ),
                                    foregroundColor: Colors.orange,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 12,
                                    ),
                                  ),
                                ),

                                // Manage Permissions button
                                FilledButton.tonalIcon(
                                  onPressed: () => _manageUserPermissions(user),
                                  icon: const Icon(
                                    Icons.admin_panel_settings,
                                    size: 18,
                                  ),
                                  label: const Text('Permissions'),
                                  style: FilledButton.styleFrom(
                                    backgroundColor: Colors.purple.withValues(
                                      alpha: 0.2,
                                    ),
                                    foregroundColor: Colors.purple,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 12,
                                    ),
                                  ),
                                ),

                                // Reset Password button
                                FilledButton.tonalIcon(
                                  onPressed: () => _resetUserPassword(user),
                                  icon: const Icon(Icons.lock_reset, size: 18),
                                  label: const Text('Reset PIN'),
                                  style: FilledButton.styleFrom(
                                    backgroundColor: Colors.teal.withValues(
                                      alpha: 0.2,
                                    ),
                                    foregroundColor: Colors.teal,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 12,
                                    ),
                                  ),
                                ),

                                // Toggle active status button
                                FilledButton.tonalIcon(
                                  onPressed: () => _toggleUserActiveStatus(user),
                                  icon: Icon(
                                    user.isActive
                                        ? Icons.person_off
                                        : Icons.person,
                                    size: 18,
                                  ),
                                  label: Text(
                                    user.isActive ? 'Deactivate' : 'Activate',
                                  ),
                                  style: FilledButton.styleFrom(
                                    backgroundColor: (user.isActive
                                            ? Colors.amber
                                            : Colors.green)
                                        .withValues(alpha: 0.2),
                                    foregroundColor: user.isActive
                                        ? Colors.amber
                                        : Colors.green,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 12,
                                    ),
                                  ),
                                ),

                                // Revoke access button
                                FilledButton.tonalIcon(
                                  onPressed: () => _revokeUserAccess(user),
                                  icon: const Icon(Icons.no_accounts, size: 18),
                                  label: const Text('Revoke'),
                                  style: FilledButton.styleFrom(
                                    backgroundColor: Colors.deepOrange
                                        .withValues(alpha: 0.2),
                                    foregroundColor: Colors.deepOrange,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 12,
                                    ),
                                  ),
                                ),

                                // Delete button
                                FilledButton.tonalIcon(
                                  onPressed: () => _deleteUser(user),
                                  icon: const Icon(
                                    Icons.delete_forever,
                                    size: 18,
                                  ),
                                  label: const Text('Delete'),
                                  style: FilledButton.styleFrom(
                                    backgroundColor:
                                        colorScheme.errorContainer,
                                    foregroundColor: colorScheme.onErrorContainer,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 12,
                                    ),
                                  ),
                                ),
                              ],
                            ),

                            // Locked account actions - Material 3
                            if (user.isLocked ||
                                Helpers.isUserLocked(user.lockedUntil)) ...[
                              const SizedBox(height: 16),
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: colorScheme.errorContainer
                                      .withValues(alpha: 0.3),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.lock,
                                      color: colorScheme.error,
                                      size: 20,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        user.lockedUntil != null
                                            ? 'Locked until: ${Helpers.formatDate(user.lockedUntil!)}'
                                            : 'Account is locked',
                                        style: textTheme.bodySmall?.copyWith(
                                          color: colorScheme.error,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    FilledButton.icon(
                                      onPressed: () => _unlockUserAccount(user),
                                      icon: const Icon(
                                        Icons.lock_open,
                                        size: 18,
                                      ),
                                      label: const Text('Unlock'),
                                      style: FilledButton.styleFrom(
                                        backgroundColor: colorScheme.primary,
                                        foregroundColor: colorScheme.onPrimary,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 16,
                                          vertical: 10,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    OutlinedButton.icon(
                                      onPressed: () => _showResetPinDialog(user),
                                      icon: const Icon(
                                        Icons.password,
                                        size: 18,
                                      ),
                                      label: const Text('Reset PIN'),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: colorScheme.onSurface,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 16,
                                          vertical: 10,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),

        // Floating Action Button for adding new users - Material 3
        FutureBuilder<bool>(
          future: PermissionService().hasPermission(Permission.createUser),
          builder: (context, snapshot) {
            if (snapshot.data != true) {
              return const SizedBox.shrink();
            }
            return Positioned(
              right: 16,
              bottom: 16,
              child: FilledButton.icon(
                onPressed: () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute<Widget>(
                      builder: (context) => const AddUserScreen(),
                    ),
                  );
                  // Refresh user list after adding
                  _loadData();
                },
                icon: const Icon(Icons.person_add),
                label: const Text('Add User'),
                style: FilledButton.styleFrom(
                  backgroundColor: colorScheme.primary,
                  foregroundColor: colorScheme.onPrimary,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 16,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(28),
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }

}

// Reset Password Dialog Widget
class _ResetPasswordDialog extends StatefulWidget {
  final String userName;

  const _ResetPasswordDialog({required this.userName});

  @override
  State<_ResetPasswordDialog> createState() => _ResetPasswordDialogState();
}

class _ResetPasswordDialogState extends State<_ResetPasswordDialog> {
  late String _generatedPin;
  bool _pinVisible = false;

  @override
  void initState() {
    super.initState();
    _generatePin();
  }

  void _generatePin() {
    final random = Random.secure();
    _generatedPin = List.generate(4, (_) => random.nextInt(10)).join();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Colors.grey[900],
      title: Row(
        children: [
          Icon(Icons.lock_reset, color: AppConstants.primaryColor),
          const SizedBox(width: 8),
          const Text('Reset Password', style: TextStyle(color: Colors.white)),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Reset password for ${widget.userName}?',
            style: TextStyle(color: Colors.grey[300], fontSize: 16),
          ),
          const SizedBox(height: 24),
          Text(
            'A new 4-digit PIN will be generated:',
            style: TextStyle(color: Colors.grey[400], fontSize: 14),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.black,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppConstants.accentColor),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _pinVisible ? _generatedPin : '••••',
                  style: const TextStyle(
                    color: AppConstants.accentColor,
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 8,
                  ),
                ),
                Row(
                  children: [
                    IconButton(
                      icon: Icon(
                        _pinVisible ? Icons.visibility_off : Icons.visibility,
                        color: AppConstants.accentColor,
                      ),
                      onPressed: () {
                        setState(() {
                          _pinVisible = !_pinVisible;
                        });
                      },
                      tooltip: _pinVisible ? 'Hide PIN' : 'Show PIN',
                    ),
                    IconButton(
                      icon: const Icon(
                        Icons.refresh,
                        color: AppConstants.accentColor,
                      ),
                      onPressed: () {
                        setState(() {
                          _generatePin();
                        });
                      },
                      tooltip: 'Generate New PIN',
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.orange.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.orange.withValues(alpha: 0.3)),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.warning_amber_rounded,
                  color: Colors.orange,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'The user\'s current password will be replaced with this PIN.',
                    style: TextStyle(color: Colors.orange[300], fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: () {
            Navigator.pop(context, {'confirmed': true, 'pin': _generatedPin});
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: AppConstants.primaryColor,
          ),
          child: const Text(
            'Reset Password',
            style: TextStyle(color: Colors.white),
          ),
        ),
      ],
    );
  }
}

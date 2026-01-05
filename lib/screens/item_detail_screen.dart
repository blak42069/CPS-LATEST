import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/item_model.dart';
import '../services/item_service.dart';
import '../services/permission_service.dart';
import '../models/permission_model_v2.dart';
import '../utils/constants.dart';
import '../utils/helpers.dart';
import '../widgets/custom_card.dart';
import '../services/realtime_channel_manager.dart';
import '../providers/items_provider.dart';
import '../widgets/navigation_back_button.dart';
import 'edit_item_screen.dart';

class ItemDetailScreen extends StatefulWidget {
  final ItemModel item;
  final String? backText;

  const ItemDetailScreen({
    super.key,
    required this.item,
    this.backText,
  });

  @override
  State<ItemDetailScreen> createState() => _ItemDetailScreenState();
}

class _ItemDetailScreenState extends State<ItemDetailScreen> {
  int _selectedImageIndex = 0;
  late ItemModel _currentItem;
  RealtimeChannel? _itemChannel;

  @override
  void initState() {
    super.initState();
    _currentItem = widget.item;
    _subscribeToItemUpdates();
  }

  @override
  void dispose() {
    _unsubscribeFromItemUpdates();
    super.dispose();
  }

  /// Subscribe to realtime updates for this specific item
  Future<void> _subscribeToItemUpdates() async {
    try {
      final channelManager = RealtimeChannelManager();
      await channelManager.initialize();

      _itemChannel = await channelManager.subscribeToItem(widget.item.id, (
        String eventType,
        Map<String, dynamic>? newRecord,
        Map<String, dynamic>? oldRecord,
      ) {
        if (!mounted) return;

        // Handle item updates
        if (eventType == 'UPDATE' && newRecord != null) {
          // Refresh the item from the provider
          final itemsProvider = Provider.of<ItemsProvider>(
            context,
            listen: false,
          );
          itemsProvider.refresh();

          // Try to find the updated item
          final updatedItem = itemsProvider.items.firstWhere(
            (ItemModel i) => i.id == widget.item.id,
            orElse: () => _currentItem,
          );

          setState(() {
            _currentItem = updatedItem;
          });

          // Show a subtle notification that the item was updated
          if (mounted) {
            Helpers.showSuccessSnackbar(context, 'Item updated');
          }
        } else if (eventType == 'DELETE') {
          // Item was deleted, navigate back
          if (mounted) {
            Navigator.pop(context, true);
          }
        }
      });
    } catch (e) {
      // Silently fail - realtime is not critical for item viewing
      debugPrint('Error subscribing to item updates: $e');
    }
  }

  /// Unsubscribe from item updates
  Future<void> _unsubscribeFromItemUpdates() async {
    if (_itemChannel != null) {
      try {
        final channelManager = RealtimeChannelManager();
        await channelManager.unsubscribe('items:${widget.item.id}:changes');
        _itemChannel = null;
      } catch (e) {
        debugPrint('Error unsubscribing from item updates: $e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final images = _currentItem.images ?? [];
    final hasImages = images.isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Item Details'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            if (Navigator.canPop(context)) {
              Navigator.pop(context);
            }
          },
        ),
        actions: [
          FutureBuilder<bool>(
            future: _checkEditPermission(),
            builder: (context, snapshot) {
              if (snapshot.data == true) {
                return IconButton(
                  icon: const Icon(Icons.edit),
                  onPressed: _navigateToEdit,
                  tooltip: 'Edit Item',
                );
              }
              return const SizedBox.shrink();
            },
          ),
          IconButton(
            icon: const Icon(Icons.close),
            onPressed: () {
              if (Navigator.canPop(context)) {
                Navigator.pop(context);
              }
            },
            tooltip: 'Close',
          ),
        ],
      ),
      body: Stack(
        children: [
          Container(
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
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Main Item Card with Image
                    CustomCard(
                      useGlassmorphism: true,
                      margin: const EdgeInsets.only(bottom: 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Image Gallery
                          if (hasImages) ...[
                            // Main Image
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Container(
                                width: double.infinity,
                                height: 300,
                                color: Colors.black.withValues(alpha: 0.3),
                                child: Image.network(
                                  images[_selectedImageIndex],
                                  fit: BoxFit.contain,
                                  errorBuilder: (context, error, stackTrace) {
                                    return Center(
                                      child: Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Icon(
                                            Icons.image_not_supported,
                                            size: 64,
                                            color: Colors.white.withValues(
                                              alpha: 0.5,
                                            ),
                                          ),
                                          const SizedBox(height: 8),
                                          Text(
                                            'Image not available',
                                            style: TextStyle(
                                              color: Colors.white.withValues(
                                                alpha: 0.7,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                            // Thumbnail Gallery
                            if (images.length > 1)
                              SizedBox(
                                height: 80,
                                child: ListView.builder(
                                  scrollDirection: Axis.horizontal,
                                  itemCount: images.length,
                                  itemBuilder: (context, index) {
                                    final isSelected =
                                        index == _selectedImageIndex;
                                    return GestureDetector(
                                      onTap: () {
                                        setState(() {
                                          _selectedImageIndex = index;
                                        });
                                      },
                                      child: Container(
                                        margin: const EdgeInsets.only(right: 8),
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                          border: Border.all(
                                            color: isSelected
                                                ? AppConstants.primaryColor
                                                : Colors.white.withValues(
                                                    alpha: 0.3,
                                                  ),
                                            width: isSelected ? 3 : 1,
                                          ),
                                        ),
                                        child: ClipRRect(
                                          borderRadius: BorderRadius.circular(
                                            7,
                                          ),
                                          child: Image.network(
                                            images[index],
                                            width: 80,
                                            height: 80,
                                            fit: BoxFit.cover,
                                            errorBuilder:
                                                (context, error, stackTrace) {
                                                  return Container(
                                                    width: 80,
                                                    height: 80,
                                                    color: Colors.black
                                                        .withValues(alpha: 0.3),
                                                    child: Icon(
                                                      Icons.image_not_supported,
                                                      color: Colors.white
                                                          .withValues(
                                                            alpha: 0.5,
                                                          ),
                                                    ),
                                                  );
                                                },
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            const SizedBox(height: 24),
                          ] else ...[
                            // No Image Placeholder
                            Container(
                              width: double.infinity,
                              height: 200,
                              decoration: BoxDecoration(
                                color: AppConstants.primaryColor.withValues(
                                  alpha: 0.3,
                                ),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: AppConstants.primaryColor.withValues(
                                    alpha: 0.5,
                                  ),
                                  width: 2,
                                ),
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.inventory_2,
                                    size: 64,
                                    color: Colors.white.withValues(alpha: 0.7),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'No Image Available',
                                    style: TextStyle(
                                      color: Colors.white.withValues(
                                        alpha: 0.7,
                                      ),
                                      fontSize: 16,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 24),
                          ],

                          // Item Title
                          Text(
                            _currentItem.description,
                            style: const TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 16),

                          // Price
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: AppConstants.primaryColor.withValues(
                                alpha: 0.3,
                              ),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: AppConstants.primaryColor,
                                width: 2,
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  'Unit Price:',
                                  style: TextStyle(
                                    fontSize: 16,
                                    color: Colors.white,
                                  ),
                                ),
                                Text(
                                  Helpers.formatCurrency(
                                    _currentItem.unitPrice,
                                  ),
                                  style: const TextStyle(
                                    fontSize: 24,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Item Information Card
                    CustomCard(
                      useGlassmorphism: true,
                      margin: const EdgeInsets.only(bottom: 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Item Information',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 16),
                          Divider(color: Colors.white.withValues(alpha: 0.3)),
                          const SizedBox(height: 16),

                          // Item Description
                          _buildInfoRow(
                            Icons.description,
                            'Item Description',
                            _currentItem.description,
                          ),

                          // Supplier Code
                          _buildInfoRow(
                            Icons.qr_code,
                            'Supplier Code',
                            _currentItem.supplierCode,
                          ),

                          // Supplier Name
                          _buildInfoRow(
                            Icons.business,
                            'Supplier Name',
                            _currentItem.supplierName,
                          ),

                          // Model Number
                          if (_currentItem.modelNumber != null &&
                              !_currentItem.noModelNumber)
                            _buildInfoRow(
                              Icons.confirmation_number,
                              'Model Number',
                              _currentItem.modelNumber!,
                            ),

                          // Category
                          if (_currentItem.categoryName != null)
                            _buildInfoRow(
                              Icons.category,
                              'Category',
                              _currentItem.categoryName!,
                            ),

                          // Subcategory
                          if (_currentItem.subcategoryName != null)
                            _buildInfoRow(
                              Icons.subdirectory_arrow_right,
                              'Subcategory',
                              _currentItem.subcategoryName!,
                            ),

                          // Manufacturer URL
                          if (_currentItem.manufacturerUrl != null &&
                              _currentItem.manufacturerUrl!.isNotEmpty)
                            _buildUrlRow(
                              Icons.link,
                              'Manufacturer Information',
                              _currentItem.manufacturerUrl!,
                            ),
                        ],
                      ),
                    ),

                    // Stock Status Card
                    CustomCard(
                      useGlassmorphism: true,
                      margin: const EdgeInsets.only(bottom: 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Stock Status',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 16),
                          Divider(color: Colors.white.withValues(alpha: 0.3)),
                          const SizedBox(height: 16),

                          // In Stock With Us
                          _buildStockStatusRow(
                            Icons.warehouse,
                            'In Stock With Us',
                            _currentItem.inStockWithUs,
                            _currentItem.inStockWithUs &&
                                    _currentItem.stockQuantity != null
                                ? '${_currentItem.stockQuantity} units'
                                : null,
                          ),

                          // In Stock With Supplier
                          _buildStockStatusRow(
                            Icons.local_shipping,
                            'In Stock With Supplier',
                            _currentItem.inStockWithSupplier,
                            _currentItem.supplierName.isNotEmpty
                                ? 'Supplier name: ${_currentItem.supplierName}'
                                : null,
                          ),
                        ],
                      ),
                    ),

                    // Discontinued Status Card (if discontinued)
                    if (_currentItem.isDiscontinued)
                      CustomCard(
                        useGlassmorphism: true,
                        margin: const EdgeInsets.only(bottom: 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.cancel,
                                  color: Colors.red[300],
                                  size: 24,
                                ),
                                const SizedBox(width: 8),
                                const Text(
                                  'Discontinued Item',
                                  style: TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.red,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Colors.red.withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: Colors.red.withValues(alpha: 0.5),
                                  width: 1,
                                ),
                              ),
                              child: const Text(
                                'This item is discontinued and cannot be used in quotes.',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),

                            // Replacement Item
                            if (_currentItem.replacementItemId != null &&
                                !_currentItem.noReplacement)
                              _buildReplacementItemSection()
                            else if (_currentItem.noReplacement)
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Colors.orange.withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: Colors.orange.withValues(alpha: 0.5),
                                    width: 1,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.info_outline,
                                      color: Colors.orange[300],
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        'No replacement available for this item',
                                        style: TextStyle(
                                          color: Colors.orange[100],
                                          fontSize: 14,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),

                    // Additional Information Card
                    CustomCard(
                      useGlassmorphism: true,
                      margin: const EdgeInsets.only(bottom: 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Additional Information',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 16),
                          Divider(color: Colors.white.withValues(alpha: 0.3)),
                          const SizedBox(height: 16),

                          // Added By
                          _buildInfoRow(
                            Icons.person,
                            'Added By',
                            _currentItem.addedByUserName,
                          ),

                          // Image Count
                          if (hasImages)
                            _buildInfoRow(
                              Icons.image,
                              'Images',
                              '${images.length} image${images.length > 1 ? 's' : ''}',
                            ),

                          // Archived Images
                          if (_currentItem.archivedImages != null &&
                              _currentItem.archivedImages!.isNotEmpty)
                            _buildInfoRow(
                              Icons.archive,
                              'Archived Images',
                              '${_currentItem.archivedImages!.length} archived image${_currentItem.archivedImages!.length > 1 ? 's' : ''}',
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          // Back button at top right
          NavigationBackButton(
            backText: widget.backText ?? 'Back to Admin Panel',
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: AppConstants.primaryColor),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.white.withValues(alpha: 0.6),
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 16,
                    color: Colors.white,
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

  Widget _buildUrlRow(IconData icon, String label, String url) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: AppConstants.primaryColor),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.white.withValues(alpha: 0.6),
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 4),
                InkWell(
                  onTap: () async {
                    try {
                      String urlToLaunch = url;
                      // Ensure URL has a scheme
                      if (!urlToLaunch.startsWith('http://') &&
                          !urlToLaunch.startsWith('https://')) {
                        urlToLaunch = 'https://$urlToLaunch';
                      }
                      final uri = Uri.parse(urlToLaunch);
                      if (await canLaunchUrl(uri)) {
                        await launchUrl(
                          uri,
                          mode: LaunchMode.externalApplication,
                        );
                      } else {
                        if (mounted) {
                          Helpers.showErrorSnackbar(
                            context,
                            'Could not open URL: $urlToLaunch',
                          );
                        }
                      }
                    } catch (e) {
                      if (mounted) {
                        Helpers.showErrorSnackbar(
                          context,
                          'Error opening URL: ${e.toString()}',
                        );
                      }
                    }
                  },
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          url,
                          style: TextStyle(
                            fontSize: 16,
                            color: Colors.blue[300],
                            fontWeight: FontWeight.w500,
                            decoration: TextDecoration.underline,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Icon(
                        Icons.open_in_new,
                        size: 16,
                        color: Colors.blue[300],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStockStatusRow(
    IconData icon,
    String label,
    bool isInStock,
    String? detail,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: isInStock ? Colors.green : Colors.grey),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.white.withValues(alpha: 0.6),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: isInStock ? Colors.green : Colors.grey,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        isInStock ? 'Yes' : 'No',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                if (detail != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    detail,
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.white.withValues(alpha: 0.8),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReplacementItemSection() {
    return FutureBuilder<ItemModel?>(
      future: _loadReplacementItem(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.all(8.0),
            child: CircularProgressIndicator(),
          );
        }

        final replacementItem = snapshot.data;

        if (replacementItem == null) {
          return Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.grey.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Text(
              'Replacement item not found',
              style: TextStyle(color: Colors.white70, fontSize: 14),
            ),
          );
        }

        return GestureDetector(
          onTap: () {
            if (!mounted) return;
            try {
              Navigator.push<void>(
                context,
                MaterialPageRoute<void>(
                  builder: (context) => ItemDetailScreen(
                    item: replacementItem,
                    backText: widget.backText ?? 'Back',
                  ),
                ),
              );
            } catch (e) {
              // Handle navigation errors gracefully
              if (mounted) {
                Helpers.showErrorSnackbar(
                  context,
                  'Error navigating to item: ${e.toString()}',
                );
              }
            }
          },
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.blue.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: Colors.blue.withValues(alpha: 0.5),
                width: 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.swap_horiz, color: Colors.blue[300], size: 20),
                    const SizedBox(width: 8),
                    const Text(
                      'Replacement Item:',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  replacementItem.description,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Code: ${replacementItem.supplierCode} | Price: ${Helpers.formatCurrency(replacementItem.unitPrice)}',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.8),
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Tap to view replacement item',
                  style: TextStyle(
                    color: Colors.blue[200],
                    fontSize: 11,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<ItemModel?> _loadReplacementItem() async {
    if (_currentItem.replacementItemId == null ||
        _currentItem.replacementItemId!.isEmpty) {
      return null;
    }

    try {
      final itemService = Provider.of<ItemService>(context, listen: false);
      return await itemService.getItemById(_currentItem.replacementItemId!);
    } catch (e) {
      return null;
    }
  }

  Future<bool> _checkEditPermission() async {
    try {
      final permissionService = PermissionService();
      return await permissionService.hasPermission(Permission.editItem);
    } catch (e) {
      return false;
    }
  }

  Future<void> _navigateToEdit() async {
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

    try {
      final updatedItem = await Navigator.push<ItemModel>(
        context,
        MaterialPageRoute(
          builder: (context) => EditItemScreen(
            item: _currentItem,
            onItemUpdated: (updated) {
              if (!mounted) return;
              setState(() {
                _currentItem = updated;
              });
            },
          ),
        ),
      );

      // If item was updated, refresh the current item and return it to parent
      if (updatedItem != null && mounted) {
        setState(() {
          _currentItem = updatedItem;
        });
        // Return the updated item so parent screens can refresh
        Navigator.pop(context, updatedItem);
      }
    } catch (e) {
      // Handle navigation errors gracefully
      if (mounted) {
        Helpers.showErrorSnackbar(
          context,
          'Error navigating to edit screen: ${e.toString()}',
        );
      }
    }
  }
}

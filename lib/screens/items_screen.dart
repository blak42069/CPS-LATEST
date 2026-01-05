import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/item_model.dart';
import '../models/user_model.dart';
import '../services/auth_service.dart';
import '../utils/constants.dart';
import '../utils/helpers.dart';
import '../widgets/app_drawer.dart';
import '../widgets/custom_card.dart';
import '../widgets/loading_indicator.dart';
import '../widgets/navigation_app_bar.dart';
import 'item_detail_screen.dart';
import '../services/realtime_service.dart';

class ItemsScreen extends StatefulWidget {
  const ItemsScreen({super.key});

  @override
  State<ItemsScreen> createState() => _ItemsScreenState();
}

class _ItemsScreenState extends State<ItemsScreen> {
  final RealtimeService _realtime = RealtimeService();
  bool _isLoading = true;
  String _searchQuery = '';
  String? _errorMessage;
  UserModel? _currentUser;

  // Debounce timer for search
  Timer? _searchDebounceTimer;

  @override
  void initState() {
    super.initState();
    _initUserAndRealtime();
  }

  @override
  void dispose() {
    _searchDebounceTimer?.cancel();
    super.dispose();
  }

  Future<void> _initUserAndRealtime() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final authService = Provider.of<AuthService>(context, listen: false);
      // Load current user
      final user = await authService.getCurrentUser();
      await _realtime.initialize();

      setState(() {
        _currentUser = user;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage = e.toString();
        _isLoading = false;
      });
      if (mounted) {
        Helpers.showErrorSnackbar(
          context,
          'Error loading items: ${e.toString()}',
        );
      }
    }
  }

  void _filterItems(String query) {
    // Cancel previous timer
    _searchDebounceTimer?.cancel();

    // Update search query immediately for UI feedback
    setState(() {
      _searchQuery = query;
    });

    // Debounce the actual filtering
    _searchDebounceTimer = Timer(const Duration(milliseconds: 300), () {
      if (!mounted) return;
      setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: NavigationAppBar(title: 'Items', currentScreen: 'items'),
      drawer: AppDrawer(currentUser: _currentUser, currentScreen: 'items'),
      body: Container(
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
          child: _isLoading
              ? const Center(child: LoadingIndicator(message: 'Loading items...'))
              : _errorMessage != null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(
                              Icons.error_outline,
                              size: 64,
                              color: Colors.redAccent,
                            ),
                            const SizedBox(height: 16),
                            Text(
                              _errorMessage!,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 20),
                            ElevatedButton(
                              onPressed: _initUserAndRealtime,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppConstants.primaryColor,
                              ),
                              child: const Text('Retry'),
                            ),
                          ],
                        ),
                      ),
                    )
                  : Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(16.0),
                          child: TextField(
                            onChanged: _filterItems,
                            decoration: InputDecoration(
                              hintText:
                                  'Search items by description, code, supplier, or model number...',
                              hintStyle: TextStyle(
                                color: Colors.white.withValues(alpha: 0.6),
                              ),
                              prefixIcon: const Icon(
                                Icons.search,
                                color: Colors.white,
                              ),
                              filled: true,
                              fillColor: Colors.black.withValues(alpha: 0.3),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(
                                  color: Colors.white.withValues(alpha: 0.3),
                                ),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(
                                  color: Colors.white.withValues(alpha: 0.3),
                                ),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(
                                  color: AppConstants.primaryColor,
                                  width: 2,
                                ),
                              ),
                            ),
                            style: const TextStyle(color: Colors.white),
                          ),
                        ),
                        StreamBuilder<List<Map<String, dynamic>>>(
                          stream: _realtime.itemsStream(),
                          builder: (context, snapshot) {
                            if (snapshot.hasError) {
                              return Expanded(
                                child: Center(
                                  child: Padding(
                                    padding: const EdgeInsets.all(24),
                                    child: Text(
                                      'Error loading items: ${snapshot.error}',
                                      style: const TextStyle(
                                        color: Colors.white,
                                      ),
                                      textAlign: TextAlign.center,
                                    ),
                                  ),
                                ),
                              );
                            }
                            final maps = snapshot.data ?? const [];
                            final items = maps
                                .map(
                                  (m) => ItemModel.fromMap(
                                    m,
                                    m['id'] as String,
                                  ),
                                )
                                .toList();
                            final searchLower = _searchQuery.toLowerCase();
                            final filtered = _searchQuery.isEmpty
                                ? items
                                : items.where((item) {
                                    return item.description
                                            .toLowerCase()
                                            .contains(searchLower) ||
                                        item.supplierCode
                                            .toLowerCase()
                                            .contains(searchLower) ||
                                        item.supplierName
                                            .toLowerCase()
                                            .contains(searchLower) ||
                                        (item.modelNumber != null &&
                                            item.modelNumber!
                                                .toLowerCase()
                                                .contains(searchLower));
                                  }).toList();
                            return Expanded(
                              child: Column(
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16.0,
                                    ),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          _searchQuery.isEmpty
                                              ? 'Total Items: ${items.length}'
                                              : 'Found: ${filtered.length} of ${items.length}',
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
                                  const SizedBox(height: 8),
                                  Expanded(
                                    child: filtered.isEmpty
                                        ? Center(
                                            child: Column(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                              children: [
                                                Icon(
                                                  Icons.inventory_2_outlined,
                                                  size: 64,
                                                  color: Colors.white
                                                      .withValues(alpha: 0.3),
                                                ),
                                                const SizedBox(height: 16),
                                                Text(
                                                  _searchQuery.isEmpty
                                                      ? 'No items found'
                                                      : 'No items match your search',
                                                  style: TextStyle(
                                                    color: Colors.white
                                                        .withValues(
                                                          alpha: 0.7,
                                                        ),
                                                    fontSize: 16,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          )
                                        : ListView.builder(
                                            padding: const EdgeInsets.all(16),
                                            itemCount: filtered.length,
                                            itemBuilder: (context, index) {
                                              final item = filtered[index];
                                              return Padding(
                                                padding: const EdgeInsets.only(
                                                  bottom: 16,
                                                ),
                                                child: CustomCard(
                                                  useGlassmorphism: true,
                                                  onTap: () async {
                                                    await Navigator.push<
                                                        ItemModel>(
                                                      context,
                                                      MaterialPageRoute<
                                                          ItemModel>(
                                                        builder: (context) =>
                                                            ItemDetailScreen(
                                                          item: item,
                                                          backText: 'Back to Items',
                                                        ),
                                                      ),
                                                    );
                                                  },
                                                  child: Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      Row(
                                                        crossAxisAlignment:
                                                            CrossAxisAlignment
                                                                .start,
                                                        children: [
                                                          if (item.images !=
                                                                  null &&
                                                              item.images!
                                                                  .isNotEmpty)
                                                            ClipRRect(
                                                              borderRadius:
                                                                  BorderRadius
                                                                      .circular(
                                                                8,
                                                              ),
                                                              child:
                                                                  Image.network(
                                                                item.images!
                                                                    .first,
                                                                width: 80,
                                                                height: 80,
                                                                fit: BoxFit
                                                                    .cover,
                                                                errorBuilder:
                                                                    (
                                                                  context,
                                                                  error,
                                                                  stackTrace,
                                                                ) {
                                                                  return Container(
                                                                    width: 80,
                                                                    height: 80,
                                                                    decoration:
                                                                        BoxDecoration(
                                                                      color: AppConstants
                                                                          .primaryColor
                                                                          .withValues(
                                                                        alpha:
                                                                            0.3,
                                                                      ),
                                                                      borderRadius:
                                                                          BorderRadius
                                                                              .circular(
                                                                        8,
                                                                      ),
                                                                    ),
                                                                    child:
                                                                        const Icon(
                                                                      Icons
                                                                          .image_not_supported,
                                                                      color: Colors
                                                                          .white,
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
                                                              decoration:
                                                                  BoxDecoration(
                                                                color: AppConstants
                                                                    .primaryColor
                                                                    .withValues(
                                                                  alpha: 0.3,
                                                                ),
                                                                borderRadius:
                                                                    BorderRadius
                                                                        .circular(
                                                                  8,
                                                                ),
                                                              ),
                                                              child: const Icon(
                                                                Icons
                                                                    .inventory_2,
                                                                color: Colors
                                                                    .white,
                                                                size: 40,
                                                              ),
                                                            ),
                                                          const SizedBox(
                                                            width: 16,
                                                          ),
                                                          Expanded(
                                                            child: Column(
                                                              crossAxisAlignment:
                                                                  CrossAxisAlignment
                                                                      .start,
                                                              children: [
                                                                Text(
                                                                  item.description,
                                                                  style:
                                                                      const TextStyle(
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .bold,
                                                                    fontSize:
                                                                        16,
                                                                    color: Colors
                                                                        .white,
                                                                  ),
                                                                  maxLines: 2,
                                                                  overflow:
                                                                      TextOverflow
                                                                          .ellipsis,
                                                                ),
                                                                const SizedBox(
                                                                  height: 8,
                                                                ),
                                                                Wrap(
                                                                  spacing: 8,
                                                                  runSpacing: 4,
                                                                  children: [
                                                                    Container(
                                                                      padding:
                                                                          const EdgeInsets
                                                                              .symmetric(
                                                                        horizontal:
                                                                            8,
                                                                        vertical:
                                                                            4,
                                                                      ),
                                                                      decoration:
                                                                          BoxDecoration(
                                                                        color: AppConstants
                                                                            .primaryColor
                                                                            .withValues(
                                                                          alpha:
                                                                              0.3,
                                                                        ),
                                                                        borderRadius:
                                                                            BorderRadius.circular(
                                                                          6,
                                                                        ),
                                                                        border:
                                                                            Border.all(
                                                                          color:
                                                                              AppConstants.primaryColor,
                                                                          width:
                                                                              1,
                                                                        ),
                                                                      ),
                                                                      child:
                                                                          Text(
                                                                        item.supplierCode,
                                                                        style:
                                                                            const TextStyle(
                                                                          color:
                                                                              Colors.white,
                                                                          fontSize:
                                                                              12,
                                                                          fontWeight:
                                                                              FontWeight.bold,
                                                                        ),
                                                                      ),
                                                                    ),
                                                                    if (item.modelNumber !=
                                                                            null &&
                                                                        !item.noModelNumber)
                                                                      Container(
                                                                        padding:
                                                                            const EdgeInsets.symmetric(
                                                                          horizontal:
                                                                              8,
                                                                          vertical:
                                                                              4,
                                                                        ),
                                                                        decoration:
                                                                            BoxDecoration(
                                                                          color:
                                                                              Colors.blue.withValues(
                                                                            alpha:
                                                                                0.3,
                                                                          ),
                                                                          borderRadius:
                                                                              BorderRadius.circular(
                                                                            6,
                                                                          ),
                                                                          border:
                                                                              Border.all(
                                                                            color:
                                                                                Colors.blue,
                                                                            width:
                                                                                1,
                                                                          ),
                                                                        ),
                                                                        child:
                                                                            Text(
                                                                          'Model: ${item.modelNumber}',
                                                                          style:
                                                                              const TextStyle(
                                                                            color:
                                                                                Colors.white,
                                                                            fontSize:
                                                                                12,
                                                                          ),
                                                                        ),
                                                                      ),
                                                                    if (item
                                                                        .isDiscontinued)
                                                                      Container(
                                                                        padding:
                                                                            const EdgeInsets.symmetric(
                                                                          horizontal:
                                                                              8,
                                                                          vertical:
                                                                              4,
                                                                        ),
                                                                        decoration:
                                                                            BoxDecoration(
                                                                          color:
                                                                              Colors.red.withValues(
                                                                            alpha:
                                                                                0.3,
                                                                          ),
                                                                          borderRadius:
                                                                              BorderRadius.circular(
                                                                            6,
                                                                          ),
                                                                          border:
                                                                              Border.all(
                                                                            color:
                                                                                Colors.red,
                                                                            width:
                                                                                1,
                                                                          ),
                                                                        ),
                                                                        child:
                                                                            const Row(
                                                                          mainAxisSize:
                                                                              MainAxisSize.min,
                                                                          children: [
                                                                            Icon(
                                                                              Icons.cancel,
                                                                              color: Colors.red,
                                                                              size: 14,
                                                                            ),
                                                                            SizedBox(
                                                                              width: 4,
                                                                            ),
                                                                            Text(
                                                                              'Discontinued',
                                                                              style: TextStyle(
                                                                                color: Colors.red,
                                                                                fontSize: 12,
                                                                                fontWeight: FontWeight.bold,
                                                                              ),
                                                                            ),
                                                                          ],
                                                                        ),
                                                                      ),
                                                                    if (item
                                                                        .inStockWithUs)
                                                                      Container(
                                                                        padding:
                                                                            const EdgeInsets.symmetric(
                                                                          horizontal:
                                                                              8,
                                                                          vertical:
                                                                              4,
                                                                        ),
                                                                        decoration:
                                                                            BoxDecoration(
                                                                          color:
                                                                              Colors.green.withValues(
                                                                            alpha:
                                                                                0.3,
                                                                          ),
                                                                          borderRadius:
                                                                              BorderRadius.circular(
                                                                            6,
                                                                          ),
                                                                          border:
                                                                              Border.all(
                                                                            color:
                                                                                Colors.green,
                                                                            width:
                                                                                1,
                                                                          ),
                                                                        ),
                                                                        child:
                                                                            Row(
                                                                          mainAxisSize:
                                                                              MainAxisSize.min,
                                                                          children: [
                                                                            const Icon(
                                                                              Icons.warehouse,
                                                                              color: Colors.green,
                                                                              size: 14,
                                                                            ),
                                                                            const SizedBox(
                                                                              width: 4,
                                                                            ),
                                                                            Text(
                                                                              item.stockQuantity != null ? 'In Stock (${item.stockQuantity})' : 'In Stock',
                                                                              style: const TextStyle(
                                                                                color: Colors.green,
                                                                                fontSize: 12,
                                                                                fontWeight: FontWeight.bold,
                                                                              ),
                                                                            ),
                                                                          ],
                                                                        ),
                                                                      )
                                                                    else if (item
                                                                        .inStockWithSupplier)
                                                                      Container(
                                                                        padding:
                                                                            const EdgeInsets.symmetric(
                                                                          horizontal:
                                                                              8,
                                                                          vertical:
                                                                              4,
                                                                        ),
                                                                        decoration:
                                                                            BoxDecoration(
                                                                          color:
                                                                              Colors.orange.withValues(
                                                                            alpha:
                                                                                0.3,
                                                                          ),
                                                                          borderRadius:
                                                                              BorderRadius.circular(
                                                                            6,
                                                                          ),
                                                                          border:
                                                                              Border.all(
                                                                            color:
                                                                                Colors.orange,
                                                                            width:
                                                                                1,
                                                                          ),
                                                                        ),
                                                                        child:
                                                                            const Row(
                                                                          mainAxisSize:
                                                                              MainAxisSize.min,
                                                                          children: [
                                                                            Icon(
                                                                              Icons.local_shipping,
                                                                              color: Colors.orange,
                                                                              size: 14,
                                                                            ),
                                                                            SizedBox(
                                                                              width: 4,
                                                                            ),
                                                                            Text(
                                                                              'At Supplier',
                                                                              style: TextStyle(
                                                                                color: Colors.orange,
                                                                                fontSize: 12,
                                                                                fontWeight: FontWeight.bold,
                                                                              ),
                                                                            ),
                                                                          ],
                                                                        ),
                                                                      ),
                                                                  ],
                                                                ),
                                                                const SizedBox(
                                                                  height: 8,
                                                                ),
                                                                Text(
                                                                  'Supplier: ${item.supplierName}',
                                                                  style:
                                                                      TextStyle(
                                                                    color: Colors
                                                                        .white
                                                                        .withValues(
                                                                      alpha:
                                                                          0.8,
                                                                    ),
                                                                    fontSize:
                                                                        13,
                                                                  ),
                                                                ),
                                                                if (item.categoryName !=
                                                                    null) ...[
                                                                  const SizedBox(
                                                                    height: 4,
                                                                  ),
                                                                  Text(
                                                                    'Category: ${item.categoryName}${item.subcategoryName != null ? ' > ${item.subcategoryName}' : ''}',
                                                                    style:
                                                                        TextStyle(
                                                                      color: Colors
                                                                          .white
                                                                          .withValues(
                                                                        alpha:
                                                                            0.7,
                                                                      ),
                                                                      fontSize:
                                                                          12,
                                                                    ),
                                                                  ),
                                                                ],
                                                              ],
                                                            ),
                                                          ),
                                                          Column(
                                                            crossAxisAlignment:
                                                                CrossAxisAlignment
                                                                    .end,
                                                            children: [
                                                              Text(
                                                                Helpers
                                                                    .formatCurrency(
                                                                  item.unitPrice,
                                                                ),
                                                                style:
                                                                    const TextStyle(
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .bold,
                                                                  color: Colors
                                                                      .white,
                                                                  fontSize: 18,
                                                                ),
                                                              ),
                                                              if (item.images !=
                                                                      null &&
                                                                  item.images!
                                                                          .length >
                                                                      1)
                                                                Padding(
                                                                  padding:
                                                                      const EdgeInsets
                                                                          .only(
                                                                    top: 4,
                                                                  ),
                                                                  child:
                                                                      Container(
                                                                    padding:
                                                                        const EdgeInsets
                                                                            .symmetric(
                                                                      horizontal:
                                                                          6,
                                                                      vertical:
                                                                          2,
                                                                    ),
                                                                    decoration:
                                                                        BoxDecoration(
                                                                      color: Colors
                                                                          .green
                                                                          .withValues(
                                                                        alpha:
                                                                            0.3,
                                                                      ),
                                                                      borderRadius:
                                                                          BorderRadius
                                                                              .circular(
                                                                        4,
                                                                      ),
                                                                    ),
                                                                    child: Text(
                                                                      '+${item.images!.length - 1} more',
                                                                      style:
                                                                          const TextStyle(
                                                                        color: Colors
                                                                            .white,
                                                                        fontSize:
                                                                            10,
                                                                      ),
                                                                    ),
                                                                  ),
                                                                ),
                                                            ],
                                                          ),
                                                        ],
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              );
                                            },
                                          ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ],
                    ),
        ),
      ),
    );
  }
}

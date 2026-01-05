import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import '../models/item_model.dart';
import '../services/item_service.dart';
import '../widgets/loading_indicator.dart';
import '../widgets/product_card.dart';

class SelectProductScreen extends StatefulWidget {
  const SelectProductScreen({super.key});

  @override
  State<SelectProductScreen> createState() => _SelectProductScreenState();
}

class _SelectProductScreenState extends State<SelectProductScreen> {
  bool _isLoading = true;
  List<ItemModel> _products = [];
  List<ItemModel> _filteredProducts = [];
  String _searchQuery = '';
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadProducts();
  }

  Future<void> _loadProducts() async {
    try {
      final itemService = Provider.of<ItemService>(context, listen: false);

      // Get all items
      final allItems = await itemService.getAllItems();

      // Filter for products (items from CPS supplier)
      final products = allItems
          .where((item) => item.supplierName.toLowerCase() == 'cps')
          .toList();

      setState(() {
        _products = products;
        _filteredProducts = products;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage = 'Error loading products: ${e.toString()}';
        _isLoading = false;
      });
    }
  }

  void _filterProducts(String query) {
    setState(() {
      _searchQuery = query;
      if (query.isEmpty) {
        _filteredProducts = _products;
      } else {
        _filteredProducts = _products.where((product) {
          return product.description.toLowerCase().contains(
                query.toLowerCase(),
              ) ||
              product.supplierCode.toLowerCase().contains(query.toLowerCase());
        }).toList();
      }
    });
  }

  void _showAddCustomProductDialog() {
    final descController = TextEditingController();
    final priceController = TextEditingController();

    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add Custom Product'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: descController,
              decoration: const InputDecoration(
                labelText: 'Product Description',
                hintText: 'Enter product description',
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: priceController,
              decoration: const InputDecoration(
                labelText: 'Unit Price',
                hintText: 'Enter unit price',
              ),
              keyboardType: TextInputType.number,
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
              if (descController.text.isEmpty || priceController.text.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Please fill in all fields')),
                );
                return;
              }

              // Create a custom item
              final customItem = ItemModel(
                id: const Uuid().v4(),
                supplierCode: 'CUSTOM-${DateTime.now().millisecondsSinceEpoch}',
                supplierName: 'Custom',
                description: descController.text.trim(),
                unitPrice: double.parse(priceController.text),
                addedByUserName: 'User',
                addedByUserPin: '',
              );

              Navigator.pop(context);
              Navigator.pop(context, customItem);
            },
            child: const Text('Add Product'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Select Product')),
      body: _isLoading
          ? const LoadingIndicator(message: 'Loading products...')
          : _errorMessage != null
          ? Center(
              child: Text(
                _errorMessage!,
                style: const TextStyle(color: Colors.red),
                textAlign: TextAlign.center,
              ),
            )
          : Column(
              children: [
                // Search bar and add custom product button
                Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    children: [
                      TextField(
                        decoration: InputDecoration(
                          hintText: 'Search products...',
                          prefixIcon: const Icon(Icons.search),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          filled: true,
                          fillColor: Colors.white,
                        ),
                        onChanged: _filterProducts,
                      ),
                      const SizedBox(height: 12),
                      ElevatedButton.icon(
                        onPressed: _showAddCustomProductDialog,
                        icon: const Icon(Icons.add),
                        label: const Text('Add Custom Product'),
                        style: ElevatedButton.styleFrom(
                          minimumSize: const Size(double.infinity, 48),
                        ),
                      ),
                    ],
                  ),
                ),

                // Products grid
                Expanded(
                  child: _filteredProducts.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.inventory_2_outlined,
                                size: 64,
                                color: Colors.grey.shade400,
                              ),
                              const SizedBox(height: 16),
                              Text(
                                _searchQuery.isEmpty
                                    ? 'No products found'
                                    : 'No products match your search',
                                style: TextStyle(
                                  fontSize: 18,
                                  color: Colors.grey.shade600,
                                ),
                              ),
                            ],
                          ),
                        )
                      : Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 1200),
                            child: GridView.builder(
                              padding: const EdgeInsets.all(16),
                              gridDelegate:
                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount:
                                        3, // Display 3 products per row
                                    childAspectRatio:
                                        0.65, // Adjusted for wider cards
                                    crossAxisSpacing:
                                        20, // Increased spacing between cards
                                    mainAxisSpacing:
                                        24, // Increased spacing between rows
                                  ),
                              itemCount: _filteredProducts.length,
                              itemBuilder: (context, index) {
                                final product = _filteredProducts[index];
                                return ProductCard(
                                  product: product,
                                  onTap: () {
                                    // Return the selected product to the previous screen
                                    Navigator.pop(context, product);
                                  },
                                );
                              },
                            ),
                          ),
                        ),
                ),
              ],
            ),
    );
  }
}

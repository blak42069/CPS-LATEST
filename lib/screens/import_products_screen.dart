import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/excel_service.dart';
import '../widgets/loading_indicator.dart';
import '../widgets/duplicate_supplier_code_dialog.dart';
import '../services/item_service.dart';
import '../models/item_model.dart';
import '../models/category_model.dart';
import '../utils/logger.dart';
import '../utils/constants.dart';

class ImportProductsScreen extends StatefulWidget {
  static const String routeName = '/import-products';

  const ImportProductsScreen({super.key});

  @override
  State<ImportProductsScreen> createState() => _ImportProductsScreenState();
}

class _ImportProductsScreenState extends State<ImportProductsScreen> {
  final Logger _logger = Logger('ImportProductsScreen');

  bool _isLoading = false;
  String _statusMessage = 'Select an Excel file to import products';
  int _totalItems = 0;
  int _importedItems = 0;
  int _totalCategories = 0;
  int _processedCategories = 0;
  List<CategoryModel> _categories = [];
  List<ItemModel> _items = [];
  String? _errorMessage;
  bool _hasError = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Import Products')),
      body: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 800),
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Import Products from Excel',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Select an Excel file containing product data. The file should have the following structure:',
                        style: TextStyle(fontSize: 16),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        '• Yellow rows are Categories\n'
                        '• Green rows are Subcategories\n'
                        '• Regular rows are Products with columns: Supplier Code, Product Code, Image, Description, Price',
                        style: TextStyle(fontSize: 14),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: _isLoading ? null : _downloadTemplate,
                              icon: const Icon(Icons.download),
                              label: const Text('Download Template'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.blue,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: _isLoading ? null : _selectExcelFile,
                              icon: const Icon(Icons.file_upload),
                              label: const Text('Select Excel File'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.orange,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              if (_isLoading)
                Card(
                  color: Colors.blue.shade50,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  elevation: 2,
                  child: Padding(
                    padding: const EdgeInsets.all(20.0),
                    child: Column(
                      children: [
                        LoadingIndicator(
                          size: 50.0,
                          color: AppConstants.orangeColor,
                        ),
                        const SizedBox(height: 20),
                        Text(
                          _statusMessage,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                            color: Colors.grey.shade600,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        if (_totalCategories > 0)
                          Padding(
                            padding: const EdgeInsets.only(top: 16.0),
                            child: Column(
                              children: [
                                Text(
                                  'Found $_totalCategories categories',
                                  style: const TextStyle(
                                    fontSize: 14,
                                    color: Colors.blue,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(4),
                                  child: LinearProgressIndicator(
                                    value:
                                        _processedCategories / _totalCategories,
                                    backgroundColor: Colors.blue.shade100,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      AppConstants.orangeColor,
                                    ),
                                    minHeight: 6,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        if (_totalItems > 0)
                          Padding(
                            padding: const EdgeInsets.only(top: 16.0),
                            child: Column(
                              children: [
                                Text(
                                  'Found $_totalItems items to import',
                                  style: const TextStyle(
                                    fontSize: 14,
                                    color: Colors.blue,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(4),
                                  child: LinearProgressIndicator(
                                    value: _importedItems / _totalItems,
                                    backgroundColor: Colors.orange.shade100,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      AppConstants.orangeColor,
                                    ),
                                    minHeight: 6,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Imported $_importedItems of $_totalItems items',
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: Colors.grey.shade600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              if (_hasError && _errorMessage != null)
                Card(
                  color: Colors.red.shade50,
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.error_outline,
                              color: Colors.red.shade700,
                            ),
                            const SizedBox(width: 8),
                            const Text(
                              'Import Failed',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: Colors.red,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _errorMessage!,
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.red.shade900,
                          ),
                        ),
                        const SizedBox(height: 12),
                        ElevatedButton.icon(
                          onPressed: () {
                            setState(() {
                              _hasError = false;
                              _errorMessage = null;
                            });
                          },
                          icon: const Icon(Icons.close),
                          label: const Text('Dismiss'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.red,
                            foregroundColor: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              if (!_isLoading && _items.isNotEmpty)
                Expanded(
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Import Complete: ${_items.length} products imported',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Categories: ${_categories.length}',
                            style: const TextStyle(fontSize: 16),
                          ),
                          const SizedBox(height: 16),
                          Expanded(
                            child: ListView.builder(
                              itemCount: _categories.length,
                              itemBuilder: (context, index) {
                                final category = _categories[index];
                                final categoryItems = _items
                                    .where(
                                      (item) => item.categoryId == category.id,
                                    )
                                    .toList();

                                return ExpansionTile(
                                  title: Text(
                                    category.name,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  subtitle: Text(
                                    '${categoryItems.length} items',
                                  ),
                                  children: [
                                    ...category.subcategories.map((
                                      subcategory,
                                    ) {
                                      final subcategoryItems = _items
                                          .where(
                                            (item) =>
                                                item.subcategoryId ==
                                                subcategory.id,
                                          )
                                          .toList();

                                      return Padding(
                                        padding: const EdgeInsets.only(
                                          left: 16.0,
                                        ),
                                        child: ExpansionTile(
                                          title: Text(
                                            subcategory.name,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                          subtitle: Text(
                                            '${subcategoryItems.length} items',
                                          ),
                                          children: [
                                            ...subcategoryItems.map(
                                              (item) => ListTile(
                                                title: Text(item.description),
                                                subtitle: Text(
                                                  'Price: \$${item.unitPrice.toStringAsFixed(2)}',
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      );
                                    }),
                                    ...categoryItems
                                        .where(
                                          (item) => item.subcategoryId == null,
                                        )
                                        .map(
                                          (item) => ListTile(
                                            title: Text(item.description),
                                            subtitle: Text(
                                              'Price: \$${item.unitPrice.toStringAsFixed(2)}',
                                            ),
                                          ),
                                        ),
                                  ],
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _downloadTemplate() async {
    try {
      setState(() {
        _isLoading = true;
        _statusMessage = 'Generating template...';
      });

      await ExcelService.downloadImportTemplate();

      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _statusMessage = 'Template downloaded successfully!';
      });

      _logger.i('Template downloaded successfully');

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Template downloaded successfully!'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _statusMessage = 'Error: ${e.toString()}';
      });

      _logger.e('Error downloading template: $e');

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error downloading template: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _selectExcelFile() async {
    // Get the item service before any async operations
    late final ItemService itemService;
    if (mounted) {
      itemService = Provider.of<ItemService>(context, listen: false);
    }

    try {
      final file = await ExcelService.pickExcelFile();

      if (file == null) {
        return;
      }

      if (!mounted) return;

      setState(() {
        _isLoading = true;
        _hasError = false;
        _errorMessage = null;
        _statusMessage = 'Reading Excel file...';
        _totalItems = 0;
        _importedItems = 0;
        _totalCategories = 0;
        _processedCategories = 0;
        _categories = [];
        _items = [];
      });

      // Process the Excel file
      setState(() {
        _statusMessage = 'Processing Excel file and detecting categories...';
      });

      final result = await ExcelService.processExcelFile(file);

      if (!mounted) return;

      final categories = result['categories'] as List<CategoryModel>;
      final items = result['items'] as List<ItemModel>;

      _logger.i(
        'Processing complete: ${categories.length} categories, ${items.length} items found',
      );

      if (categories.isEmpty && items.isEmpty) {
        // No data found
        setState(() {
          _isLoading = false;
          _hasError = true;
          _errorMessage =
              'No categories or items found in the Excel file.\n\n'
              'Please ensure:\n'
              '• The file uses the "Products" sheet\n'
              '• Categories are in yellow rows (first cell has value, all other cells empty)\n'
              '• Subcategories are in green rows (first cell indented with 2 spaces, all other cells empty)\n'
              '• Product rows have data in all required columns: Supplier Code, Supplier Name, Description, Unit Price';
        });
        return;
      }

      if (categories.isEmpty) {
        // Categories not found but items exist
        setState(() {
          _isLoading = false;
          _hasError = true;
          _errorMessage =
              'No categories found in the Excel file.\n\n'
              'Items were found but cannot be imported without categories.\n\n'
              'Please ensure:\n'
              '• Categories are in yellow rows (first cell has value, all other cells empty)\n'
              '• At least one category exists before product rows';
        });
        return;
      }

      setState(() {
        _categories = categories;
        _items = items;
        _totalCategories = categories.length;
        _totalItems = items.length;
        _statusMessage =
            'Found ${categories.length} categories and ${items.length} items. Starting import...';
      });

      // Import categories first
      // Categories are created during processing, we just track progress
      for (int i = 0; i < categories.length; i++) {
        if (!mounted) return;

        setState(() {
          _processedCategories = i + 1;
          _statusMessage =
              'Processing categories... (${i + 1} of ${categories.length})';
        });
      }

      // Import items
      setState(() {
        _statusMessage = 'Importing ${items.length} products...';
      });

      int importedCount = 0;
      int failedCount = 0;
      int skippedCount = 0;
      List<String> errors = [];
      List<ItemModel> duplicateItems = [];

      // First pass: Import all items with unique supplier codes
      for (final item in items) {
        if (!mounted) return;

        try {
          // Check if supplier code already exists
          final existingItem = await itemService.getItemBySupplierCode(
            item.supplierCode,
          );

          if (existingItem != null) {
            // Duplicate found - add to list for later processing
            duplicateItems.add(item);
            skippedCount++;
            setState(() {
              _statusMessage =
                  'Found ${duplicateItems.length} duplicate(s). Importing unique items... ($importedCount of ${items.length})';
            });
            continue;
          }

          // No duplicate - import immediately
          await itemService.addItem(item);
          importedCount++;
        } catch (e) {
          failedCount++;
          errors.add('Failed to import "${item.description}": ${e.toString()}');
          _logger.e('Failed to import item ${item.description}: $e');
        }

        setState(() {
          _importedItems = importedCount;
          if (importedCount % 10 == 0 || importedCount == items.length) {
            _statusMessage =
                'Imported $importedCount of ${items.length} products...';
          }
        });
      }

      // Second pass: Handle duplicates with user selection
      if (duplicateItems.isNotEmpty && mounted) {
        setState(() {
          _statusMessage =
              'Processing ${duplicateItems.length} duplicate(s). Please choose which items to keep...';
        });

        for (final duplicateItem in duplicateItems) {
          if (!mounted) return;

          try {
            // Get the existing item with the same supplier code
            final existingItem = await itemService.getItemBySupplierCode(
              duplicateItem.supplierCode,
            );

            if (existingItem == null) {
              // Somehow the item doesn't exist anymore, try to import
              await itemService.addItem(duplicateItem);
              importedCount++;
              setState(() {
                _importedItems = importedCount;
              });
              continue;
            }

            // Show dialog to let user choose
            if (!mounted) return;
            final choice = await showDialog<String>(
              context: context,
              barrierDismissible: false,
              builder: (context) => DuplicateSupplierCodeDialog(
                newItem: duplicateItem,
                existingItem: existingItem,
                supplierCode: duplicateItem.supplierCode,
              ),
            );

            if (!mounted) return;

            if (choice == 'keep_new') {
              // Delete existing item and add new one
              await itemService.deleteItem(existingItem.id);
              await itemService.addItem(duplicateItem);
              importedCount++;
              setState(() {
                _importedItems = importedCount;
                _statusMessage =
                    'Processed duplicate. Imported $importedCount of ${items.length} products...';
              });
            } else if (choice == 'keep_existing') {
              // Keep existing, skip new item
              skippedCount++;
              setState(() {
                _statusMessage =
                    'Kept existing item. Processed $importedCount of ${items.length} products...';
              });
            } else {
              // User cancelled or closed dialog - skip this item
              skippedCount++;
            }
          } catch (e) {
            failedCount++;
            errors.add(
              'Failed to process duplicate "${duplicateItem.description}": ${e.toString()}',
            );
            _logger.e('Failed to process duplicate item: $e');
          }
        }
      }

      if (!mounted) return;

      setState(() {
        _isLoading = false;
        if (failedCount > 0 || skippedCount > 0) {
          _statusMessage = 'Import completed';
          _hasError = false; // Not an error, just informational
          final skippedMsg = skippedCount > 0
              ? '\n$skippedCount item(s) skipped (duplicates or cancelled).'
              : '';
          final failedMsg = failedCount > 0
              ? '\n$failedCount item(s) failed to import.'
              : '';
          _errorMessage =
              'Successfully imported $importedCount of ${items.length} products.$skippedMsg$failedMsg'
              '${errors.isNotEmpty ? '\n\nFirst few errors:\n${errors.take(5).join("\n")}' : ''}';
        } else {
          _statusMessage =
              'Import complete! Successfully imported ${items.length} products.';
        }
      });

      _logger.i(
        'Import complete: $importedCount products imported, $failedCount failed',
      );

      if (mounted) {
        if (failedCount > 0 || skippedCount > 0) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Import completed: $importedCount imported, $skippedCount skipped, $failedCount failed.',
              ),
              backgroundColor: Colors.orange,
              duration: const Duration(seconds: 5),
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Successfully imported ${items.length} products from ${categories.length} categories!',
              ),
              backgroundColor: Colors.green,
              duration: const Duration(seconds: 3),
            ),
          );
        }
      }
    } catch (e, stackTrace) {
      if (!mounted) return;

      _logger.e('Error importing products: $e');
      _logger.e('Stack trace: $stackTrace');

      setState(() {
        _isLoading = false;
        _hasError = true;
        _errorMessage =
            'Error importing products:\n\n${e.toString()}\n\n'
            'Please check:\n'
            '• The file is a valid Excel file (.xlsx)\n'
            '• The file uses the "Products" sheet\n'
            '• The file follows the template format';
        _statusMessage = 'Import failed';
      });

      // Check if widget is still mounted before showing snackbar
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error importing products: ${e.toString()}'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 5),
          ),
        );
      }
    }
  }
}

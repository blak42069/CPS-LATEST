import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../providers/items_provider.dart';
import '../models/item_model.dart';
import '../models/category_model.dart';
import '../services/item_service.dart';
import '../services/category_service.dart';
import '../services/permission_service.dart';
import '../models/permission_model_v2.dart';
import '../utils/constants.dart';
import '../utils/helpers.dart';
import '../widgets/custom_button.dart';
import '../widgets/custom_text_field.dart';
import '../widgets/loading_indicator.dart';
import '../widgets/duplicate_supplier_code_dialog.dart';
import '../widgets/navigation_back_button.dart';
import '../services/file_picker_service.dart';
import 'package:path/path.dart' as path;
import 'dart:convert';

class EditItemScreen extends StatefulWidget {
  final ItemModel item;
  final void Function(ItemModel)? onItemUpdated;

  const EditItemScreen({super.key, required this.item, this.onItemUpdated});

  @override
  State<EditItemScreen> createState() => _EditItemScreenState();
}

class _EditItemScreenState extends State<EditItemScreen> {
  final _formKey = GlobalKey<FormState>();
  final _supplierCodeController = TextEditingController();
  final _supplierNameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _unitPriceController = TextEditingController();
  final _modelNumberController = TextEditingController();
  final _stockQuantityController = TextEditingController();
  final _manufacturerUrlController = TextEditingController();
  bool _isLoading = false;
  String? _errorMessage;
  late List<String> _imageUrls;
  bool _noModelNumber = false;
  dynamic _selectedLocalImage; // For local file selection

  // Stock management state
  bool _inStockWithUs = false;
  bool _inStockWithSupplier = false;

  // Discontinued state
  bool _isDiscontinued = false;
  String? _replacementItemId;
  ItemModel? _replacementItem;
  bool _noReplacement = false;

  // Category selection state (only for items without category)
  List<CategoryModel> _categories = [];
  CategoryModel? _selectedCategory;
  bool _isLoadingCategories = false;
  final CategoryService _categoryService = CategoryService();
  final PermissionService _permissionService = PermissionService();

  @override
  void initState() {
    super.initState();
    // Initialize controllers with existing item data
    _supplierCodeController.text = widget.item.supplierCode;
    _supplierNameController.text = widget.item.supplierName;
    _descriptionController.text = widget.item.description;
    _unitPriceController.text = widget.item.unitPrice.toString();
    _modelNumberController.text = widget.item.modelNumber ?? '';
    _noModelNumber = widget.item.noModelNumber;
    _imageUrls = widget.item.images != null
        ? List.from(widget.item.images!)
        : [];

    // Initialize stock management fields
    _inStockWithUs = widget.item.inStockWithUs;
    _inStockWithSupplier = widget.item.inStockWithSupplier;
    _stockQuantityController.text = widget.item.stockQuantity?.toString() ?? '';

    // Initialize discontinued fields
    _isDiscontinued = widget.item.isDiscontinued;
    _replacementItemId = widget.item.replacementItemId;
    _noReplacement = widget.item.noReplacement;

    // Initialize manufacturer URL
    _manufacturerUrlController.text = widget.item.manufacturerUrl ?? '';

    // Load replacement item if exists
    if (_replacementItemId != null && _replacementItemId!.isNotEmpty) {
      _loadReplacementItem();
    }

    // Load categories if item doesn't have a category
    if (widget.item.categoryId == null || widget.item.categoryName == null) {
      _loadCategories();
    }
  }

  Future<void> _loadReplacementItem() async {
    if (_replacementItemId == null || _replacementItemId!.isEmpty) return;

    try {
      final itemService = Provider.of<ItemService>(context, listen: false);
      final item = await itemService.getItemById(_replacementItemId!);
      if (item != null && mounted) {
        setState(() {
          _replacementItem = item;
        });
      }
    } catch (e) {
      // Silently fail - replacement item might not exist
    }
  }

  Future<void> _loadCategories() async {
    setState(() {
      _isLoadingCategories = true;
    });

    try {
      final categories = await _categoryService.getAllCategories();
      if (mounted) {
        setState(() {
          _categories = categories;
          _isLoadingCategories = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoadingCategories = false;
        });
        Helpers.showErrorSnackbar(
          context,
          'Error loading categories: ${e.toString()}',
        );
      }
    }
  }

  Future<void> _showCategorySelectionDialog() async {
    if (_categories.isEmpty) {
      Helpers.showErrorSnackbar(
        context,
        'No categories available. Please create a category first.',
      );
      return;
    }

    if (!mounted) return;

    final selected = await showDialog<CategoryModel>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.grey[900],
        title: const Text(
          'Select Category',
          style: TextStyle(color: Colors.white),
        ),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: _categories.length,
            itemBuilder: (context, index) {
              final category = _categories[index];
              return ListTile(
                title: Text(
                  category.name,
                  style: const TextStyle(color: Colors.white),
                ),
                subtitle: category.description != null
                    ? Text(
                        category.description!,
                        style: TextStyle(color: Colors.grey[400]),
                      )
                    : null,
                onTap: () {
                  Navigator.pop(context, category);
                },
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );

    if (selected != null && mounted) {
      setState(() {
        _selectedCategory = selected;
      });
    }
  }

  Future<void> _showCreateCategoryDialog() async {
    final hasPermission = await _permissionService.hasPermission(
      Permission.createCategory,
    );

    if (!mounted) return;

    if (!hasPermission) {
      Helpers.showErrorSnackbar(
        context,
        'You do not have permission to create categories',
      );
      return;
    }

    final nameController = TextEditingController();
    final descriptionController = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.grey[900],
        title: const Text(
          'Create Category',
          style: TextStyle(color: Colors.white),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CustomTextField(
                label: 'Category Name',
                hint: 'Enter category name',
                controller: nameController,
              ),
              const SizedBox(height: 16),
              CustomTextField(
                label: 'Description (Optional)',
                hint: 'Enter description',
                controller: descriptionController,
                maxLines: 3,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              if (nameController.text.trim().isNotEmpty) {
                Navigator.pop(context, true);
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppConstants.primaryColor,
            ),
            child: const Text('Create'),
          ),
        ],
      ),
    );

    if (confirmed == true && nameController.text.trim().isNotEmpty) {
      try {
        // Check if name already exists
        final nameExists = await _categoryService.categoryNameExists(
          nameController.text.trim(),
        );
        if (nameExists) {
          if (mounted) {
            Helpers.showErrorSnackbar(
              context,
              'A category with this name already exists',
            );
          }
          return;
        }

        final newCategory = await _categoryService.createCategory(
          name: nameController.text.trim(),
          description: descriptionController.text.trim().isEmpty
              ? null
              : descriptionController.text.trim(),
        );

        // Reload categories
        await _loadCategories();

        // Select the newly created category
        if (mounted) {
          setState(() {
            _selectedCategory = newCategory;
          });
          Helpers.showSuccessSnackbar(context, 'Category created successfully');
        }
      } catch (e) {
        if (mounted) {
          Helpers.showErrorSnackbar(
            context,
            'Error creating category: ${e.toString()}',
          );
        }
      }
    }
  }

  @override
  void dispose() {
    _supplierCodeController.dispose();
    _supplierNameController.dispose();
    _descriptionController.dispose();
    _unitPriceController.dispose();
    _modelNumberController.dispose();
    _stockQuantityController.dispose();
    _manufacturerUrlController.dispose();
    super.dispose();
  }

  void _removeImageUrl(int index) {
    if (index >= 0 && index < _imageUrls.length) {
      setState(() {
        // Create a new list without the removed image to ensure state update is detected
        _imageUrls = List<String>.from(_imageUrls)..removeAt(index);
      });
      if (mounted) {
        Helpers.showSuccessSnackbar(context, 'Image removed');
      }
    }
  }

  /// Build image widget for data URL
  Widget _buildDataUrlImage(String dataUrl) {
    try {
      // Extract base64 data from data URL
      final base64String = dataUrl.split(',')[1];
      final bytes = base64Decode(base64String);
      return Image.memory(
        bytes,
        height: 100,
        width: 100,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) {
          return Container(
            height: 100,
            width: 100,
            color: Colors.grey.shade300,
            child: const Icon(Icons.error),
          );
        },
      );
    } catch (e) {
      return Container(
        height: 100,
        width: 100,
        color: Colors.grey.shade300,
        child: const Icon(Icons.error),
      );
    }
  }

  /// Show dialog to ask user how they want to add an image
  void _showImageSourceDialog() {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.grey[900],
        title: const Text(
          'Add Image (Optional)',
          style: TextStyle(color: Colors.white),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'How would you like to add an image?',
              style: TextStyle(color: Colors.white70, fontSize: 14),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.pop(context);
                _pickImageFromLocal();
              },
              icon: const Icon(Icons.photo_library),
              label: const Text('From Local Computer'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text(
              'Cancel',
              style: TextStyle(color: Colors.white70),
            ),
          ),
        ],
      ),
    );
  }

  /// Pick image from local computer
  Future<void> _pickImageFromLocal() async {
    try {
      final pickedImage = await FilePickerService.pickImage(
        maxWidth: 1200,
        maxHeight: 1200,
        imageQuality: 85,
      );

      if (pickedImage != null) {
        setState(() {
          _selectedLocalImage = pickedImage;
        });
        await _uploadLocalImage();
      }
    } catch (e) {
      if (mounted) {
        Helpers.showErrorSnackbar(
          context,
          'Error picking image: ${e.toString()}',
        );
      }
    }
  }

  /// Upload local image and add to list
  Future<void> _uploadLocalImage() async {
    if (_selectedLocalImage == null) return;

    setState(() {
      _isLoading = true;
    });

    try {
      String imageReference;
      Uint8List bytes;
      String? mimeType;

      // Get image bytes and type
      // Handle XFile or other types (works on web and mobile)
      bytes = await (_selectedLocalImage as dynamic).readAsBytes() as Uint8List;
      if (bytes.length > 10 * 1024 * 1024) {
        throw Exception(
          'File size exceeds 10MB limit. Please choose a smaller image.',
        );
      }
      // Try to get MIME type from the file object
      try {
        mimeType = (_selectedLocalImage as dynamic).mimeType as String?;
      } catch (e) {
        // If mimeType is not available, try to determine from name
        final name = ((_selectedLocalImage as dynamic).name as String?) ?? '';
        final ext = path.extension(name).toLowerCase();
        mimeType = _getMimeTypeFromExtension(ext);
      }

      // For web, convert to data URL; for other platforms, use data URL as well
      // (In production, you'd upload to Supabase Storage instead)
      final base64Image = base64Encode(bytes);
      final mime = mimeType ?? 'image/png';
      imageReference = 'data:$mime;base64,$base64Image';

      // Add image reference to list
      setState(() {
        _imageUrls.add(imageReference);
        _selectedLocalImage = null;
        _isLoading = false;
      });

      if (mounted) {
        Helpers.showSuccessSnackbar(context, 'Image added successfully!');
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
      if (mounted) {
        Helpers.showErrorSnackbar(
          context,
          'Error uploading image: ${e.toString()}',
        );
      }
    }
  }

  /// Select replacement item dialog
  Future<void> _selectReplacementItem() async {
    try {
      final itemService = Provider.of<ItemService>(context, listen: false);
      final allItems = await itemService.getAllItems();

      // Filter out current item and discontinued items
      final availableItems = allItems
          .where((item) => item.id != widget.item.id && !item.isDiscontinued)
          .toList();

      if (!mounted) return;

      final selectedItem = await showDialog<ItemModel>(
        context: context,
        builder: (context) => AlertDialog(
          backgroundColor: Colors.grey[900],
          title: const Text(
            'Select Replacement Item',
            style: TextStyle(color: Colors.white),
          ),
          content: SizedBox(
            width: double.maxFinite,
            child: availableItems.isEmpty
                ? const Text(
                    'No available items found',
                    style: TextStyle(color: Colors.white70),
                  )
                : ListView.builder(
                    shrinkWrap: true,
                    itemCount: availableItems.length,
                    itemBuilder: (context, index) {
                      final item = availableItems[index];
                      return ListTile(
                        title: Text(
                          item.description,
                          style: const TextStyle(color: Colors.white),
                        ),
                        subtitle: Text(
                          '${item.supplierCode} - ${Helpers.formatCurrency(item.unitPrice)}',
                          style: TextStyle(color: Colors.grey[400]),
                        ),
                        onTap: () {
                          Navigator.pop(context, item);
                        },
                      );
                    },
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
          ],
        ),
      );

      if (selectedItem != null && mounted) {
        setState(() {
          _replacementItem = selectedItem;
          _replacementItemId = selectedItem.id;
          _noReplacement = false;
        });
      }
    } catch (e) {
      if (mounted) {
        Helpers.showErrorSnackbar(
          context,
          'Error loading items: ${e.toString()}',
        );
      }
    }
  }

  /// Get MIME type from file extension
  String? _getMimeTypeFromExtension(String ext) {
    switch (ext.toLowerCase()) {
      case '.jpg':
      case '.jpeg':
        return 'image/jpeg';
      case '.png':
        return 'image/png';
      case '.gif':
        return 'image/gif';
      case '.webp':
        return 'image/webp';
      case '.bmp':
        return 'image/bmp';
      default:
        return 'image/png'; // Default fallback
    }
  }

  Future<void> _updateItem() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final itemService = Provider.of<ItemService>(context, listen: false);

      // Create updated item
      // Always pass the images list (even if empty) to ensure it's updated in the database
      // Create a new list instance to ensure proper state management
      final imagesList = _imageUrls.isEmpty
          ? <String>[]
          : List<String>.from(_imageUrls);

      // Parse stock quantity
      int? stockQuantity;
      if (_inStockWithUs && _stockQuantityController.text.trim().isNotEmpty) {
        stockQuantity = int.tryParse(_stockQuantityController.text.trim());
        if (stockQuantity == null || stockQuantity < 0) {
          setState(() {
            _errorMessage = 'Please enter a valid stock quantity';
            _isLoading = false;
          });
          return;
        }
      }

      // Validate discontinued item replacement
      if (_isDiscontinued &&
          !_noReplacement &&
          (_replacementItemId == null || _replacementItemId!.isEmpty)) {
        setState(() {
          _errorMessage =
              'Please select a replacement item or mark as "No Replacement"';
          _isLoading = false;
        });
        return;
      }

      // Update category if item didn't have one and user selected one
      String? categoryId;
      String? categoryName;
      if ((widget.item.categoryId == null ||
              widget.item.categoryName == null) &&
          _selectedCategory != null) {
        categoryId = _selectedCategory!.id;
        categoryName = _selectedCategory!.name;
      } else {
        categoryId = widget.item.categoryId;
        categoryName = widget.item.categoryName;
      }

      // Validate manufacturer URL if provided
      String? manufacturerUrl;
      if (_manufacturerUrlController.text.trim().isNotEmpty) {
        final url = _manufacturerUrlController.text.trim();
        // Ensure URL has a scheme
        if (!url.startsWith('http://') && !url.startsWith('https://')) {
          manufacturerUrl = 'https://$url';
        } else {
          manufacturerUrl = url;
        }
      }

      final newSupplierCode = _supplierCodeController.text.trim();

      // Check if supplier code was changed and if it conflicts with another item
      if (newSupplierCode.toLowerCase() !=
          widget.item.supplierCode.toLowerCase()) {
        final existingItem = await itemService.getItemBySupplierCode(
          newSupplierCode,
        );

        if (existingItem != null && existingItem.id != widget.item.id) {
          // Duplicate found - show dialog to let user choose
          if (!mounted) return;

          final choice = await showDialog<String>(
            context: context,
            barrierDismissible: false,
            builder: (context) => DuplicateSupplierCodeDialog(
              newItem: widget.item.copyWith(
                supplierCode: newSupplierCode,
                supplierName: _supplierNameController.text.trim(),
                description: _descriptionController.text.trim(),
                unitPrice: double.parse(_unitPriceController.text.trim()),
                images: imagesList,
                modelNumber: _noModelNumber
                    ? null
                    : (_modelNumberController.text.trim().isEmpty
                          ? null
                          : _modelNumberController.text.trim()),
                noModelNumber: _noModelNumber,
                inStockWithUs: _inStockWithUs,
                stockQuantity: _inStockWithUs ? stockQuantity : null,
                inStockWithSupplier: _inStockWithSupplier,
                isDiscontinued: _isDiscontinued,
                replacementItemId: _isDiscontinued && !_noReplacement
                    ? _replacementItemId
                    : null,
                noReplacement: _isDiscontinued ? _noReplacement : false,
                categoryId: categoryId,
                categoryName: categoryName,
                manufacturerUrl: manufacturerUrl,
              ),
              existingItem: existingItem,
              supplierCode: newSupplierCode,
            ),
          );

          if (!mounted) return;

          if (choice == null || choice == 'keep_existing') {
            // User chose to keep existing or cancelled
            setState(() {
              _isLoading = false;
              if (choice == null) {
                _errorMessage =
                    'Update cancelled. Please change the supplier code if you want to update this item.';
              } else {
                _errorMessage =
                    'Item not updated. The existing item with supplier code "$newSupplierCode" was kept.';
              }
            });
            return;
          }

          // User chose to keep new (updated item) - delete existing and update
          if (choice == 'keep_new') {
            await itemService.deleteItem(existingItem.id);
            // Continue with updating the item below
          }
        }
      }

      if (!mounted) return;

      final updatedItem = widget.item.copyWith(
        supplierCode: newSupplierCode,
        supplierName: _supplierNameController.text.trim(),
        description: _descriptionController.text.trim(),
        unitPrice: double.parse(_unitPriceController.text.trim()),
        images: imagesList,
        modelNumber: _noModelNumber
            ? null
            : (_modelNumberController.text.trim().isEmpty
                  ? null
                  : _modelNumberController.text.trim()),
        noModelNumber: _noModelNumber,
        inStockWithUs: _inStockWithUs,
        stockQuantity: _inStockWithUs ? stockQuantity : null,
        inStockWithSupplier: _inStockWithSupplier,
        isDiscontinued: _isDiscontinued,
        replacementItemId: _isDiscontinued && !_noReplacement
            ? _replacementItemId
            : null,
        noReplacement: _isDiscontinued ? _noReplacement : false,
        categoryId: categoryId,
        categoryName: categoryName,
        manufacturerUrl: manufacturerUrl,
      );

      // Update item in database
      final itemsProvider = Provider.of<ItemsProvider>(context, listen: false);
      await itemService.updateItem(updatedItem);

      // Notify provider to refresh items list
      await itemsProvider.refresh();

      // Call callback if provided
      if (widget.onItemUpdated != null) {
        widget.onItemUpdated!(updatedItem);
      }

      // Show success message and return to previous screen
      if (mounted) {
        Helpers.showSuccessSnackbar(context, 'Item updated successfully');
        Navigator.pop(context, updatedItem);
      }
    } catch (e) {
      setState(() {
        _errorMessage = e.toString();
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Edit Item')),
      body: Stack(
        children: [
          SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_errorMessage != null) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppConstants.errorColor.withAlpha(25),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppConstants.errorColor),
                    ),
                    child: Text(
                      _errorMessage!,
                      style: TextStyle(
                        color: AppConstants.errorColor,
                        fontWeight: FontWeight.w500,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  const SizedBox(height: 16),
                ],

                Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      CustomTextField(
                        label: 'Supplier Code',
                        hint: 'Enter supplier code',
                        controller: _supplierCodeController,
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Please enter supplier code';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                      CustomTextField(
                        label: 'Supplier Name',
                        hint: 'Enter supplier name',
                        controller: _supplierNameController,
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Please enter supplier name';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                      CustomTextField(
                        label: 'Item Description',
                        hint: 'Enter item description',
                        controller: _descriptionController,
                        maxLines: 2,
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Please enter item description';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                      CustomTextField(
                        label: 'Model Number (if applicable)',
                        hint: 'Add item model number',
                        controller: _modelNumberController,
                        readOnly: _noModelNumber,
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Checkbox(
                            value: _noModelNumber,
                            onChanged: (value) {
                              setState(() {
                                _noModelNumber = value ?? false;
                                if (_noModelNumber) {
                                  _modelNumberController.clear();
                                }
                              });
                            },
                          ),
                          const Expanded(
                            child: Text(
                              'Product without model number',
                              style: TextStyle(fontSize: 14),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      CustomTextField(
                        label: 'Unit Price',
                        hint: 'Enter unit price',
                        controller: _unitPriceController,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(
                            RegExp(r'^\d+\.?\d{0,2}'),
                          ),
                        ],
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Please enter unit price';
                          }
                          if (double.tryParse(value) == null) {
                            return 'Please enter a valid number';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                      CustomTextField(
                        label: 'Product Manufacturer Information (Weblink)',
                        hint:
                            'Enter manufacturer website URL (e.g., https://example.com)',
                        controller: _manufacturerUrlController,
                        keyboardType: TextInputType.url,
                        validator: (value) {
                          if (value != null && value.isNotEmpty) {
                            final url = value.trim();
                            // Basic URL validation - allow URLs with or without scheme
                            if (url.isNotEmpty) {
                              final testUrl =
                                  url.startsWith('http://') ||
                                      url.startsWith('https://')
                                  ? url
                                  : 'https://$url';
                              if (Uri.tryParse(testUrl) == null) {
                                return 'Please enter a valid URL';
                              }
                            }
                          }
                          return null;
                        },
                      ),

                      // Category Selection Section (only shown if item doesn't have a category)
                      if (widget.item.categoryId == null ||
                          widget.item.categoryName == null) ...[
                        const SizedBox(height: 24),
                        const Divider(),
                        const SizedBox(height: 16),
                        const Text(
                          'Category Assignment',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 18,
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'This item does not have a category. Please select an existing category or create a new one.',
                          style: TextStyle(fontSize: 14, color: Colors.grey),
                        ),
                        const SizedBox(height: 16),

                        // Show selected category or selection buttons
                        if (_selectedCategory != null) ...[
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.green[50],
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.green[300]!),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.check_circle,
                                  color: Colors.green[700],
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _selectedCategory!.name,
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          color: Colors.green[900],
                                        ),
                                      ),
                                      if (_selectedCategory!.description !=
                                          null)
                                        Text(
                                          _selectedCategory!.description!,
                                          style: TextStyle(
                                            color: Colors.green[700],
                                            fontSize: 12,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.close),
                                  onPressed: () {
                                    setState(() {
                                      _selectedCategory = null;
                                    });
                                  },
                                ),
                              ],
                            ),
                          ),
                        ] else ...[
                          if (_isLoadingCategories) ...[
                            const Padding(
                              padding: EdgeInsets.all(16.0),
                              child: Center(child: CircularProgressIndicator()),
                            ),
                          ] else ...[
                            Row(
                              children: [
                                Expanded(
                                  child: ElevatedButton.icon(
                                    onPressed: _categories.isEmpty
                                        ? null
                                        : _showCategorySelectionDialog,
                                    icon: const Icon(Icons.list),
                                    label: const Text(
                                      'Select Existing Category',
                                    ),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor:
                                          AppConstants.primaryColor,
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 12,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: ElevatedButton.icon(
                                    onPressed: _showCreateCategoryDialog,
                                    icon: const Icon(Icons.add),
                                    label: const Text('Create New Category'),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.green[600],
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 12,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            if (_categories.isEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Text(
                                  'No categories available. Click "Create New Category" to add one.',
                                  style: TextStyle(
                                    color: Colors.orange[700],
                                    fontSize: 12,
                                    fontStyle: FontStyle.italic,
                                  ),
                                ),
                              ),
                          ],
                        ],
                        const SizedBox(height: 24),
                      ],

                      // Stock Management Section
                      const Divider(),
                      const SizedBox(height: 16),
                      const Text(
                        'Stock Management',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 18,
                        ),
                      ),
                      const SizedBox(height: 16),

                      // In Stock With Us
                      Row(
                        children: [
                          Checkbox(
                            value: _inStockWithUs,
                            onChanged: (value) {
                              setState(() {
                                _inStockWithUs = value ?? false;
                                if (!_inStockWithUs) {
                                  _stockQuantityController.clear();
                                }
                              });
                            },
                          ),
                          const Expanded(
                            child: Text(
                              'In Stock With Us',
                              style: TextStyle(fontSize: 14),
                            ),
                          ),
                        ],
                      ),

                      // Stock Quantity (only if in stock with us)
                      if (_inStockWithUs) ...[
                        const SizedBox(height: 8),
                        CustomTextField(
                          label: 'Stock Quantity',
                          hint: 'Enter quantity in stock',
                          controller: _stockQuantityController,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          validator: (value) {
                            if (_inStockWithUs &&
                                (value == null || value.isEmpty)) {
                              return 'Please enter stock quantity';
                            }
                            if (_inStockWithUs &&
                                value != null &&
                                value.isNotEmpty) {
                              final qty = int.tryParse(value);
                              if (qty == null || qty < 0) {
                                return 'Please enter a valid quantity';
                              }
                            }
                            return null;
                          },
                        ),
                      ],

                      const SizedBox(height: 16),

                      // In Stock With Supplier
                      Row(
                        children: [
                          Checkbox(
                            value: _inStockWithSupplier,
                            onChanged: (value) {
                              setState(() {
                                _inStockWithSupplier = value ?? false;
                              });
                            },
                          ),
                          const Expanded(
                            child: Text(
                              'In Stock With Supplier',
                              style: TextStyle(fontSize: 14),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 24),

                      // Discontinued Section
                      const Divider(),
                      const SizedBox(height: 16),
                      const Text(
                        'Discontinued Status',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 18,
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Is Discontinued
                      Row(
                        children: [
                          Checkbox(
                            value: _isDiscontinued,
                            onChanged: (value) {
                              setState(() {
                                _isDiscontinued = value ?? false;
                                if (!_isDiscontinued) {
                                  _replacementItemId = null;
                                  _replacementItem = null;
                                  _noReplacement = false;
                                }
                              });
                            },
                          ),
                          const Expanded(
                            child: Text(
                              'Mark as Discontinued',
                              style: TextStyle(fontSize: 14),
                            ),
                          ),
                        ],
                      ),

                      // Replacement Item (only if discontinued)
                      if (_isDiscontinued) ...[
                        const SizedBox(height: 16),
                        const Text(
                          'Replacement Item:',
                          style: TextStyle(
                            fontWeight: FontWeight.w500,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 8),

                        // Show selected replacement item or selection buttons
                        if (_replacementItem != null) ...[
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.grey[200],
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.grey[400]!),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _replacementItem!.description,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      Text(
                                        'Code: ${_replacementItem!.supplierCode}',
                                        style: TextStyle(
                                          color: Colors.grey[600],
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.close),
                                  onPressed: () {
                                    setState(() {
                                      _replacementItem = null;
                                      _replacementItemId = null;
                                    });
                                  },
                                ),
                              ],
                            ),
                          ),
                        ] else ...[
                          Row(
                            children: [
                              Expanded(
                                child: ElevatedButton.icon(
                                  onPressed: _noReplacement
                                      ? null
                                      : _selectReplacementItem,
                                  icon: const Icon(Icons.search),
                                  label: const Text('Select Replacement Item'),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppConstants.primaryColor,
                                    foregroundColor: Colors.white,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: ElevatedButton.icon(
                                  onPressed: _replacementItemId != null
                                      ? null
                                      : () {
                                          setState(() {
                                            _noReplacement = true;
                                            _replacementItemId = null;
                                            _replacementItem = null;
                                          });
                                        },
                                  icon: const Icon(Icons.block),
                                  label: const Text('No Replacement'),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.grey[600],
                                    foregroundColor: Colors.white,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (_noReplacement)
                            Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Colors.orange[50],
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: Colors.orange[300]!,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.info_outline,
                                      color: Colors.orange[700],
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        'No replacement available for this item',
                                        style: TextStyle(
                                          color: Colors.orange[900],
                                          fontSize: 12,
                                        ),
                                      ),
                                    ),
                                    TextButton(
                                      onPressed: () {
                                        setState(() {
                                          _noReplacement = false;
                                        });
                                      },
                                      child: const Text('Change'),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ],

                      const SizedBox(height: 24),

                      // Image section header
                      Row(
                        children: [
                          const Text(
                            'Images (Optional)',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                          const Spacer(),
                          CustomButton(
                            text: 'Add Image',
                            onPressed: _showImageSourceDialog,
                            icon: Icons.add_photo_alternate,
                            type: ButtonType.secondary,
                            isFullWidth: false,
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Display added images
                      if (_imageUrls.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        const Text(
                          'Current Images:',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          height: 100,
                          child: ListView.builder(
                            scrollDirection: Axis.horizontal,
                            itemCount: _imageUrls.length,
                            itemBuilder: (context, index) {
                              final imageUrl = _imageUrls[index];
                              final isDataUrl = imageUrl.startsWith('data:');
                              final isBlobUrl = imageUrl.startsWith('blob:');

                              return Padding(
                                padding: const EdgeInsets.only(right: 8.0),
                                child: Stack(
                                  clipBehavior: Clip.none,
                                  children: [
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(8),
                                      child: isDataUrl
                                          ? _buildDataUrlImage(imageUrl)
                                          : isBlobUrl
                                          ? Container(
                                              height: 100,
                                              width: 100,
                                              color: Colors.grey.shade300,
                                              child: const Icon(
                                                Icons.error,
                                                color: Colors.grey,
                                              ),
                                            )
                                          : Image.network(
                                              imageUrl,
                                              height: 100,
                                              width: 100,
                                              fit: BoxFit.cover,
                                              headers: {
                                                'Accept': 'image/*',
                                                'User-Agent':
                                                    'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36',
                                                'Referer':
                                                    'https://www.google.com/',
                                              },
                                              errorBuilder:
                                                  (context, error, stackTrace) {
                                                    return Container(
                                                      height: 100,
                                                      width: 100,
                                                      color:
                                                          Colors.grey.shade300,
                                                      child: const Icon(
                                                        Icons.error,
                                                      ),
                                                    );
                                                  },
                                              loadingBuilder: (context, child, loadingProgress) {
                                                if (loadingProgress == null) {
                                                  return child;
                                                }
                                                return Container(
                                                  height: 100,
                                                  width: 100,
                                                  color: Colors.grey.shade200,
                                                  child: Center(
                                                    child: CircularProgressIndicator(
                                                      value:
                                                          loadingProgress
                                                                  .expectedTotalBytes !=
                                                              null
                                                          ? loadingProgress
                                                                    .cumulativeBytesLoaded /
                                                                loadingProgress
                                                                    .expectedTotalBytes!
                                                          : null,
                                                    ),
                                                  ),
                                                );
                                              },
                                            ),
                                    ),
                                    Positioned(
                                      top: -4,
                                      right: -4,
                                      child: Material(
                                        color: Colors.transparent,
                                        child: InkWell(
                                          onTap: () => _removeImageUrl(index),
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                          child: Container(
                                            padding: const EdgeInsets.all(4),
                                            decoration: const BoxDecoration(
                                              color: Colors.red,
                                              shape: BoxShape.circle,
                                              boxShadow: [
                                                BoxShadow(
                                                  color: Colors.black26,
                                                  blurRadius: 4,
                                                  offset: Offset(0, 2),
                                                ),
                                              ],
                                            ),
                                            child: const Icon(
                                              Icons.close,
                                              color: Colors.white,
                                              size: 16,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ),
                      ],

                      const SizedBox(height: 24),
                      _isLoading
                          ? const LoadingIndicator(message: 'Updating item...')
                          : CustomButton(
                              text: 'Update Item',
                              onPressed: _updateItem,
                              icon: Icons.save,
                            ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          // Back button at top right
          const NavigationBackButton(backText: 'Back to Admin Panel'),
        ],
      ),
    );
  }
}

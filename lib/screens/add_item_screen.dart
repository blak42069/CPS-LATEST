import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../providers/items_provider.dart';
import 'package:uuid/uuid.dart';
import 'package:path/path.dart' as path;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'dart:convert';
import '../models/item_model.dart';
import '../services/auth_service.dart';
import '../services/item_service.dart';
import '../utils/constants.dart';
import '../utils/helpers.dart';
import '../widgets/custom_button.dart';
import '../widgets/custom_text_field.dart';
import '../widgets/loading_indicator.dart';
import '../widgets/duplicate_supplier_code_dialog.dart';
import '../services/file_picker_service.dart';
import '../services/notification_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AddItemScreen extends StatefulWidget {
  final void Function(ItemModel)? onItemAdded;
  final bool isRequestMode;

  const AddItemScreen({
    super.key,
    this.onItemAdded,
    this.isRequestMode = false,
  });

  @override
  State<AddItemScreen> createState() => _AddItemScreenState();
}

class _AddItemScreenState extends State<AddItemScreen> {
  final _formKey = GlobalKey<FormState>();
  final _supplierCodeController = TextEditingController();
  final _supplierNameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _unitPriceController = TextEditingController();
  final _userNameController = TextEditingController();
  final _userPinController = TextEditingController();
  final _modelNumberController = TextEditingController();
  final _manufacturerUrlController = TextEditingController();
  bool _isLoading = false;
  String? _errorMessage;
  List<String> _imageUrls = [];
  bool _noModelNumber = false;
  dynamic _selectedLocalImage; // For local file selection
  String? _stockStatus; // 'in_stock' or 'with_supplier'

  @override
  void initState() {
    super.initState();
    _loadCurrentUser();
  }

  @override
  void dispose() {
    _supplierCodeController.dispose();
    _supplierNameController.dispose();
    _descriptionController.dispose();
    _unitPriceController.dispose();
    _userNameController.dispose();
    _userPinController.dispose();
    _modelNumberController.dispose();
    _manufacturerUrlController.dispose();
    super.dispose();
  }

  Future<void> _loadCurrentUser() async {
    try {
      final authService = Provider.of<AuthService>(context, listen: false);
      final user = await authService.getCurrentUser();

      setState(() {
        if (user != null) {
          _userNameController.text = user.fullName;
          _userPinController.text = user.pin;
        }
      });
    } catch (e) {
      // Ignore error
    }
  }

  Future<void> _createItemRequest(ItemModel item) async {
    try {
      final authService = Provider.of<AuthService>(context, listen: false);
      final currentUser = await authService.getCurrentUser();
      if (currentUser == null) {
        throw Exception('User not authenticated');
      }

      final notificationService = NotificationService();
      
      // Get all admin users
      final supabase = Supabase.instance.client;
      final adminsResponse = await supabase
          .from('users')
          .select('id, email, first_name, last_name')
          .eq('is_admin', true)
          .eq('is_active', true);

      if (adminsResponse.isEmpty || (adminsResponse as List).isEmpty) {
        throw Exception('No admin users found to notify');
      }

      // Create notification for each admin
      final adminsList = adminsResponse as List;
      for (final admin in adminsList) {
        final adminData = admin as Map<String, dynamic>;
        final adminId = adminData['id'] as String;
        
        // Create detailed message with item information
        final message = '${currentUser.fullName} has requested to add a new item to the database:\n\n'
            'Supplier Code: ${item.supplierCode}\n'
            'Supplier Name: ${item.supplierName}\n'
            'Description: ${item.description}\n'
            'Unit Price: R ${item.unitPrice.toStringAsFixed(2)}\n'
            '${item.modelNumber != null ? 'Model Number: ${item.modelNumber}\n' : ''}'
            '${item.manufacturerUrl != null ? 'Manufacturer URL: ${item.manufacturerUrl}\n' : ''}'
            'Stock Status: ${item.inStockWithUs ? 'In Stock With Us' : (item.inStockWithSupplier ? 'In Stock With Supplier' : 'Not in Stock')}\n\n'
            'Please review and approve this item request.';

        await notificationService.createNotification(
          userId: adminId,
          title: 'New Item Request',
          message: message,
          type: 'item_request',
          relatedId: item.id,
        );
      }
    } catch (e) {
      throw Exception('Failed to create item request: ${e.toString()}');
    }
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
      final dynamicImage = _selectedLocalImage as dynamic;
      bytes = await dynamicImage.readAsBytes() as Uint8List;
      if (bytes.length > 10 * 1024 * 1024) {
        throw Exception(
          'File size exceeds 10MB limit. Please choose a smaller image.',
        );
      }
      // Try to get MIME type from the file object
      try {
        mimeType = dynamicImage.mimeType as String?;
      } catch (e) {
        // If mimeType is not available, try to determine from name
        final name = (dynamicImage.name as String?) ?? '';
        final ext = path.extension(name).toLowerCase();
        mimeType = _getMimeTypeFromExtension(ext);
      }

      // For web, convert to data URL; for other platforms, save to file system
      if (kIsWeb) {
        // Convert bytes to base64 data URL for web
        final base64Image = base64Encode(bytes);
        final mime = mimeType ?? 'image/png';
        imageReference = 'data:$mime;base64,$base64Image';
      } else {
        // For non-web platforms, we can't use path_provider on web
        // So we'll also use data URL as fallback
        // In a real app, you'd upload to Supabase Storage here
        final base64Image = base64Encode(bytes);
        final mime = mimeType ?? 'image/png';
        imageReference = 'data:$mime;base64,$base64Image';
      }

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

  Future<void> _addItem() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final itemService = Provider.of<ItemService>(context, listen: false);

      // Create new item
      // Always pass the images list (even if empty) to ensure it's saved correctly
      // Create a new list instance to ensure proper state management
      final imagesList = _imageUrls.isEmpty
          ? <String>[]
          : List<String>.from(_imageUrls);

      // Validate and format manufacturer URL if provided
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

      final supplierCode = _supplierCodeController.text.trim();

      // Check if supplier code already exists
      final existingItem = await itemService.getItemBySupplierCode(supplierCode);

      if (existingItem != null) {
        // Duplicate found - show dialog to let user choose
        if (!mounted) return;

        final choice = await showDialog<String>(
          context: context,
          barrierDismissible: false,
          builder: (context) => DuplicateSupplierCodeDialog(
            newItem: ItemModel(
              id: const Uuid().v4(),
              supplierCode: supplierCode,
              supplierName: _supplierNameController.text.trim(),
              description: _descriptionController.text.trim(),
              unitPrice: double.parse(_unitPriceController.text.trim()),
              addedByUserName: _userNameController.text.trim(),
              addedByUserPin: _userPinController.text.trim(),
              images: imagesList,
              modelNumber: _noModelNumber
                  ? null
                  : (_modelNumberController.text.trim().isEmpty
                        ? null
                        : _modelNumberController.text.trim()),
              noModelNumber: _noModelNumber,
              manufacturerUrl: manufacturerUrl,
              inStockWithUs: _stockStatus == 'in_stock',
              inStockWithSupplier: _stockStatus == 'with_supplier',
            ),
            existingItem: existingItem,
            supplierCode: supplierCode,
          ),
        );

        if (!mounted) return;

        if (choice == null || choice == 'keep_existing') {
          // User chose to keep existing or cancelled
          setState(() {
            _isLoading = false;
            if (choice == null) {
              _errorMessage = 'Operation cancelled. Please change the supplier code if you want to add a new item.';
            } else {
              _errorMessage = 'Item not added. The existing item with supplier code "$supplierCode" was kept.';
            }
          });
          return;
        }

        // User chose to keep new - delete existing and add new
        if (choice == 'keep_new') {
          await itemService.deleteItem(existingItem.id);
          // Continue with adding the new item below
        }
      }

      if (!mounted) return;

      final item = ItemModel(
        id: const Uuid().v4(),
        supplierCode: supplierCode,
        supplierName: _supplierNameController.text.trim(),
        description: _descriptionController.text.trim(),
        unitPrice: double.parse(_unitPriceController.text.trim()),
        addedByUserName: _userNameController.text.trim(),
        addedByUserPin: _userPinController.text.trim(),
        images: imagesList,
        modelNumber: _noModelNumber
            ? null
            : (_modelNumberController.text.trim().isEmpty
                  ? null
                  : _modelNumberController.text.trim()),
        noModelNumber: _noModelNumber,
        manufacturerUrl: manufacturerUrl,
        inStockWithUs: _stockStatus == 'in_stock',
        inStockWithSupplier: _stockStatus == 'with_supplier',
      );

      if (widget.isRequestMode) {
        // Request mode: Create notification for admins instead of adding directly
        await _createItemRequest(item);
        
        if (mounted) {
          Helpers.showSuccessSnackbar(
            context,
            'Item request submitted. An admin will review and approve it.',
          );
          Navigator.pop(context);
        }
      } else {
        // Normal mode: Add item directly to database
        final itemsProvider = Provider.of<ItemsProvider>(context, listen: false);
        final addedItem = await itemService.addItem(item);

        // Notify provider to refresh items list
        await itemsProvider.refresh();

        // Call callback if provided
        if (widget.onItemAdded != null) {
          widget.onItemAdded!(addedItem);
        }

        // Show success message and return to previous screen
        if (mounted) {
          Helpers.showSuccessSnackbar(context, 'Item added successfully');
          Navigator.pop(context, addedItem);
        }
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
      appBar: AppBar(
        title: Text(widget.isRequestMode ? 'Request New Item' : 'Add New Item'),
      ),
      body: SingleChildScrollView(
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

                  // Stock Status Selection
                  const Text(
                    'Stock Status',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey.shade300),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: RadioGroup<String>(
                      groupValue: _stockStatus,
                      onChanged: (String? value) {
                        setState(() {
                          _stockStatus = value;
                        });
                      },
                      child: Column(
                        children: [
                          RadioListTile<String>(
                            title: const Text('In Stock'),
                            subtitle: const Text(
                              'Product is available in our inventory',
                            ),
                            value: 'in_stock',
                          ),
                          const Divider(height: 1),
                          RadioListTile<String>(
                            title: const Text('With Supplier'),
                            subtitle: const Text(
                              'Product needs to be ordered from supplier',
                            ),
                            value: 'with_supplier',
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  CustomTextField(
                    label: 'User\'s Name',
                    hint: 'Enter your name',
                    controller: _userNameController,
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Please enter your name';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  CustomTextField(
                    label: 'User\'s 4-digit PIN',
                    hint: 'Enter your PIN',
                    controller: _userPinController,
                    obscureText: true,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(4),
                    ],
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Please enter your PIN';
                      }
                      if (value.length != 4) {
                        return 'PIN must be 4 digits';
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
                      'Added Images:',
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
                                                  color: Colors.grey.shade300,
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
                                      borderRadius: BorderRadius.circular(12),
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
                      ? const LoadingIndicator(message: 'Adding item...')
                      : CustomButton(
                          text: 'Add Item',
                          onPressed: _addItem,
                          icon: Icons.add_circle,
                        ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

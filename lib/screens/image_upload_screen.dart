import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:file_selector/file_selector.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import 'package:path/path.dart' as path;

import '../services/file_picker_service.dart';

import '../models/item_model.dart';
import '../services/item_service.dart';
import '../widgets/custom_button.dart';
import '../widgets/custom_text_field.dart';
import '../widgets/loading_indicator.dart';
import '../utils/helpers.dart';

// Import path_provider only for non-web platforms
import 'package:path_provider/path_provider.dart';

enum ImageUploadMode { localFile, url, both }

class ImageUploadScreen extends StatefulWidget {
  final ItemModel item;
  final ImageUploadMode initialMode;

  const ImageUploadScreen({
    super.key,
    required this.item,
    this.initialMode = ImageUploadMode.both,
  });

  @override
  State<ImageUploadScreen> createState() => _ImageUploadScreenState();
}

class _ImageUploadScreenState extends State<ImageUploadScreen> {
  final _formKey = GlobalKey<FormState>();
  final _imageUrlController = TextEditingController();
  // final _logger = Logger.getLogger('ImageUploadScreen');

  bool _isLoading = false;
  String? _errorMessage;
  String? _successMessage;
  dynamic _selectedImage; // Can be File or XFile depending on platform
  late ImageUploadMode _currentMode;

  @override
  void initState() {
    super.initState();
    _currentMode = widget.initialMode;
  }

  @override
  void dispose() {
    _imageUrlController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    try {
      final pickedImage = await FilePickerService.pickImage(
        maxWidth: 1200,
        maxHeight: 1200,
        imageQuality: 85,
      );

      if (pickedImage != null) {
        setState(() {
          _selectedImage = pickedImage;
        });
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Error picking image: ${e.toString()}';
      });
    }
  }

  Future<void> _uploadImageFromUrl() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _successMessage = null;
    });

    try {
      final imageUrl = _imageUrlController.text.trim();

      // Show progress message
      setState(() {
        _successMessage = 'Processing image URL...';
      });

      // For local DB mode, just add the URL directly
      await _addImageToItem(imageUrl);
      setState(() {
        _successMessage = 'Image URL added successfully!';
        _isLoading = false;
        _imageUrlController.clear();
      });
    } catch (e) {
      setState(() {
        _errorMessage = e.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _uploadImageFromFile() async {
    if (_selectedImage == null) {
      setState(() {
        _errorMessage = 'Please select an image first';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _successMessage = null;
    });

    try {
      String? imageReference;

      // For all platforms, save to file system
      final filePath = FilePickerService.getFilePath(_selectedImage);
      final fileExt = path.extension(filePath);
      final fileName = '${const Uuid().v4()}$fileExt';

      // Save the image to the app's documents directory
      final appDir = await getApplicationDocumentsDirectory();
      final imagesDir = Directory(path.join(appDir.path, 'images'));

      // Create images directory if it doesn't exist
      if (!await imagesDir.exists()) {
        await imagesDir.create(recursive: true);
      }

      if (_selectedImage is File) {
        final file = _selectedImage as File;
        final fileSize = await file.length();
        if (fileSize > 10 * 1024 * 1024) {
          throw Exception(
            'File size exceeds 10MB limit. Please choose a smaller image.',
          );
        }
        final newPath = path.join(imagesDir.path, fileName);
        await file.copy(newPath);
        imageReference = newPath;
      } else if (_selectedImage is XFile) {
        final xFile = _selectedImage as XFile;
        final bytes = await xFile.readAsBytes();
        if (bytes.length > 10 * 1024 * 1024) {
          throw Exception(
            'File size exceeds 10MB limit. Please choose a smaller image.',
          );
        }
        final newPath = path.join(imagesDir.path, fileName);
        final newFile = File(newPath);
        await newFile.writeAsBytes(bytes);
        imageReference = newPath;
      }

      if (imageReference == null) {
        throw Exception('Failed to save image.');
      }

      // Add image reference to item
      await _addImageToItem(imageReference);

      setState(() {
        _successMessage = 'Image uploaded successfully!';
        _isLoading = false;
        _selectedImage = null;
      });
    } catch (e) {
      setState(() {
        _errorMessage = 'Upload error: ${e.toString()}';
        _isLoading = false;
      });
    }
  }

  Future<void> _addImageToItem(String imageUrl) async {
    final itemService = Provider.of<ItemService>(context, listen: false);

    // Create a new list with the existing images (if any) plus the new one
    List<String> updatedImages = [];
    if (widget.item.images != null) {
      updatedImages = List.from(widget.item.images!);
    }
    updatedImages.add(imageUrl);

    final updatedItem = widget.item.copyWith(images: updatedImages);

    await itemService.updateItem(updatedItem);
  }

  // Build image preview based on the type of selected image
  Widget _buildImagePreview() {
    if (_selectedImage is File) {
      return Image.file(
        _selectedImage as File,
        height: 200,
        width: double.infinity,
        fit: BoxFit.cover,
      );
    } else if (_selectedImage is XFile) {
      return FutureBuilder<Uint8List>(
        future: (_selectedImage as XFile).readAsBytes(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.done &&
              snapshot.hasData) {
            return Image.memory(
              snapshot.data!,
              height: 200,
              width: double.infinity,
              fit: BoxFit.cover,
            );
          } else {
            return const SizedBox(
              height: 200,
              child: Center(child: CircularProgressIndicator()),
            );
          }
        },
      );
    } else {
      return const SizedBox(
        height: 200,
        child: Center(child: Text('Unsupported image format')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Add Image')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Item info
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.item.description,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text('Code: ${widget.item.supplierCode}'),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // CORS Information Card
            Card(
              color: Colors.blue.shade50,
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.info_outline, color: Colors.blue.shade700),
                        const SizedBox(width: 8),
                        const Text(
                          'About Image URLs',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Some image URLs (especially from Google Images) may not work directly due to security restrictions. '
                      'If you encounter issues, try one of these solutions:',
                      style: TextStyle(fontSize: 14),
                    ),
                    const SizedBox(height: 8),
                    const Text('• Use the "Download & Upload" option below'),
                    const Text(
                      '• Try URLs from Imgur, Cloudinary, or Unsplash',
                    ),
                    const Text(
                      '• Download the image to your device first, then upload it',
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Error message
            if (_errorMessage != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.red.shade100,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.red),
                ),
                child: Text(
                  _errorMessage!,
                  style: const TextStyle(color: Colors.red),
                ),
              ),
              const SizedBox(height: 16),
            ],

            // Success message
            if (_successMessage != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.green.shade100,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.green),
                ),
                child: Text(
                  _successMessage!,
                  style: const TextStyle(color: Colors.green),
                ),
              ),
              const SizedBox(height: 16),
            ],

            // Option 1: Upload from URL (show if mode is url or both)
            if (_currentMode == ImageUploadMode.url ||
                _currentMode == ImageUploadMode.both)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Add Image URL (Optional)',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 16),
                        CustomTextField(
                          label: 'Image URL (Optional)',
                          hint: 'Enter image URL',
                          controller: _imageUrlController,
                          validator: (value) {
                            // Make URL optional - only validate if user enters something
                            if (value != null && value.isNotEmpty) {
                              final uri = Uri.tryParse(value);
                              if (uri == null || !uri.isAbsolute) {
                                return 'Please enter a valid URL';
                              }
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 16),
                        CustomButton(
                          text: 'Add URL',
                          onPressed: () async {
                            // URL is optional, so only validate if something is entered
                            if (_imageUrlController.text.trim().isNotEmpty) {
                              if (!_formKey.currentState!.validate()) {
                                return;
                              }
                              await _uploadImageFromUrl();
                            } else {
                              // If URL is empty, just close or show info
                              Helpers.showInfoSnackbar(
                                context,
                                'No URL entered. Image is optional.',
                              );
                              Navigator.pop(context);
                            }
                          },
                          icon: Icons.link,
                          type: ButtonType.primary,
                        ),
                        const SizedBox(height: 8),
                        TextButton(
                          onPressed: () {
                            Navigator.pop(context);
                          },
                          child: const Text('Skip - Images are optional'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 24),

            // Option 2: Upload from device (show if mode is localFile or both)
            if (_currentMode == ImageUploadMode.localFile ||
                _currentMode == ImageUploadMode.both)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Upload from Device (Optional)',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 16),
                      if (_selectedImage != null) ...[
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: _buildImagePreview(),
                        ),
                        const SizedBox(height: 16),
                      ],
                      Row(
                        children: [
                          Expanded(
                            child: CustomButton(
                              text: 'Select Image',
                              onPressed: _pickImage,
                              icon: Icons.photo_library,
                              type: ButtonType.secondary,
                            ),
                          ),
                          if (_selectedImage != null) ...[
                            const SizedBox(width: 16),
                            Expanded(
                              child: CustomButton(
                                text: 'Upload',
                                onPressed: _uploadImageFromFile,
                                icon: Icons.cloud_upload,
                                type: ButtonType.primary,
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: () {
                          Navigator.pop(context);
                        },
                        child: const Text('Skip - Images are optional'),
                      ),
                    ],
                  ),
                ),
              ),

            // Loading indicator
            if (_isLoading) ...[
              const SizedBox(height: 24),
              const LoadingIndicator(message: 'Processing image...'),
            ],
          ],
        ),
      ),
    );
  }
}

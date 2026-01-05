import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:image_picker/image_picker.dart';
import 'package:file_selector/file_selector.dart';
import '../utils/constants.dart';
import '../utils/platform_helper.dart';

/// A widget for uploading images from local storage or URLs
class ImageUploadWidget extends StatefulWidget {
  final List<String> initialImages;
  final void Function(List<String>) onImagesChanged;
  final void Function(List<String>) onImagesArchived;
  final int maxImages;
  final int maxSizeInMB;
  final bool allowMultiple;
  final bool showUrlInput;

  const ImageUploadWidget({
    super.key,
    this.initialImages = const [],
    required this.onImagesChanged,
    required this.onImagesArchived,
    this.maxImages = 5,
    this.maxSizeInMB = 10,
    this.allowMultiple = true,
    this.showUrlInput = true,
  });

  @override
  State<ImageUploadWidget> createState() => _ImageUploadWidgetState();
}

class _ImageUploadWidgetState extends State<ImageUploadWidget> {
  late List<String> _images;
  final TextEditingController _urlController = TextEditingController();
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _images = List.from(widget.initialImages);
  }

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    if (_images.length >= widget.maxImages) {
      _showError('Maximum ${widget.maxImages} images allowed');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      if (PlatformHelper.isDesktop) {
        await _pickImageDesktop();
      } else {
        await _pickImageMobile();
      }
    } catch (e) {
      _showError('Error picking image: $e');
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _pickImageDesktop() async {
    final typeGroup = XTypeGroup(
      label: 'Images',
      extensions: ['jpg', 'jpeg', 'png', 'gif', 'webp'],
    );

    final files = await openFiles(
      acceptedTypeGroups: [typeGroup],
      initialDirectory: kIsWeb ? null : '/Pictures',
    );

    if (files.isEmpty) return;

    for (final file in files) {
      if (_images.length >= widget.maxImages) break;

      // Check file size
      final bytes = await file.readAsBytes();
      final sizeInMB = bytes.length / (1024 * 1024);

      if (sizeInMB > widget.maxSizeInMB) {
        _showError('File ${file.name} exceeds ${widget.maxSizeInMB}MB limit');
        continue;
      }

      // For desktop, we need to convert the file to a base64 string or upload it to Supabase
      // This is a placeholder - you'll need to implement the actual upload logic
      // For now, we'll just add the file path to the list
      setState(() {
        _images.add(file.path);
      });
    }

    _notifyImagesChanged();
  }

  Future<void> _pickImageMobile() async {
    final picker = ImagePicker();
    final pickedFiles = widget.allowMultiple
        ? await picker.pickMultiImage()
        : [
            await picker.pickImage(source: ImageSource.gallery),
          ].where((x) => x != null).cast<XFile>().toList();

    if (pickedFiles.isEmpty) return;

    for (final pickedFile in pickedFiles) {
      if (_images.length >= widget.maxImages) break;

      // Check file size
      final bytes = await pickedFile.readAsBytes();
      final sizeInMB = bytes.length / (1024 * 1024);

      if (sizeInMB > widget.maxSizeInMB) {
        _showError(
          'File ${pickedFile.name} exceeds ${widget.maxSizeInMB}MB limit',
        );
        continue;
      }

      // For mobile, we need to convert the file to a base64 string or upload it to Supabase
      // This is a placeholder - you'll need to implement the actual upload logic
      // For now, we'll just add the file path to the list
      setState(() {
        _images.add(pickedFile.path);
      });
    }

    _notifyImagesChanged();
  }

  Future<void> _addImageFromUrl() async {
    final url = _urlController.text.trim();
    if (url.isEmpty) {
      _showError('Please enter a URL');
      return;
    }

    if (_images.length >= widget.maxImages) {
      _showError('Maximum ${widget.maxImages} images allowed');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      // Validate URL
      final uri = Uri.parse(url);
      if (!uri.isAbsolute) {
        _showError('Invalid URL');
        return;
      }

      // Add URL to images list
      setState(() {
        _images.add(url);
        _urlController.clear();
      });

      _notifyImagesChanged();
    } catch (e) {
      _showError('Error adding image: $e');
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  void _removeImage(int index) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.black.withValues(alpha: 230),
        title: const Text(
          'Remove Image',
          style: TextStyle(color: Colors.white),
        ),
        content: const Text(
          'What would you like to do with this image?',
          style: TextStyle(color: Colors.white),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              // Archive the image
              final archivedImage = _images[index];
              setState(() {
                _images.removeAt(index);
              });
              widget.onImagesArchived([archivedImage]);
              _notifyImagesChanged();
            },
            child: const Text('Archive Image'),
          ),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: AppConstants.errorColor,
            ),
            onPressed: () {
              Navigator.pop(context);
              // Delete the image
              setState(() {
                _images.removeAt(index);
              });
              _notifyImagesChanged();
            },
            child: const Text('Delete Image'),
          ),
        ],
      ),
    );
  }

  void _notifyImagesChanged() {
    widget.onImagesChanged(_images);
  }

  void _showError(String message) {
    setState(() {
      _errorMessage = message;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: AppConstants.errorColor,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Image grid
        if (_images.isNotEmpty) ...[
          SizedBox(
            height: 120,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: _images.length,
              itemBuilder: (context, index) {
                return _buildImageThumbnail(_images[index], index);
              },
            ),
          ),
          const SizedBox(height: 16),
        ],

        // Add image buttons
        Row(
          children: [
            ElevatedButton.icon(
              onPressed: _isLoading ? null : _pickImage,
              icon: const Icon(Icons.photo_library),
              label: const Text('Add Image'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppConstants.accentColor,
              ),
            ),
            const SizedBox(width: 16),
            if (widget.showUrlInput)
              Expanded(
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _urlController,
                        decoration: const InputDecoration(
                          hintText: 'Image URL',
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                        ),
                        style: const TextStyle(color: Colors.white),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.add_link),
                      onPressed: _isLoading ? null : _addImageFromUrl,
                      tooltip: 'Add from URL',
                    ),
                  ],
                ),
              ),
          ],
        ),

        // Error message
        if (_errorMessage != null) ...[
          const SizedBox(height: 8),
          Text(
            _errorMessage!,
            style: TextStyle(color: AppConstants.errorColor, fontSize: 14),
          ),
        ],

        // Loading indicator
        if (_isLoading) ...[
          const SizedBox(height: 16),
          const Center(child: CircularProgressIndicator()),
        ],
      ],
    );
  }

  Widget _buildImageThumbnail(String image, int index) {
    final bool isNetworkImage =
        image.startsWith('http') && !image.startsWith('blob:');
    final bool isBlobUrl = image.startsWith('blob:');

    return Container(
      width: 100,
      height: 100,
      margin: const EdgeInsets.only(right: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: Colors.white.withValues(alpha: 51), // ~0.2 opacity
          width: 1,
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(7),
            child: isBlobUrl
                ? const Center(
                    child: Icon(Icons.broken_image, color: Colors.white),
                  )
                : isNetworkImage
                ? Image.network(
                    image,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) {
                      return const Center(
                        child: Icon(Icons.broken_image, color: Colors.white),
                      );
                    },
                  )
                : Image.file(
                    File(image),
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) {
                      return const Center(
                        child: Icon(Icons.broken_image, color: Colors.white),
                      );
                    },
                  ),
          ),
          Positioned(
            top: 4,
            right: 4,
            child: GestureDetector(
              onTap: () => _removeImage(index),
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 153), // ~0.6 opacity
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.close, color: Colors.white, size: 16),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

import 'dart:io' as io;
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:file_selector/file_selector.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as path;
import '../utils/platform_helper.dart';
import '../utils/logger.dart';

/// A service that provides cross-platform file picking functionality.
/// Works on mobile (Android/iOS) and desktop (Windows/macOS/Linux) platforms.
class FilePickerService {
  /// Logger instance
  static final Logger _logger = Logger.getLogger('FilePickerService');

  /// Maximum file size in bytes (10MB for images)
  static const int maxFileSizeBytes = 10 * 1024 * 1024;
  
  /// Maximum file size for documents (50MB)
  static const int maxDocumentSizeBytes = 50 * 1024 * 1024;

  /// Supported image file extensions
  static const List<String> supportedImageExtensions = [
    'jpg',
    'jpeg',
    'png',
    'gif',
    'webp',
  ];

  /// Picks an image from the gallery or file system.
  /// Returns a [File] object on mobile platforms or an [XFile] on desktop/web.
  /// Returns null if the user cancels the operation.
  static Future<dynamic> pickImage({
    int maxWidth = 1200,
    int maxHeight = 1200,
    int imageQuality = 85,
  }) async {
    if (kIsWeb) {
      // Use image_picker for web
      final ImagePicker picker = ImagePicker();
      final XFile? image = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: maxWidth.toDouble(),
        maxHeight: maxHeight.toDouble(),
        imageQuality: imageQuality,
      );

      if (image != null) {
        // For web, we can't reliably check file size before download
        // We'll handle size validation during processing
        return image;
      }
    } else {
      // For non-web platforms
      try {
        if (PlatformHelper.isMobile) {
          // Use image_picker for mobile platforms
          final ImagePicker picker = ImagePicker();
          final XFile? image = await picker.pickImage(
            source: ImageSource.gallery,
            maxWidth: maxWidth.toDouble(),
            maxHeight: maxHeight.toDouble(),
            imageQuality: imageQuality,
          );

          if (image != null) {
            final file = io.File(image.path);
            // Validate file size
            if (await _validateFileSize(file)) {
              return file;
            } else {
              _logger.w(
                'File exceeds maximum size limit of ${maxFileSizeBytes / (1024 * 1024)}MB',
              );
              return null;
            }
          }
        } else if (PlatformHelper.isDesktop) {
          // Use file_selector for desktop platforms
          final XTypeGroup typeGroup = XTypeGroup(
            label: 'Images',
            extensions: ['jpg', 'jpeg', 'png', 'gif', 'webp'],
          );

          final XFile? file = await openFile(acceptedTypeGroups: [typeGroup]);

          if (file != null) {
            // Validate file size
            if (await _validateFileSize(file)) {
              return file;
            } else {
              _logger.w(
                'File exceeds maximum size limit of ${maxFileSizeBytes / (1024 * 1024)}MB',
              );
              return null;
            }
          }
        }
      } catch (e) {
        _logger.e('Error picking image: $e');
        // Fall back to file_selector for all platforms if Platform detection fails
        try {
          final XTypeGroup typeGroup = XTypeGroup(
            label: 'Images',
            extensions: supportedImageExtensions,
          );

          final XFile? file = await openFile(acceptedTypeGroups: [typeGroup]);

          if (file != null) {
            // Validate file size
            if (await _validateFileSize(file)) {
              return file;
            } else {
              _logger.w(
                'File exceeds maximum size limit of ${maxFileSizeBytes / (1024 * 1024)}MB',
              );
              return null;
            }
          }
        } catch (e) {
          _logger.e('Error using file_selector: $e');
        }
      }
    }

    return null;
  }

  /// Converts an XFile to a File (for desktop platforms)
  static Future<dynamic> xFileToFile(XFile xFile) async {
    if (kIsWeb) {
      return xFile; // On web, just return the XFile
    } else {
      try {
        final file = io.File(xFile.path);
        return file;
      } catch (e) {
        debugPrint('Error converting XFile to File: $e');
        return xFile; // Fall back to returning the XFile
      }
    }
  }

  /// Gets the path from either a File or XFile
  static String getFilePath(dynamic file) {
    if (kIsWeb) {
      // On web, we can only use XFile
      if (file is XFile) {
        return file.path;
      }
    } else {
      // On non-web platforms
      if (file is io.File) {
        return file.path;
      } else if (file is XFile) {
        return file.path;
      }
    }
    throw ArgumentError('File must be either File or XFile');
  }

  /// Validates that a file is within the size limit
  static Future<bool> _validateFileSize(dynamic file) async {
    try {
      if (kIsWeb) {
        // On web, we can't reliably check file size before download
        // We'll assume it's valid and handle size issues during processing
        return true;
      } else {
        if (file is io.File) {
          return await file.length() <= maxFileSizeBytes;
        } else if (file is XFile) {
          final fileBytes = await file.readAsBytes();
          return fileBytes.length <= maxFileSizeBytes;
        }
      }
      return false;
    } catch (e) {
      _logger.e('Error validating file size: $e');
      return false;
    }
  }

  /// Downloads an image from a URL
  /// Returns a File or XFile depending on the platform
  static Future<dynamic> downloadImageFromUrl(String url) async {
    try {
      _logger.i('Downloading image from URL: $url');

      // Validate URL format
      final uri = Uri.parse(url);
      if (!uri.isAbsolute) {
        _logger.e('Invalid URL format: $url');
        return null;
      }

      // Get the file extension from the URL
      final extension = path.extension(url).toLowerCase().replaceAll('.', '');
      if (!supportedImageExtensions.contains(extension)) {
        _logger.w('Unsupported file extension: $extension');
        // We'll still try to download it, but log a warning
      }

      // Download the file
      final response = await http.get(uri);

      if (response.statusCode != 200) {
        _logger.e(
          'Failed to download image. Status code: ${response.statusCode}',
        );
        return null;
      }

      // Check file size
      if (response.bodyBytes.length > maxFileSizeBytes) {
        _logger.w('Downloaded file exceeds maximum size limit');
        return null;
      }

      // Create a temporary file
      if (kIsWeb) {
        // On web, we can only use XFile
        final fileName = path.basename(url);
        return XFile.fromData(
          response.bodyBytes,
          name: fileName,
          mimeType: 'image/${extension == 'jpg' ? 'jpeg' : extension}',
        );
      } else {
        // On non-web platforms, create a temporary file
        final tempDir = await io.Directory.systemTemp.createTemp(
          'downloaded_images',
        );
        final fileName = path.basename(url);
        final file = io.File('${tempDir.path}/$fileName');
        await file.writeAsBytes(response.bodyBytes);
        return file;
      }
    } catch (e) {
      _logger.e('Error downloading image from URL: $e');
      return null;
    }
  }

  /// Picks a document file from the file system.
  /// Returns an XFile on all platforms.
  /// Returns null if the user cancels the operation.
  static Future<XFile?> pickDocument() async {
    try {
      // Define accepted file types for better UX (images, PDFs, Word docs)
      final imageTypeGroup = XTypeGroup(
        label: 'Images',
        extensions: ['jpg', 'jpeg', 'png', 'gif', 'webp'],
      );
      final pdfTypeGroup = XTypeGroup(
        label: 'PDFs',
        extensions: ['pdf'],
      );
      final wordTypeGroup = XTypeGroup(
        label: 'Word Documents',
        extensions: ['doc', 'docx'],
      );
      
      XFile? file;
      if (kIsWeb) {
        // On web, use file_selector with type groups
        file = await openFile(
          acceptedTypeGroups: [imageTypeGroup, pdfTypeGroup, wordTypeGroup],
        );
      } else {
        // For desktop and mobile, use file_selector with type groups
        file = await openFile(
          acceptedTypeGroups: [imageTypeGroup, pdfTypeGroup, wordTypeGroup],
        );
      }
      
      if (file != null) {
        // Validate file size
        if (kIsWeb) {
          final bytes = await file.readAsBytes();
          if (bytes.length > maxDocumentSizeBytes) {
            _logger.w(
              'File exceeds maximum size limit of ${maxDocumentSizeBytes / (1024 * 1024)}MB',
            );
            return null;
          }
        } else {
          if (!await _validateDocumentSize(file)) {
            _logger.w(
              'File exceeds maximum size limit of ${maxDocumentSizeBytes / (1024 * 1024)}MB',
            );
            return null;
          }
        }
        return file;
      }
    } catch (e) {
      _logger.e('Error picking document: $e');
      rethrow; // Re-throw to allow caller to handle the error
    }
    return null;
  }

  /// Validates that a document file is within the size limit
  static Future<bool> _validateDocumentSize(dynamic file) async {
    try {
      if (kIsWeb) {
        // On web, we can't reliably check file size before download
        // We'll assume it's valid and handle size issues during processing
        return true;
      } else {
        if (file is io.File) {
          return await file.length() <= maxDocumentSizeBytes;
        } else if (file is XFile) {
          final fileBytes = await file.readAsBytes();
          return fileBytes.length <= maxDocumentSizeBytes;
        }
      }
      return false;
    } catch (e) {
      _logger.e('Error validating document size: $e');
      return false;
    }
  }
}

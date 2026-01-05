import 'dart:io' as io;
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:file_selector/file_selector.dart';
import 'package:path/path.dart' as path;
import 'package:uuid/uuid.dart';
import '../utils/logger.dart';

/// Service for uploading profile pictures to Supabase Storage
class ProfilePictureUploadService {
  static final Logger _logger = Logger.getLogger('ProfilePictureUploadService');
  static const String _bucketName = 'user_profile_pictures';
  static const int _maxFileSizeBytes = 5 * 1024 * 1024; // 5MB (bucket limit)

  /// Upload a profile picture to Supabase Storage
  /// Returns the public URL of the uploaded picture
  /// Throws an exception if upload fails
  static Future<String> uploadProfilePicture(
    dynamic file,
    String userId, {
    String? oldStoragePath,
  }) async {
    try {
      final supabase = Supabase.instance.client;

      // Get file bytes and metadata
      Uint8List fileBytes;
      String? mimeType;

      if (file is io.File) {
        fileBytes = await file.readAsBytes();
        final ext = path.extension(file.path).toLowerCase();
        mimeType = _getMimeTypeFromExtension(ext);
      } else if (file is XFile) {
        fileBytes = await file.readAsBytes();
        mimeType = file.mimeType;
      } else {
        throw Exception('Unsupported file type');
      }

      // Validate file size
      if (fileBytes.length > _maxFileSizeBytes) {
        throw Exception(
          'File size exceeds ${_maxFileSizeBytes / (1024 * 1024)}MB limit. Please choose a smaller image.',
        );
      }

      // Validate MIME type
      if (mimeType == null || !_isValidImageType(mimeType)) {
        throw Exception(
          'Invalid image type. Please use JPEG, PNG, or WebP format.',
        );
      }

      // Generate unique file name: userId_timestamp_uuid.ext
      final fileExtension = _getExtensionFromMimeType(mimeType);
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final uniqueFileName = '${userId}_${timestamp}_${const Uuid().v4()}$fileExtension';
      final storagePath = 'profiles/$uniqueFileName';

      _logger.i(
        'Uploading profile picture for user $userId (${fileBytes.length / 1024}KB) to $storagePath',
      );

      // Delete old profile picture if provided
      if (oldStoragePath != null && oldStoragePath.isNotEmpty) {
        try {
          await deleteProfilePicture(oldStoragePath);
          _logger.i('Deleted old profile picture: $oldStoragePath');
        } catch (e) {
          _logger.w('Failed to delete old profile picture: $e');
          // Continue with upload even if deletion fails
        }
      }

      // Upload to Supabase Storage
      final response = await supabase.storage
          .from(_bucketName)
          .uploadBinary(
            storagePath,
            fileBytes,
            fileOptions: FileOptions(
              contentType: mimeType,
              upsert: false,
            ),
          );

      if (response.isEmpty) {
        throw Exception('Failed to upload profile picture: empty response');
      }

      // Get public URL
      final publicUrl = supabase.storage
          .from(_bucketName)
          .getPublicUrl(storagePath);

      _logger.i('Profile picture uploaded successfully: $publicUrl');

      return publicUrl;
    } catch (e) {
      _logger.e('Error uploading profile picture: $e');
      rethrow;
    }
  }

  /// Delete a profile picture from Supabase Storage
  static Future<void> deleteProfilePicture(String storagePath) async {
    try {
      final supabase = Supabase.instance.client;

      // Extract storage path from URL if a full URL is provided
      String pathToDelete = storagePath;
      if (storagePath.contains('/storage/v1/object/public/')) {
        // Extract path from public URL
        final parts = storagePath.split('/storage/v1/object/public/');
        if (parts.length > 1) {
          final pathParts = parts[1].split('/');
          if (pathParts.length > 2) {
            pathToDelete = pathParts.sublist(2).join('/');
          }
        }
      } else if (storagePath.startsWith('profiles/')) {
        // Already a storage path
        pathToDelete = storagePath;
      } else {
        // Try to extract from any URL format
        final uri = Uri.tryParse(storagePath);
        if (uri != null && uri.pathSegments.isNotEmpty) {
          final segments = uri.pathSegments;
          final bucketIndex = segments.indexOf(_bucketName);
          if (bucketIndex >= 0 && bucketIndex < segments.length - 1) {
            pathToDelete = segments.sublist(bucketIndex + 1).join('/');
          }
        }
      }

      await supabase.storage.from(_bucketName).remove([pathToDelete]);
      _logger.i('Profile picture deleted: $pathToDelete');
    } catch (e) {
      _logger.e('Error deleting profile picture: $e');
      rethrow;
    }
  }

  /// Extract storage path from a public URL
  static String? extractStoragePathFromUrl(String publicUrl) {
    try {
      if (publicUrl.contains('/storage/v1/object/public/')) {
        final parts = publicUrl.split('/storage/v1/object/public/');
        if (parts.length > 1) {
          final pathParts = parts[1].split('/');
          if (pathParts.length > 2) {
            return pathParts.sublist(2).join('/');
          }
        }
      }
      return null;
    } catch (e) {
      _logger.e('Error extracting storage path from URL: $e');
      return null;
    }
  }

  /// Get MIME type from file extension
  static String? _getMimeTypeFromExtension(String extension) {
    final ext = extension.toLowerCase().replaceAll('.', '');
    final mimeTypes = {
      'jpg': 'image/jpeg',
      'jpeg': 'image/jpeg',
      'png': 'image/png',
      'webp': 'image/webp',
    };
    return mimeTypes[ext];
  }

  /// Get file extension from MIME type
  static String _getExtensionFromMimeType(String mimeType) {
    final mimeToExt = {
      'image/jpeg': '.jpg',
      'image/jpg': '.jpg',
      'image/png': '.png',
      'image/webp': '.webp',
    };
    return mimeToExt[mimeType] ?? '.jpg';
  }

  /// Check if MIME type is valid for profile pictures
  static bool _isValidImageType(String mimeType) {
    const validTypes = [
      'image/jpeg',
      'image/jpg',
      'image/png',
      'image/webp',
    ];
    return validTypes.contains(mimeType.toLowerCase());
  }
}


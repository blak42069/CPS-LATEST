import 'dart:io' as io;
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:file_selector/file_selector.dart';
import 'package:path/path.dart' as path;
import 'package:uuid/uuid.dart';
import '../utils/logger.dart';
import 'file_picker_service.dart';

/// Service for uploading documents to Supabase Storage for chat messages
class DocumentUploadService {
  static final Logger _logger = Logger.getLogger('DocumentUploadService');
  static const String _bucketName = 'chat_documents';
  static const int _expirationHours = 24;

  /// Upload a document file to Supabase Storage
  /// Returns the public URL of the uploaded document
  /// Throws an exception if upload fails
  static Future<DocumentUploadResult> uploadDocument(
    dynamic file, {
    String? fileName,
  }) async {
    try {
      final supabase = Supabase.instance.client;

      // Get file bytes and metadata
      Uint8List fileBytes;
      String originalFileName;
      int fileSize;
      String? mimeType;

      if (file is io.File) {
        fileBytes = await file.readAsBytes();
        originalFileName = path.basename(file.path);
        fileSize = await file.length();
        // Try to determine MIME type from extension
        final ext = path.extension(file.path).toLowerCase();
        mimeType = _getMimeTypeFromExtension(ext);
      } else if (file is XFile) {
        fileBytes = await file.readAsBytes();
        originalFileName = file.name;
        fileSize = fileBytes.length;
        mimeType = file.mimeType;
      } else {
        throw Exception('Unsupported file type');
      }

      // Validate file size
      if (fileSize > FilePickerService.maxDocumentSizeBytes) {
        throw Exception(
          'File size exceeds ${FilePickerService.maxDocumentSizeBytes / (1024 * 1024)}MB limit',
        );
      }

      // Generate unique file name
      final fileExtension = path.extension(originalFileName);
      final uniqueFileName = '${const Uuid().v4()}$fileExtension';
      final storagePath = 'documents/$uniqueFileName';

      _logger.i('Uploading document: $originalFileName (${fileSize / 1024}KB) to $storagePath');

      // Upload to Supabase Storage
      final response = await supabase.storage
          .from(_bucketName)
          .uploadBinary(
            storagePath,
            fileBytes,
            fileOptions: FileOptions(
              contentType: mimeType ?? 'application/octet-stream',
              upsert: false,
            ),
          );

      if (response.isEmpty) {
        throw Exception('Failed to upload document: empty response');
      }

      // Get public URL
      final publicUrl = supabase.storage
          .from(_bucketName)
          .getPublicUrl(storagePath);

      // Calculate expiration time (48 hours from now)
      final expiresAt = DateTime.now().add(Duration(hours: _expirationHours));

      _logger.i('Document uploaded successfully: $publicUrl');

      return DocumentUploadResult(
        url: publicUrl,
        fileName: fileName ?? originalFileName,
        fileSize: fileSize,
        mimeType: mimeType ?? 'application/octet-stream',
        expiresAt: expiresAt,
        storagePath: storagePath,
      );
    } catch (e) {
      _logger.e('Error uploading document: $e');
      rethrow;
    }
  }

  /// Delete a document from Supabase Storage
  static Future<void> deleteDocument(String storagePath) async {
    try {
      final supabase = Supabase.instance.client;
      await supabase.storage.from(_bucketName).remove([storagePath]);
      _logger.i('Document deleted: $storagePath');
    } catch (e) {
      _logger.e('Error deleting document: $e');
      rethrow;
    }
  }

  /// Get MIME type from file extension
  static String? _getMimeTypeFromExtension(String extension) {
    final ext = extension.toLowerCase().replaceAll('.', '');
    final mimeTypes = {
      'pdf': 'application/pdf',
      'doc': 'application/msword',
      'docx': 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
      'xls': 'application/vnd.ms-excel',
      'xlsx': 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      'ppt': 'application/vnd.ms-powerpoint',
      'pptx': 'application/vnd.openxmlformats-officedocument.presentationml.presentation',
      'txt': 'text/plain',
      'rtf': 'application/rtf',
      'zip': 'application/zip',
      'rar': 'application/x-rar-compressed',
      '7z': 'application/x-7z-compressed',
      'jpg': 'image/jpeg',
      'jpeg': 'image/jpeg',
      'png': 'image/png',
      'gif': 'image/gif',
      'webp': 'image/webp',
    };
    return mimeTypes[ext];
  }
}

/// Result of document upload
class DocumentUploadResult {
  final String url;
  final String fileName;
  final int fileSize;
  final String mimeType;
  final DateTime expiresAt;
  final String storagePath;

  DocumentUploadResult({
    required this.url,
    required this.fileName,
    required this.fileSize,
    required this.mimeType,
    required this.expiresAt,
    required this.storagePath,
  });
}


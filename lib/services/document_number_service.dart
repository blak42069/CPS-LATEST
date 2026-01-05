import '../utils/supabase_config.dart';
import '../utils/error_handler.dart';
import '../utils/helpers.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'connectivity_service.dart';
import 'offline_document_number_service.dart';

/// Service for generating sequential document numbers
/// Format: QT#0001-(dd-mm-yy)_CC_T[hh]:[mm]:[ss] or INV#0001-(dd-mm-yy)_CC_T[hh]:[mm]:[ss]
class DocumentNumberService {
  static final DocumentNumberService _instance =
      DocumentNumberService._internal();
  factory DocumentNumberService() => _instance;
  DocumentNumberService._internal();

  late final SupabaseClient _supabase;

  /// Initialize the Supabase client
  void _initializeClient() {
    _supabase = Supabase.instance.client;
  }

  /// Generate a new document number for a quote
  /// Format: QT#0001-(dd-mm-yy)_CC0123_T[hh]:[mm]:[ss]
  ///
  /// Parameters:
  /// - clientCode: The client code (e.g., "CC0123")
  ///
  /// Returns: A formatted document number
  Future<String> generateQuoteNumber(String clientCode) async {
    // Check connectivity and use offline service if needed
    final connectivityService = ConnectivityService();
    await connectivityService.initialize();
    
    if (!connectivityService.isOnline) {
      final offlineService = OfflineDocumentNumberService();
      return await offlineService.generateQuoteNumber(clientCode);
    }
    
    return await _generateDocNumber('quote', 'QT', clientCode);
  }

  /// Generate a new document number for an invoice
  /// Format: INV#0001-(dd-mm-yy)_CC0123_T[hh]:[mm]:[ss]
  ///
  /// Parameters:
  /// - clientCode: The client code (e.g., "CC0123")
  ///
  /// Returns: A formatted document number
  Future<String> generateInvoiceNumber(String clientCode) async {
    // Check connectivity and use offline service if needed
    final connectivityService = ConnectivityService();
    await connectivityService.initialize();
    
    if (!connectivityService.isOnline) {
      final offlineService = OfflineDocumentNumberService();
      return await offlineService.generateInvoiceNumber(clientCode);
    }
    
    return await _generateDocNumber('invoice', 'INV#', clientCode);
  }

  /// Internal method to generate document numbers
  /// Uses PostgreSQL function for thread-safe atomic increment
  Future<String> _generateDocNumber(
    String documentType,
    String prefix,
    String clientCode,
  ) async {
    return await ErrorHandler.handleAsync(() async {
      _initializeClient();

      // Call the PostgreSQL function to get the next number atomically
      final response = await _supabase.rpc<dynamic>(
        SupabaseConfig.getNextDocNumberFunction,
        params: {'doc_type': documentType},
      );

      final sequentialNumber = response as int;

      // Format the date as dd-mm-yy
      final now = DateTime.now();
      final dateStr = Helpers.formatDateShort(now);
      final timeStr = Helpers.formatTimeForDocNumber(now);

      // Format the sequential number with leading zeros (4 digits)
      final formattedNumber = sequentialNumber.toString().padLeft(4, '0');

      // Build the final document number
      // Format: PREFIX#0001-(dd-mm-yy)_CC_T[hh]:[mm]:[ss]
      // Note: For invoices, prefix is 'INV#' which already includes the #
      // For quotes, prefix is 'QT' so we need to add the #
      final docNumber = prefix.contains('#')
          ? '$prefix$formattedNumber-($dateStr)_$clientCode$timeStr'
          : '$prefix#$formattedNumber-($dateStr)_$clientCode$timeStr';

      return docNumber;
    }, context: 'Generating $documentType document number');
  }

  /// Extract the sequential number from a document number
  /// Example: "QT#0001-(03-11-24)_CC0123" -> 1
  int extractSequentialNumber(String docNumber) {
    try {
      // Extract the number between prefix and first dash
      final parts = docNumber.split('#');
      if (parts.length < 2) return 0;

      final numberPart = parts[1].split('-')[0];
      return int.tryParse(numberPart) ?? 0;
    } catch (e) {
      return 0;
    }
  }

  /// Extract the client code from a document number
  /// Example: "QT#0001-(03-11-24)_CC0123" -> "CC0123"
  /// Example: "QT#0001-(03-11-24)_CC0123_T10:30:45" -> "CC0123"
  String extractClientCode(String docNumber) {
    try {
      // Extract the part after the first underscore and before the timestamp (if present)
      // Format: PREFIX#NUMBER-(DATE)_CLIENTCODE_T[hh]:[mm]:[ss]
      final parts = docNumber.split('_');
      if (parts.length < 2) return '';

      // The client code is the second part (index 1), before any timestamp
      // If there's a timestamp, it will be in parts[2] and will start with 'T'
      final clientCode = parts[1];

      // Verify it's a client code (starts with 'CC' and is followed by digits)
      if (clientCode.startsWith('CC') && clientCode.length >= 4) {
        return clientCode;
      }

      return '';
    } catch (e) {
      return '';
    }
  }

  /// Extract the date from a document number
  /// Example: "QT#0001-(03-11-24)_CC0123" -> "03-11-24"
  String extractDate(String docNumber) {
    try {
      // Extract the date between parentheses
      final startIndex = docNumber.indexOf('(');
      final endIndex = docNumber.indexOf(')');

      if (startIndex == -1 || endIndex == -1) return '';

      return docNumber.substring(startIndex + 1, endIndex);
    } catch (e) {
      return '';
    }
  }

  /// Check if a document number is a quote
  bool isQuote(String docNumber) {
    return docNumber.startsWith('QT#');
  }

  /// Check if a document number is an invoice
  bool isInvoice(String docNumber) {
    return docNumber.startsWith('INV#');
  }

  /// Reset counters (admin function - use with caution!)
  Future<void> resetCounters() async {
    return await ErrorHandler.handleAsync(() async {
      _initializeClient();

      await _supabase
          .from(SupabaseConfig.documentCountersTable)
          .update({
            'last_number': 0,
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('document_type', 'quote');

      await _supabase
          .from(SupabaseConfig.documentCountersTable)
          .update({
            'last_number': 0,
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('document_type', 'invoice');
    }, context: 'Resetting document counters');
  }

  /// Get current counter value (for debugging/admin purposes)
  Future<int> getCurrentCounter(String documentType) async {
    return await ErrorHandler.handleAsync(() async {
      _initializeClient();

      final response = await _supabase
          .from(SupabaseConfig.documentCountersTable)
          .select()
          .eq('document_type', documentType);

      if (response.isEmpty) {
        return 0;
      }

      return response[0]['last_number'] as int;
    }, context: 'Getting current counter for $documentType');
  }
}

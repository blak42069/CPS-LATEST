import 'package:shared_preferences/shared_preferences.dart';
import '../utils/helpers.dart';
import '../utils/logger.dart';

/// Service for generating document numbers offline
/// Uses local storage to maintain counters when offline
class OfflineDocumentNumberService {
  static final OfflineDocumentNumberService _instance =
      OfflineDocumentNumberService._internal();
  factory OfflineDocumentNumberService() => _instance;
  OfflineDocumentNumberService._internal();

  static final Logger _logger = Logger.getLogger('OfflineDocumentNumberService');
  static const String _quoteCounterKey = 'offline_quote_counter';
  static const String _invoiceCounterKey = 'offline_invoice_counter';

  /// Generate a quote number offline
  Future<String> generateQuoteNumber(String clientCode) async {
    return await _generateDocNumber('quote', 'QT', clientCode);
  }

  /// Generate an invoice number offline
  Future<String> generateInvoiceNumber(String clientCode) async {
    return await _generateDocNumber('invoice', 'INV#', clientCode);
  }

  /// Internal method to generate document numbers offline
  Future<String> _generateDocNumber(
    String documentType,
    String prefix,
    String clientCode,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      
      // Get current counter
      final counterKey = documentType == 'quote'
          ? _quoteCounterKey
          : _invoiceCounterKey;
      
      int counter = prefs.getInt(counterKey) ?? 0;
      counter++;
      await prefs.setInt(counterKey, counter);

      // Format the date as dd-mm-yy
      final now = DateTime.now();
      final dateStr = Helpers.formatDateShort(now);
      final timeStr = Helpers.formatTimeForDocNumber(now);

      // Format the sequential number with leading zeros (4 digits)
      final formattedNumber = counter.toString().padLeft(4, '0');

      // Build the final document number
      final docNumber = prefix.contains('#')
          ? '$prefix$formattedNumber-($dateStr)_$clientCode$timeStr'
          : '$prefix#$formattedNumber-($dateStr)_$clientCode$timeStr';

      _logger.i('Generated offline $documentType number: $docNumber');
      return docNumber;
    } catch (e, stackTrace) {
      _logger.e('Error generating offline document number: $e');
      _logger.e('Stack trace: $stackTrace');
      rethrow;
    }
  }

  /// Reset counters (for testing or when syncing with server)
  Future<void> resetCounters() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_quoteCounterKey);
      await prefs.remove(_invoiceCounterKey);
      _logger.i('Offline document number counters reset');
    } catch (e) {
      _logger.e('Error resetting counters: $e');
    }
  }

  /// Get current counter values
  Future<Map<String, int>> getCounters() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return {
        'quote': prefs.getInt(_quoteCounterKey) ?? 0,
        'invoice': prefs.getInt(_invoiceCounterKey) ?? 0,
      };
    } catch (e) {
      _logger.e('Error getting counters: $e');
      return {'quote': 0, 'invoice': 0};
    }
  }
}


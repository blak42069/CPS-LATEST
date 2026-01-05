import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/document_number_audit_model.dart';
import '../utils/supabase_config.dart';
import '../utils/error_handler.dart';

/// Service for managing document numbers and audit trail
/// Super Admin only - for error corrections
///
/// IMPORTANT: Document Number Format is FIXED
/// - Quote Format: QT#XXXX-(dd-mm-yy)_CCXXXX
/// - Invoice Format: INV#XXXX-(dd-mm-yy)_CCXXXX
///
/// This service ONLY manages the counter (XXXX portion)
/// The format itself cannot be changed per business rules
///
/// Example: QT#0042-(15-11-25)_JO0003
/// - QT# = Quote prefix (fixed)
/// - 0042 = Sequential counter (managed here)
/// - (15-11-25) = Date (auto-generated)
/// - JO0003 = Client code (auto-generated)
class DocumentNumberManagementService {
  static final DocumentNumberManagementService _instance =
      DocumentNumberManagementService._internal();
  factory DocumentNumberManagementService() => _instance;
  DocumentNumberManagementService._internal();

  late final SupabaseClient _supabase;

  /// Initialize the Supabase client
  void _initializeClient() {
    _supabase = Supabase.instance.client;
  }

  /// Get all document counters
  Future<List<DocumentCounter>> getDocumentCounters() async {
    return await ErrorHandler.handleAsync(() async {
      _initializeClient();

      final response = await _supabase
          .from(SupabaseConfig.documentCountersTable)
          .select()
          .order('document_type');

      return (response as List<dynamic>)
          .map((json) => DocumentCounter.fromJson(json as Map<String, dynamic>))
          .toList();
    }, context: 'Getting document counters');
  }

  /// Get a specific document counter
  Future<DocumentCounter?> getDocumentCounter(String documentType) async {
    return await ErrorHandler.handleAsync(() async {
      _initializeClient();

      final response = await _supabase
          .from(SupabaseConfig.documentCountersTable)
          .select()
          .eq('document_type', documentType)
          .maybeSingle();

      if (response == null) return null;

      return DocumentCounter.fromJson(response);
    }, context: 'Getting document counter for $documentType');
  }

  /// Update document counter (Super Admin only)
  /// Creates audit trail entry
  Future<void> updateDocumentCounter({
    required String documentType,
    required int newNumber,
    required String userId,
    required String userName,
    required String reason,
  }) async {
    return await ErrorHandler.handleAsync(() async {
      _initializeClient();

      // Get current counter value
      final currentCounter = await getDocumentCounter(documentType);
      if (currentCounter == null) {
        throw Exception('Document counter not found for $documentType');
      }

      final oldNumber = currentCounter.lastNumber;

      // Validate new number
      if (newNumber < 0) {
        throw Exception('Document number cannot be negative');
      }

      if (newNumber == oldNumber) {
        throw Exception('New number must be different from current number');
      }

      // Update counter
      await _supabase
          .from(SupabaseConfig.documentCountersTable)
          .update({
            'last_number': newNumber,
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('document_type', documentType);

      // Create audit trail entry
      await _createAuditEntry(
        documentType: documentType,
        oldNumber: oldNumber,
        newNumber: newNumber,
        userId: userId,
        userName: userName,
        reason: reason,
      );
    }, context: 'Updating document counter for $documentType');
  }

  /// Create audit trail entry
  Future<void> _createAuditEntry({
    required String documentType,
    required int oldNumber,
    required int newNumber,
    required String userId,
    required String userName,
    required String reason,
  }) async {
    await _supabase.from('document_number_audit').insert({
      'document_type': documentType,
      'old_number': oldNumber,
      'new_number': newNumber,
      'changed_by': userId,
      'changed_by_name': userName,
      'reason': reason,
      'changed_at': DateTime.now().toIso8601String(),
      'metadata': {
        'difference': newNumber - oldNumber,
        'action': newNumber > oldNumber ? 'increment' : 'decrement',
      },
    });
  }

  /// Get audit trail for a specific document type
  Future<List<DocumentNumberAudit>> getAuditTrail({
    String? documentType,
    int limit = 100,
  }) async {
    return await ErrorHandler.handleAsync(() async {
      _initializeClient();

      var query = _supabase.from('document_number_audit').select();

      if (documentType != null) {
        query = query.eq('document_type', documentType);
      }

      final response = await query
          .order('changed_at', ascending: false)
          .limit(limit);

      return (response as List<dynamic>)
          .map(
            (json) =>
                DocumentNumberAudit.fromJson(json as Map<String, dynamic>),
          )
          .toList();
    }, context: 'Getting audit trail');
  }

  /// Get audit trail statistics
  Future<Map<String, dynamic>> getAuditStatistics() async {
    return await ErrorHandler.handleAsync(() async {
      _initializeClient();

      // Get total audit entries
      final totalResponse = await _supabase
          .from('document_number_audit')
          .select('id')
          .count(CountOption.exact);

      final total = totalResponse.count;

      // Get entries by document type
      final quoteResponse = await _supabase
          .from('document_number_audit')
          .select('id')
          .eq('document_type', 'quote')
          .count(CountOption.exact);

      final invoiceResponse = await _supabase
          .from('document_number_audit')
          .select('id')
          .eq('document_type', 'invoice')
          .count(CountOption.exact);

      // Get most recent change
      final recentResponse = await _supabase
          .from('document_number_audit')
          .select()
          .order('changed_at', ascending: false)
          .limit(1)
          .maybeSingle();

      DateTime? lastChange;
      if (recentResponse != null) {
        lastChange = DateTime.parse(recentResponse['changed_at'] as String);
      }

      return {
        'total': total,
        'quote_changes': quoteResponse.count,
        'invoice_changes': invoiceResponse.count,
        'last_change': lastChange,
      };
    }, context: 'Getting audit statistics');
  }

  /// Get total documents created for each type
  Future<Map<String, int>> getDocumentCounts() async {
    return await ErrorHandler.handleAsync(() async {
      _initializeClient();

      // Count quotes
      final quoteResponse = await _supabase
          .from(SupabaseConfig.quotesTable)
          .select('id')
          .count(CountOption.exact);

      // Invoice functionality is not yet implemented
      // The invoices table does not exist in the database schema
      // When invoices are implemented, add invoice count here:
      // final invoiceResponse = await _supabase
      //     .from(SupabaseConfig.invoicesTable)
      //     .select('id')
      //     .count(CountOption.exact);

      return {
        'quote': quoteResponse.count,
        'invoice': 0, // Not implemented - invoices table does not exist
      };
    }, context: 'Getting document counts');
  }

  /// Validate document number change
  /// Returns error message if invalid, null if valid
  String? validateNumberChange({
    required int currentNumber,
    required int newNumber,
    required int totalDocuments,
  }) {
    if (newNumber < 0) {
      return 'Document number cannot be negative';
    }

    if (newNumber == currentNumber) {
      return 'New number must be different from current number';
    }

    // Warning if new number is less than total documents
    // This could cause duplicate document numbers
    if (newNumber < totalDocuments) {
      return 'Warning: New number ($newNumber) is less than total documents created ($totalDocuments). This may cause duplicate document numbers.';
    }

    return null; // Valid
  }

  /// Get suggested next number based on total documents
  int getSuggestedNextNumber(int totalDocuments) {
    // Suggest the next number after total documents
    // This ensures no duplicates
    return totalDocuments;
  }

  /// Reset counter to match total documents (safe reset)
  Future<void> resetCounterToDocumentCount({
    required String documentType,
    required String userId,
    required String userName,
  }) async {
    return await ErrorHandler.handleAsync(() async {
      _initializeClient();

      // Get total documents
      final counts = await getDocumentCounts();
      final totalDocs = counts[documentType] ?? 0;

      // Update counter to match total documents
      await updateDocumentCounter(
        documentType: documentType,
        newNumber: totalDocs,
        userId: userId,
        userName: userName,
        reason: 'Reset to match total documents created',
      );
    }, context: 'Resetting counter to document count');
  }

  /// Check if audit table exists and create if needed
  Future<void> ensureAuditTableExists() async {
    return await ErrorHandler.handleAsync(() async {
      _initializeClient();

      // Try to query the table
      try {
        await _supabase.from('document_number_audit').select('id').limit(1);
      } catch (e) {
        // Table doesn't exist, create it
        await _createAuditTable();
      }
    }, context: 'Ensuring audit table exists');
  }

  /// Create audit table
  Future<void> _createAuditTable() async {
    final sql = '''
      CREATE TABLE IF NOT EXISTS document_number_audit (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        document_type TEXT NOT NULL,
        old_number INTEGER NOT NULL,
        new_number INTEGER NOT NULL,
        changed_by UUID NOT NULL REFERENCES users(id),
        changed_by_name TEXT NOT NULL,
        reason TEXT NOT NULL,
        changed_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
        metadata JSONB
      );

      -- Create index for faster queries
      CREATE INDEX IF NOT EXISTS idx_document_number_audit_type 
        ON document_number_audit(document_type);
      CREATE INDEX IF NOT EXISTS idx_document_number_audit_changed_at 
        ON document_number_audit(changed_at DESC);

      -- Enable RLS
      ALTER TABLE document_number_audit ENABLE ROW LEVEL SECURITY;

      -- Policy: Super Admin can view all
      CREATE POLICY "Super Admin can view all audit entries"
        ON document_number_audit FOR SELECT
        USING (
          EXISTS (
            SELECT 1 FROM users
            WHERE users.id = auth.uid()
            AND users.is_super_admin = true
          )
        );

      -- Policy: Super Admin can insert
      CREATE POLICY "Super Admin can insert audit entries"
        ON document_number_audit FOR INSERT
        WITH CHECK (
          EXISTS (
            SELECT 1 FROM users
            WHERE users.id = auth.uid()
            AND users.is_super_admin = true
          )
        );
    ''';

    await _supabase.rpc<dynamic>('exec_sql', params: {'sql': sql});
  }
}

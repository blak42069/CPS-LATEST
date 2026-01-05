/// Model for tracking document number changes and audit trail
class DocumentNumberAudit {
  final String id;
  final String documentType; // 'quote' or 'invoice'
  final int oldNumber;
  final int newNumber;
  final String changedBy; // User ID
  final String changedByName; // User name for display
  final String reason; // Reason for change
  final DateTime changedAt;
  final Map<String, dynamic>? metadata; // Additional context

  DocumentNumberAudit({
    required this.id,
    required this.documentType,
    required this.oldNumber,
    required this.newNumber,
    required this.changedBy,
    required this.changedByName,
    required this.reason,
    required this.changedAt,
    this.metadata,
  });

  /// Create from Supabase JSON
  factory DocumentNumberAudit.fromJson(Map<String, dynamic> json) {
    return DocumentNumberAudit(
      id: json['id'] as String,
      documentType: json['document_type'] as String,
      oldNumber: json['old_number'] as int,
      newNumber: json['new_number'] as int,
      changedBy: json['changed_by'] as String,
      changedByName: json['changed_by_name'] as String,
      reason: json['reason'] as String,
      changedAt: DateTime.parse(json['changed_at'] as String),
      metadata: json['metadata'] as Map<String, dynamic>?,
    );
  }

  /// Convert to Supabase JSON
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'document_type': documentType,
      'old_number': oldNumber,
      'new_number': newNumber,
      'changed_by': changedBy,
      'changed_by_name': changedByName,
      'reason': reason,
      'changed_at': changedAt.toIso8601String(),
      'metadata': metadata,
    };
  }

  /// Create a copy with updated fields
  DocumentNumberAudit copyWith({
    String? id,
    String? documentType,
    int? oldNumber,
    int? newNumber,
    String? changedBy,
    String? changedByName,
    String? reason,
    DateTime? changedAt,
    Map<String, dynamic>? metadata,
  }) {
    return DocumentNumberAudit(
      id: id ?? this.id,
      documentType: documentType ?? this.documentType,
      oldNumber: oldNumber ?? this.oldNumber,
      newNumber: newNumber ?? this.newNumber,
      changedBy: changedBy ?? this.changedBy,
      changedByName: changedByName ?? this.changedByName,
      reason: reason ?? this.reason,
      changedAt: changedAt ?? this.changedAt,
      metadata: metadata ?? this.metadata,
    );
  }

  /// Get display text for document type
  String get documentTypeDisplay {
    switch (documentType) {
      case 'quote':
        return 'Quote';
      case 'invoice':
        return 'Invoice';
      default:
        return documentType;
    }
  }

  /// Get change description
  String get changeDescription {
    return '$documentTypeDisplay counter changed from $oldNumber to $newNumber';
  }
}

/// Model for document counter information
class DocumentCounter {
  final String documentType;
  final int lastNumber;
  final DateTime updatedAt;
  final int totalDocuments; // Total documents created with this type

  DocumentCounter({
    required this.documentType,
    required this.lastNumber,
    required this.updatedAt,
    this.totalDocuments = 0,
  });

  /// Create from Supabase JSON
  factory DocumentCounter.fromJson(Map<String, dynamic> json) {
    return DocumentCounter(
      documentType: json['document_type'] as String,
      lastNumber: json['last_number'] as int,
      updatedAt: DateTime.parse(json['updated_at'] as String),
      totalDocuments: json['total_documents'] as int? ?? 0,
    );
  }

  /// Convert to Supabase JSON
  Map<String, dynamic> toJson() {
    return {
      'document_type': documentType,
      'last_number': lastNumber,
      'updated_at': updatedAt.toIso8601String(),
      'total_documents': totalDocuments,
    };
  }

  /// Get display text for document type
  String get documentTypeDisplay {
    switch (documentType) {
      case 'quote':
        return 'Quote';
      case 'invoice':
        return 'Invoice';
      default:
        return documentType;
    }
  }

  /// Get prefix for document type
  String get prefix {
    switch (documentType) {
      case 'quote':
        return 'QT';
      case 'invoice':
        return 'INV';
      default:
        return documentType.toUpperCase();
    }
  }

  /// Get next number that will be generated
  int get nextNumber => lastNumber + 1;

  /// Create a copy with updated fields
  DocumentCounter copyWith({
    String? documentType,
    int? lastNumber,
    DateTime? updatedAt,
    int? totalDocuments,
  }) {
    return DocumentCounter(
      documentType: documentType ?? this.documentType,
      lastNumber: lastNumber ?? this.lastNumber,
      updatedAt: updatedAt ?? this.updatedAt,
      totalDocuments: totalDocuments ?? this.totalDocuments,
    );
  }
}

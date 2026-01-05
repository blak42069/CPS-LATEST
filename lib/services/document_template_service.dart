import 'package:uuid/uuid.dart';
import '../models/document_template_model.dart';
import '../utils/error_handler.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Service for managing document templates
/// Note: Document numbering remains unchanged - this only manages template appearance/content
class DocumentTemplateService {
  static final DocumentTemplateService _instance =
      DocumentTemplateService._internal();
  factory DocumentTemplateService() => _instance;
  DocumentTemplateService._internal();

  late final SupabaseClient _supabase;

  void _initializeClient() {
    _supabase = Supabase.instance.client;
  }

  /// Get all document templates
  Future<List<DocumentTemplateModel>> getAllTemplates({
    String? templateType,
  }) async {
    return await ErrorHandler.handleAsync(() async {
      _initializeClient();

      var queryBuilder = _supabase.from('document_templates').select();

      if (templateType != null) {
        queryBuilder = queryBuilder.eq('template_type', templateType);
      }

      final response = await queryBuilder.order('created_at', ascending: false);
      return (response as List<dynamic>)
          .map(
            (json) =>
                DocumentTemplateModel.fromJson(json as Map<String, dynamic>),
          )
          .toList();
    }, context: 'DocumentTemplateService.getAllTemplates');
  }

  /// Get active templates only
  Future<List<DocumentTemplateModel>> getActiveTemplates({
    String? templateType,
  }) async {
    return await ErrorHandler.handleAsync(() async {
      _initializeClient();

      var queryBuilder = _supabase
          .from('document_templates')
          .select()
          .eq('is_active', true);

      if (templateType != null) {
        queryBuilder = queryBuilder.eq('template_type', templateType);
      }

      final response = await queryBuilder.order('created_at', ascending: false);
      return (response as List<dynamic>)
          .map(
            (json) =>
                DocumentTemplateModel.fromJson(json as Map<String, dynamic>),
          )
          .toList();
    }, context: 'DocumentTemplateService.getActiveTemplates');
  }

  /// Get template by ID
  Future<DocumentTemplateModel?> getTemplateById(String id) async {
    return await ErrorHandler.handleAsync(() async {
      _initializeClient();

      final response = await _supabase
          .from('document_templates')
          .select()
          .eq('id', id)
          .single();

      return DocumentTemplateModel.fromJson(response);
    }, context: 'DocumentTemplateService.getTemplateById');
  }

  /// Create new template
  Future<DocumentTemplateModel> createTemplate(
    DocumentTemplateModel template,
  ) async {
    return await ErrorHandler.handleAsync(() async {
      _initializeClient();

      final response = await _supabase
          .from('document_templates')
          .insert(template.toJson())
          .select()
          .single();

      return DocumentTemplateModel.fromJson(response);
    }, context: 'DocumentTemplateService.createTemplate');
  }

  /// Update template
  Future<DocumentTemplateModel> updateTemplate(
    DocumentTemplateModel template,
  ) async {
    return await ErrorHandler.handleAsync(() async {
      _initializeClient();

      // System templates cannot be modified
      if (template.isSystemTemplate) {
        throw Exception('System templates cannot be modified');
      }

      final updatedTemplate = template.copyWith(updatedAt: DateTime.now());

      final response = await _supabase
          .from('document_templates')
          .update(updatedTemplate.toJson())
          .eq('id', template.id)
          .select()
          .single();

      return DocumentTemplateModel.fromJson(response);
    }, context: 'DocumentTemplateService.updateTemplate');
  }

  /// Delete template
  Future<void> deleteTemplate(String id) async {
    return await ErrorHandler.handleAsync(() async {
      _initializeClient();

      // Check if it's a system template
      final template = await getTemplateById(id);
      if (template?.isSystemTemplate == true) {
        throw Exception('System templates cannot be deleted');
      }

      await _supabase.from('document_templates').delete().eq('id', id);
    }, context: 'DocumentTemplateService.deleteTemplate');
  }

  /// Toggle template active status
  Future<void> toggleTemplateStatus(String id, bool isActive) async {
    return await ErrorHandler.handleAsync(() async {
      _initializeClient();

      await _supabase
          .from('document_templates')
          .update({
            'is_active': isActive,
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', id);
    }, context: 'DocumentTemplateService.toggleTemplateStatus');
  }

  /// Duplicate template
  Future<DocumentTemplateModel> duplicateTemplate(
    String id,
    String newName,
    String userId,
  ) async {
    return await ErrorHandler.handleAsync(() async {
      _initializeClient();

      final original = await getTemplateById(id);
      if (original == null) {
        throw Exception('Template not found');
      }

      final duplicate = original.copyWith(
        id: Uuid().v4(),
        name: newName,
        isSystemTemplate: false, // Duplicates are never system templates
        createdBy: userId,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      return await createTemplate(duplicate);
    }, context: 'DocumentTemplateService.duplicateTemplate');
  }

  /// Get default template for type
  Future<DocumentTemplateModel?> getDefaultTemplate(String templateType) async {
    return await ErrorHandler.handleAsync(() async {
      _initializeClient();

      final response = await _supabase
          .from('document_templates')
          .select()
          .eq('template_type', templateType)
          .eq('is_active', true)
          .eq('is_system_template', true)
          .limit(1)
          .maybeSingle();

      if (response == null) return null;
      return DocumentTemplateModel.fromJson(response);
    }, context: 'DocumentTemplateService.getDefaultTemplate');
  }

  /// Initialize default templates if none exist
  Future<void> initializeDefaultTemplates(String userId) async {
    return await ErrorHandler.handleAsync(() async {
      _initializeClient();

      // Check if templates already exist
      final existing = await getAllTemplates();
      if (existing.isNotEmpty) return;

      // Create default quote template
      final quoteTemplate = DocumentTemplateModel.createDefaultQuoteTemplate(
        userId,
      );
      await createTemplate(quoteTemplate);

      // Create default invoice template
      final invoiceTemplate =
          DocumentTemplateModel.createDefaultInvoiceTemplate(userId);
      await createTemplate(invoiceTemplate);
    }, context: 'DocumentTemplateService.initializeDefaultTemplates');
  }
}

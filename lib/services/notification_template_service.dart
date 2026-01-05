import '../models/notification_template_model.dart';
import '../utils/error_handler.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

/// Service for managing notification templates
class NotificationTemplateService {
  static final NotificationTemplateService _instance =
      NotificationTemplateService._internal();
  factory NotificationTemplateService() => _instance;
  NotificationTemplateService._internal();

  late final SupabaseClient _supabase;

  void _initializeClient() {
    _supabase = Supabase.instance.client;
  }

  /// Get all notification templates
  Future<List<NotificationTemplateModel>> getAllTemplates({
    String? category,
  }) async {
    return await ErrorHandler.handleAsync(() async {
      _initializeClient();

      var query = _supabase.from('notification_templates').select();

      if (category != null) {
        query = query.eq('category', category);
      }

      final response = await query.order('created_at', ascending: false);
      return (response as List<dynamic>)
          .map(
            (json) => NotificationTemplateModel.fromJson(
              json as Map<String, dynamic>,
            ),
          )
          .toList();
    }, context: 'NotificationTemplateService.getAllTemplates');
  }

  /// Get active templates only
  Future<List<NotificationTemplateModel>> getActiveTemplates({
    String? category,
  }) async {
    return await ErrorHandler.handleAsync(() async {
      _initializeClient();

      var query = _supabase
          .from('notification_templates')
          .select()
          .eq('is_active', true);

      if (category != null) {
        query = query.eq('category', category);
      }

      final response = await query.order('created_at', ascending: false);
      return (response as List<dynamic>)
          .map(
            (json) => NotificationTemplateModel.fromJson(
              json as Map<String, dynamic>,
            ),
          )
          .toList();
    }, context: 'NotificationTemplateService.getActiveTemplates');
  }

  /// Get template by ID
  Future<NotificationTemplateModel?> getTemplateById(String id) async {
    return await ErrorHandler.handleAsync(() async {
      _initializeClient();

      final response = await _supabase
          .from('notification_templates')
          .select()
          .eq('id', id)
          .single();

      return NotificationTemplateModel.fromJson(response);
    }, context: 'NotificationTemplateService.getTemplateById');
  }

  /// Get template by trigger event
  Future<NotificationTemplateModel?> getTemplateByTrigger(
    String triggerEvent,
  ) async {
    return await ErrorHandler.handleAsync(() async {
      _initializeClient();

      final response = await _supabase
          .from('notification_templates')
          .select()
          .eq('trigger_event', triggerEvent)
          .eq('is_active', true)
          .limit(1)
          .maybeSingle();

      if (response == null) return null;
      return NotificationTemplateModel.fromJson(response);
    }, context: 'NotificationTemplateService.getTemplateByTrigger');
  }

  /// Create new template
  Future<NotificationTemplateModel> createTemplate(
    NotificationTemplateModel template,
  ) async {
    return await ErrorHandler.handleAsync(() async {
      _initializeClient();

      final response = await _supabase
          .from('notification_templates')
          .insert(template.toJson())
          .select()
          .single();

      return NotificationTemplateModel.fromJson(response);
    }, context: 'NotificationTemplateService.createTemplate');
  }

  /// Update template
  Future<NotificationTemplateModel> updateTemplate(
    NotificationTemplateModel template,
  ) async {
    return await ErrorHandler.handleAsync(() async {
      _initializeClient();

      if (template.isSystemTemplate) {
        throw Exception('System templates cannot be modified');
      }

      final updatedTemplate = template.copyWith(updatedAt: DateTime.now());

      final response = await _supabase
          .from('notification_templates')
          .update(updatedTemplate.toJson())
          .eq('id', template.id)
          .select()
          .single();

      return NotificationTemplateModel.fromJson(response);
    }, context: 'NotificationTemplateService.updateTemplate');
  }

  /// Delete template
  Future<void> deleteTemplate(String id) async {
    return await ErrorHandler.handleAsync(() async {
      _initializeClient();

      final template = await getTemplateById(id);
      if (template?.isSystemTemplate == true) {
        throw Exception('System templates cannot be deleted');
      }

      await _supabase.from('notification_templates').delete().eq('id', id);
    }, context: 'NotificationTemplateService.deleteTemplate');
  }

  /// Toggle template active status
  Future<void> toggleTemplateStatus(String id, bool isActive) async {
    return await ErrorHandler.handleAsync(() async {
      _initializeClient();

      await _supabase
          .from('notification_templates')
          .update({
            'is_active': isActive,
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', id);
    }, context: 'NotificationTemplateService.toggleTemplateStatus');
  }

  /// Initialize default notification templates
  Future<void> initializeDefaultTemplates(String userId) async {
    return await ErrorHandler.handleAsync(() async {
      _initializeClient();

      final existing = await getAllTemplates();
      if (existing.isNotEmpty) return;

      // Quote Created Template
      await createTemplate(
        NotificationTemplateModel(
          id: const Uuid().v4(),
          name: 'Quote Created',
          description: 'Notification when a new quote is created',
          category: 'quote',
          triggerEvent: 'quote_created',
          title: 'New Quote Created',
          body: 'Quote {{quote_number}} has been created for {{client_name}}',
          variables: {
            'quote_number': 'The quote number',
            'client_name': 'The client name',
          },
          isActive: true,
          isSystemTemplate: true,
          createdBy: userId,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ),
      );

      // Quote Approved Template
      await createTemplate(
        NotificationTemplateModel(
          id: const Uuid().v4(),
          name: 'Quote Approved',
          description: 'Notification when a quote is approved',
          category: 'quote',
          triggerEvent: 'quote_approved',
          title: 'Quote Approved',
          body: 'Quote {{quote_number}} for {{client_name}} has been approved',
          variables: {
            'quote_number': 'The quote number',
            'client_name': 'The client name',
          },
          isActive: true,
          isSystemTemplate: true,
          createdBy: userId,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ),
      );

      // User Registered Template
      await createTemplate(
        NotificationTemplateModel(
          id: const Uuid().v4(),
          name: 'User Registered',
          description: 'Notification when a new user registers',
          category: 'user',
          triggerEvent: 'user_registered',
          title: 'New User Registration',
          body: '{{user_name}} has registered and is awaiting approval',
          variables: {'user_name': 'The new user\'s name'},
          isActive: true,
          isSystemTemplate: true,
          createdBy: userId,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ),
      );
    }, context: 'NotificationTemplateService.initializeDefaultTemplates');
  }
}

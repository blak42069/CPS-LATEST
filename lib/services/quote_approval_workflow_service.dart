import 'package:supabase_flutter/supabase_flutter.dart';
import '../utils/error_handler.dart';
import '../utils/logger.dart';
import '../models/permission_model_v2.dart';
import 'permission_service.dart';

/// Service for managing quote approval workflow settings
class QuoteApprovalWorkflowService {
  static final Logger _logger = Logger.getLogger('QuoteApprovalWorkflowService');
  late final SupabaseClient _supabase;
  final PermissionService _permissionService = PermissionService();

  void _initializeClient() {
    _supabase = Supabase.instance.client;
  }

  Future<void> _ensureInitialized() async {
    _initializeClient();
  }

  /// Get workflow settings (only one row should exist)
  Future<QuoteApprovalWorkflowSettings?> getSettings() async {
    return await ErrorHandler.handleAsync(() async {
      await _ensureInitialized();

      final response = await _supabase
          .from('quote_approval_workflow_settings')
          .select()
          .limit(1)
          .maybeSingle();

      if (response == null) {
        return null;
      }

      return QuoteApprovalWorkflowSettings.fromMap(Map<String, dynamic>.from(response));
    }, context: 'Failed to fetch workflow settings');
  }

  /// Create or update settings (only super admin can do this)
  Future<QuoteApprovalWorkflowSettings> updateSettings({
    required bool isEnabled,
    required List<String> approverUserIds,
    required String updatedByUserId,
  }) async {
    return await ErrorHandler.handleAsync(() async {
      await _ensureInitialized();

      // Check permission - only super admin can configure workflow
      await _permissionService.requirePermission(Permission.managePermissions);

      _logger.i('Updating quote approval workflow settings');

      // Check if settings exist
      final existing = await getSettings();

      final Map<String, dynamic> data = {
        'is_enabled': isEnabled,
        'approver_user_ids': approverUserIds,
        'updated_by_user_id': updatedByUserId,
        'updated_at': DateTime.now().toIso8601String(),
      };

      QuoteApprovalWorkflowSettings settings;

      if (existing == null) {
        // Create new settings
        data['created_by_user_id'] = updatedByUserId;
        final response = await _supabase
            .from('quote_approval_workflow_settings')
            .insert(data)
            .select()
            .single();
        settings = QuoteApprovalWorkflowSettings.fromMap(Map<String, dynamic>.from(response));
        _logger.i('Created new workflow settings');
      } else {
        // Update existing settings
        final response = await _supabase
            .from('quote_approval_workflow_settings')
            .update(data)
            .eq('id', existing.id)
            .select()
            .single();
        settings = QuoteApprovalWorkflowSettings.fromMap(Map<String, dynamic>.from(response));
        _logger.i('Updated workflow settings');
      }

      return settings;
    }, context: 'Failed to update workflow settings');
  }

  /// Check if workflow is enabled
  Future<bool> isWorkflowEnabled() async {
    final settings = await getSettings();
    return settings?.isEnabled ?? false;
  }

  /// Get list of approver user IDs
  Future<List<String>> getApproverUserIds() async {
    final settings = await getSettings();
    return settings?.approverUserIds ?? [];
  }

  /// Check if a user is an approver
  Future<bool> isUserApprover(String userId) async {
    final approvers = await getApproverUserIds();
    return approvers.contains(userId);
  }

  /// Check if a quote needs approval (workflow enabled and user is not an approver)
  Future<bool> quoteNeedsApproval(String createdByUserId) async {
    final isEnabled = await isWorkflowEnabled();
    if (!isEnabled) return false;

    final isApprover = await isUserApprover(createdByUserId);
    return !isApprover; // Needs approval if user is not an approver
  }
}

/// Model for quote approval workflow settings
class QuoteApprovalWorkflowSettings {
  final String id;
  final bool isEnabled;
  final List<String> approverUserIds;
  final String createdByUserId;
  final String? updatedByUserId;
  final DateTime createdAt;
  final DateTime updatedAt;

  QuoteApprovalWorkflowSettings({
    required this.id,
    required this.isEnabled,
    required this.approverUserIds,
    required this.createdByUserId,
    this.updatedByUserId,
    required this.createdAt,
    required this.updatedAt,
  });

  factory QuoteApprovalWorkflowSettings.fromMap(Map<String, dynamic> map) {
    return QuoteApprovalWorkflowSettings(
      id: map['id'] as String,
      isEnabled: map['is_enabled'] as bool? ?? false,
      approverUserIds: (map['approver_user_ids'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      createdByUserId: map['created_by_user_id'] as String,
      updatedByUserId: map['updated_by_user_id'] as String?,
      createdAt: DateTime.parse(map['created_at'] as String),
      updatedAt: DateTime.parse(map['updated_at'] as String),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'is_enabled': isEnabled,
      'approver_user_ids': approverUserIds,
      'created_by_user_id': createdByUserId,
      'updated_by_user_id': updatedByUserId,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }
}


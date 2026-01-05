import 'dart:developer' as developer;

import '../models/system_log_model.dart';
import '../utils/error_handler.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

/// Service for system activity logging
class SystemLogService {
  static final SystemLogService _instance = SystemLogService._internal();
  factory SystemLogService() => _instance;
  SystemLogService._internal();

  late final SupabaseClient _supabase;

  void _initializeClient() {
    _supabase = Supabase.instance.client;
  }

  /// Log an info message
  Future<void> logInfo({
    required String category,
    required String action,
    required String message,
    String? userId,
    String? userName,
    String? entityType,
    String? entityId,
    Map<String, dynamic>? metadata,
  }) async {
    await _log(
      logLevel: 'info',
      category: category,
      action: action,
      message: message,
      userId: userId,
      userName: userName,
      entityType: entityType,
      entityId: entityId,
      metadata: metadata,
    );
  }

  /// Log a warning message
  Future<void> logWarning({
    required String category,
    required String action,
    required String message,
    String? userId,
    String? userName,
    String? entityType,
    String? entityId,
    Map<String, dynamic>? metadata,
  }) async {
    await _log(
      logLevel: 'warning',
      category: category,
      action: action,
      message: message,
      userId: userId,
      userName: userName,
      entityType: entityType,
      entityId: entityId,
      metadata: metadata,
    );
  }

  /// Log an error message
  Future<void> logError({
    required String category,
    required String action,
    required String message,
    String? userId,
    String? userName,
    String? entityType,
    String? entityId,
    Map<String, dynamic>? metadata,
  }) async {
    await _log(
      logLevel: 'error',
      category: category,
      action: action,
      message: message,
      userId: userId,
      userName: userName,
      entityType: entityType,
      entityId: entityId,
      metadata: metadata,
    );
  }

  /// Log a critical message
  Future<void> logCritical({
    required String category,
    required String action,
    required String message,
    String? userId,
    String? userName,
    String? entityType,
    String? entityId,
    Map<String, dynamic>? metadata,
  }) async {
    await _log(
      logLevel: 'critical',
      category: category,
      action: action,
      message: message,
      userId: userId,
      userName: userName,
      entityType: entityType,
      entityId: entityId,
      metadata: metadata,
    );
  }

  /// Internal log method
  Future<void> _log({
    required String logLevel,
    required String category,
    required String action,
    required String message,
    String? userId,
    String? userName,
    String? entityType,
    String? entityId,
    Map<String, dynamic>? metadata,
  }) async {
    try {
      _initializeClient();

      final log = SystemLogModel(
        id: const Uuid().v4(),
        logLevel: logLevel,
        category: category,
        action: action,
        message: message,
        userId: userId,
        userName: userName,
        entityType: entityType,
        entityId: entityId,
        metadata: metadata,
        ipAddress: null, // Could be populated from request context
        userAgent: null, // Could be populated from request context
        createdAt: DateTime.now(),
      );

      await _supabase.from('system_logs').insert(log.toJson());
    } catch (e) {
      // Silently fail to avoid infinite loops if logging itself fails
      developer.log(
        'Failed to write system log: $e',
        name: 'SystemLogService',
        error: e,
      );
    }
  }

  /// Get logs with filters
  Future<List<SystemLogModel>> getLogs({
    String? logLevel,
    String? category,
    String? userId,
    DateTime? startDate,
    DateTime? endDate,
    int limit = 100,
    int offset = 0,
  }) async {
    return await ErrorHandler.handleAsync(() async {
      _initializeClient();

      var queryBuilder = _supabase.from('system_logs').select();

      if (logLevel != null) {
        queryBuilder = queryBuilder.eq('log_level', logLevel);
      }

      if (category != null) {
        queryBuilder = queryBuilder.eq('category', category);
      }

      if (userId != null) {
        queryBuilder = queryBuilder.eq('user_id', userId);
      }

      if (startDate != null) {
        queryBuilder = queryBuilder.gte(
          'created_at',
          startDate.toIso8601String(),
        );
      }

      if (endDate != null) {
        queryBuilder = queryBuilder.lte(
          'created_at',
          endDate.toIso8601String(),
        );
      }

      final response = await queryBuilder
          .order('created_at', ascending: false)
          .range(offset, offset + limit - 1);
      return (response as List<dynamic>)
          .map((json) => SystemLogModel.fromJson(json as Map<String, dynamic>))
          .toList();
    }, context: 'SystemLogService.getLogs');
  }

  /// Get logs by category
  Future<List<SystemLogModel>> getLogsByCategory(
    String category, {
    int limit = 100,
  }) async {
    return await getLogs(category: category, limit: limit);
  }

  /// Get logs by user
  Future<List<SystemLogModel>> getLogsByUser(
    String userId, {
    int limit = 100,
  }) async {
    return await getLogs(userId: userId, limit: limit);
  }

  /// Get logs by date range
  Future<List<SystemLogModel>> getLogsByDateRange({
    required DateTime startDate,
    required DateTime endDate,
    int limit = 100,
  }) async {
    return await getLogs(startDate: startDate, endDate: endDate, limit: limit);
  }

  /// Get error logs only
  Future<List<SystemLogModel>> getErrorLogs({int limit = 100}) async {
    return await ErrorHandler.handleAsync(() async {
      _initializeClient();

      final response = await _supabase
          .from('system_logs')
          .select()
          .or('log_level.eq.error,log_level.eq.critical')
          .order('created_at', ascending: false)
          .limit(limit);

      return (response as List<dynamic>)
          .map((json) => SystemLogModel.fromJson(json as Map<String, dynamic>))
          .toList();
    }, context: 'SystemLogService.getErrorLogs');
  }

  /// Get log statistics
  Future<Map<String, dynamic>> getLogStatistics({
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    return await ErrorHandler.handleAsync(() async {
      _initializeClient();

      var query = _supabase.from('system_logs').select();

      if (startDate != null) {
        query = query.gte('created_at', startDate.toIso8601String());
      }

      if (endDate != null) {
        query = query.lte('created_at', endDate.toIso8601String());
      }

      final response = await query;
      final logs = (response as List)
          .map((json) => SystemLogModel.fromJson(json as Map<String, dynamic>))
          .toList();

      // Calculate statistics
      final infoCount = logs.where((l) => l.logLevel == 'info').length;
      final warningCount = logs.where((l) => l.logLevel == 'warning').length;
      final errorCount = logs.where((l) => l.logLevel == 'error').length;
      final criticalCount = logs.where((l) => l.logLevel == 'critical').length;

      // Count by category
      final Map<String, int> categoryCount = {};
      for (var log in logs) {
        categoryCount[log.category] = (categoryCount[log.category] ?? 0) + 1;
      }

      // Count by user
      final Map<String, int> userCount = {};
      for (var log in logs) {
        if (log.userId != null) {
          userCount[log.userId!] = (userCount[log.userId!] ?? 0) + 1;
        }
      }

      return {
        'total_logs': logs.length,
        'info_count': infoCount,
        'warning_count': warningCount,
        'error_count': errorCount,
        'critical_count': criticalCount,
        'category_breakdown': categoryCount,
        'user_activity': userCount,
        'most_active_category': categoryCount.entries.isEmpty
            ? null
            : categoryCount.entries
                  .reduce((a, b) => a.value > b.value ? a : b)
                  .key,
        'most_active_user': userCount.entries.isEmpty
            ? null
            : userCount.entries.reduce((a, b) => a.value > b.value ? a : b).key,
      };
    }, context: 'SystemLogService.getLogStatistics');
  }

  /// Search logs by message content
  Future<List<SystemLogModel>> searchLogs(
    String searchTerm, {
    int limit = 100,
  }) async {
    return await ErrorHandler.handleAsync(() async {
      _initializeClient();

      final response = await _supabase
          .from('system_logs')
          .select()
          .ilike('message', '%$searchTerm%')
          .order('created_at', ascending: false)
          .limit(limit);

      return (response as List<dynamic>)
          .map((json) => SystemLogModel.fromJson(json as Map<String, dynamic>))
          .toList();
    }, context: 'SystemLogService.searchLogs');
  }

  /// Clear old logs (keep last N days)
  Future<int> clearOldLogs({int daysToKeep = 90}) async {
    return await ErrorHandler.handleAsync(() async {
      _initializeClient();

      final cutoffDate = DateTime.now().subtract(Duration(days: daysToKeep));

      final response = await _supabase
          .from('system_logs')
          .delete()
          .lt('created_at', cutoffDate.toIso8601String())
          .select();

      return (response as List).length;
    }, context: 'SystemLogService.clearOldLogs');
  }

  /// Export logs to JSON
  Future<List<Map<String, dynamic>>> exportLogs({
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    return await ErrorHandler.handleAsync(() async {
      final logs = await getLogs(
        startDate: startDate,
        endDate: endDate,
        limit: 10000, // Export up to 10k logs
      );

      return logs.map((log) => log.toJson()).toList();
    }, context: 'SystemLogService.exportLogs');
  }

  /// Get recent activity for dashboard
  Future<List<SystemLogModel>> getRecentActivity({int limit = 20}) async {
    return await getLogs(limit: limit);
  }
}

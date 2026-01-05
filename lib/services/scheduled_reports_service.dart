import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/scheduled_report_model.dart';
import '../models/permission_model_v2.dart';
import '../services/reporting_service.dart';
import '../services/email_service.dart';
import '../services/permission_service.dart';
import '../utils/logger.dart';
import '../utils/error_handler.dart';

/// Service for managing scheduled reports
class ScheduledReportsService {
  static final Logger _logger = Logger.getLogger('ScheduledReportsService');
  late final SupabaseClient _supabase;
  final ReportingService _reportingService = ReportingService();
  final EmailService _emailService = EmailService();
  final PermissionService _permissionService = PermissionService();

  void _initializeClient() {
    _supabase = Supabase.instance.client;
  }

  Future<void> _ensureInitialized() async {
    _initializeClient();
  }

  /// Get all scheduled reports for the current user
  Future<List<ScheduledReportModel>> getAllScheduledReports() async {
    return await ErrorHandler.handleAsync(() async {
      await _ensureInitialized();

      // Check permission
      await _permissionService.requirePermission(
        Permission.viewScheduledReports,
      );

      _logger.i('Fetching all scheduled reports');

      final response = await _supabase
          .from('scheduled_reports')
          .select()
          .order('created_at', ascending: false);

      final schedules = (response as List<dynamic>)
          .map(
            (data) =>
                ScheduledReportModel.fromMap(data as Map<String, dynamic>),
          )
          .toList();

      _logger.i('Fetched ${schedules.length} scheduled reports');
      return schedules;
    }, context: 'Failed to fetch scheduled reports');
  }

  /// Create a new scheduled report
  Future<ScheduledReportModel> createScheduledReport(
    Map<String, dynamic> data,
  ) async {
    return await ErrorHandler.handleAsync(() async {
      await _ensureInitialized();

      // Check permission
      await _permissionService.requirePermission(Permission.scheduleReports);

      _logger.i('Creating new scheduled report: ${data['name']}');

      // Get current user
      final user = _supabase.auth.currentUser;
      if (user == null) {
        throw Exception('User not authenticated');
      }

      // Get user's database ID
      final userResponse = await _supabase
          .from('users')
          .select('id')
          .eq('auth_id', user.id)
          .single();

      final userId = userResponse['id'] as String;

      // Calculate next run time
      final nextRunAt = _calculateNextRunTime(
        data['frequency'] as String,
        data['day_of_week'] as int?,
        data['day_of_month'] as int?,
        data['time_of_day'] as String,
      );

      // Prepare data
      final scheduleData = {
        ...data,
        'created_by_user_id': userId,
        'next_run_at': nextRunAt.toIso8601String(),
      };

      final response = await _supabase
          .from('scheduled_reports')
          .insert(scheduleData)
          .select()
          .single();

      final schedule = ScheduledReportModel.fromMap(response);
      _logger.i('Created scheduled report: ${schedule.id}');

      return schedule;
    }, context: 'Failed to create scheduled report');
  }

  /// Update an existing scheduled report
  Future<void> updateScheduledReport(
    String id,
    Map<String, dynamic> data,
  ) async {
    return await ErrorHandler.handleAsync(() async {
      await _ensureInitialized();

      // Check permission
      await _permissionService.requirePermission(
        Permission.editScheduledReports,
      );

      _logger.i('Updating scheduled report: $id');

      // Recalculate next run time if frequency or time changed
      if (data.containsKey('frequency') || data.containsKey('time_of_day')) {
        final current = await _getScheduleById(id);
        final nextRunAt = _calculateNextRunTime(
          data['frequency'] as String? ?? current.frequency,
          data['day_of_week'] as int? ?? current.dayOfWeek,
          data['day_of_month'] as int? ?? current.dayOfMonth,
          data['time_of_day'] as String? ?? current.timeOfDay,
        );
        data['next_run_at'] = nextRunAt.toIso8601String();
      }

      data['updated_at'] = DateTime.now().toIso8601String();

      await _supabase.from('scheduled_reports').update(data).eq('id', id);

      _logger.i('Updated scheduled report: $id');
    }, context: 'Failed to update scheduled report');
  }

  /// Delete a scheduled report
  Future<void> deleteScheduledReport(String id) async {
    return await ErrorHandler.handleAsync(() async {
      await _ensureInitialized();

      // Check permission
      await _permissionService.requirePermission(
        Permission.deleteScheduledReports,
      );

      _logger.i('Deleting scheduled report: $id');

      await _supabase.from('scheduled_reports').delete().eq('id', id);

      _logger.i('Deleted scheduled report: $id');
    }, context: 'Failed to delete scheduled report');
  }

  /// Toggle schedule active status
  Future<void> toggleScheduleStatus(String id, bool isActive) async {
    return await ErrorHandler.handleAsync(() async {
      await _ensureInitialized();

      // Check permission
      await _permissionService.requirePermission(
        Permission.editScheduledReports,
      );

      _logger.i('Toggling schedule status: $id to $isActive');

      await _supabase
          .from('scheduled_reports')
          .update({
            'is_active': isActive,
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', id);

      _logger.i('Toggled schedule status: $id');
    }, context: 'Failed to toggle schedule status');
  }

  /// Execute a scheduled report immediately (manual run)
  Future<void> executeScheduledReport(ScheduledReportModel schedule) async {
    return await ErrorHandler.handleAsync(() async {
      await _ensureInitialized();

      // Check permission
      await _permissionService.requirePermission(
        Permission.runScheduledReports,
      );

      _logger.i('Executing scheduled report: ${schedule.name}');

      // Get date range from parameters
      final params = schedule.parameters;
      final startDate = params['start_date'] != null
          ? DateTime.parse(params['start_date'] as String)
          : DateTime.now().subtract(const Duration(days: 30));
      final endDate = params['end_date'] != null
          ? DateTime.parse(params['end_date'] as String)
          : DateTime.now();

      // Generate report based on type
      dynamic reportData;
      String reportName = '';

      switch (schedule.reportType) {
        case 'sales':
          reportData = await _reportingService.generateSalesReport(
            startDate: startDate,
            endDate: endDate,
            groupBy: params['group_by'] as String? ?? 'month',
          );
          reportName = 'Sales Report';
          break;

        case 'conversion':
          reportData = await _reportingService.generateQuoteConversionReport(
            startDate: startDate,
            endDate: endDate,
          );
          reportName = 'Quote Conversion Report';
          break;

        case 'revenue':
          reportData = await _reportingService.generateRevenueReport(
            startDate: startDate,
            endDate: endDate,
            period: params['period'] as String? ?? 'month',
          );
          reportName = 'Revenue Report';
          break;

        case 'clients':
          reportData = await _reportingService.generateClientStatistics(
            startDate: startDate,
            endDate: endDate,
          );
          reportName = 'Client Statistics';
          break;

        case 'items':
          reportData = await _reportingService.generateItemPerformanceReport(
            startDate: startDate,
            endDate: endDate,
          );
          reportName = 'Item Performance Report';
          break;

        case 'inventory':
          reportData = await _reportingService.generateInventoryReport();
          reportName = 'Inventory Report';
          break;

        case 'user_activity':
          reportData = await _reportingService.generateUserActivityReport(
            startDate: startDate,
            endDate: endDate,
          );
          reportName = 'User Activity Report';
          break;

        case 'user_performance':
          reportData = await _reportingService.generateUserPerformanceReport(
            startDate: startDate,
            endDate: endDate,
          );
          reportName = 'User Performance Report';
          break;

        default:
          throw Exception('Unknown report type: ${schedule.reportType}');
      }

      // Export report based on format
      List<int>? excelBytes;
      List<int>? pdfBytes;

      if (schedule.format == 'excel' || schedule.format == 'both') {
        // Generate Excel
        excelBytes = await _generateExcelReport(
          schedule.reportType,
          reportData,
        );
      }

      if (schedule.format == 'pdf' || schedule.format == 'both') {
        // Generate PDF
        pdfBytes = await _generatePdfReport(schedule.reportType, reportData);
      }

      // Send email
      await _emailService.sendReportEmail(
        recipients: schedule.recipients,
        reportName: schedule.name,
        reportType: reportName,
        excelAttachment: excelBytes,
        pdfAttachment: pdfBytes,
      );

      // Update last run time and calculate next run time
      final now = DateTime.now();
      final nextRunAt = _calculateNextRunTime(
        schedule.frequency,
        schedule.dayOfWeek,
        schedule.dayOfMonth,
        schedule.timeOfDay,
      );

      await _supabase
          .from('scheduled_reports')
          .update({
            'last_run_at': now.toIso8601String(),
            'next_run_at': nextRunAt.toIso8601String(),
            'updated_at': now.toIso8601String(),
          })
          .eq('id', schedule.id);

      _logger.i('Executed scheduled report: ${schedule.name}');
    }, context: 'Failed to execute scheduled report');
  }

  /// Get schedule by ID
  Future<ScheduledReportModel> _getScheduleById(String id) async {
    final response = await _supabase
        .from('scheduled_reports')
        .select()
        .eq('id', id)
        .single();

    return ScheduledReportModel.fromMap(response);
  }

  /// Calculate next run time based on frequency
  DateTime _calculateNextRunTime(
    String frequency,
    int? dayOfWeek,
    int? dayOfMonth,
    String timeOfDay,
  ) {
    final now = DateTime.now();
    final timeParts = timeOfDay.split(':');
    final hours = int.parse(timeParts[0]);
    final minutes = int.parse(timeParts[1]);

    DateTime next = DateTime(now.year, now.month, now.day, hours, minutes);

    switch (frequency) {
      case 'daily':
        if (next.isBefore(now) || next.isAtSameMomentAs(now)) {
          next = next.add(const Duration(days: 1));
        }
        break;

      case 'weekly':
        if (dayOfWeek == null) {
          throw Exception('Day of week required for weekly schedule');
        }

        // Calculate days until target day
        int daysUntilTarget = dayOfWeek - next.weekday;
        if (daysUntilTarget < 0 ||
            (daysUntilTarget == 0 && next.isBefore(now))) {
          daysUntilTarget += 7;
        }
        next = next.add(Duration(days: daysUntilTarget));
        break;

      case 'monthly':
        if (dayOfMonth == null) {
          throw Exception('Day of month required for monthly schedule');
        }

        next = DateTime(now.year, now.month, dayOfMonth, hours, minutes);
        if (next.isBefore(now) || next.isAtSameMomentAs(now)) {
          // Move to next month
          if (now.month == 12) {
            next = DateTime(now.year + 1, 1, dayOfMonth, hours, minutes);
          } else {
            next = DateTime(
              now.year,
              now.month + 1,
              dayOfMonth,
              hours,
              minutes,
            );
          }
        }
        break;

      default:
        throw Exception('Unknown frequency: $frequency');
    }

    return next;
  }

  /// Generate Excel report
  Future<List<int>> _generateExcelReport(
    String reportType,
    dynamic reportData,
  ) async {
    // Note: This is a placeholder. In a real implementation, you would:
    // 1. Use ExcelService to generate the report
    // 2. Return the bytes
    // For now, we'll throw an error to indicate this needs implementation
    throw UnimplementedError(
      'Excel generation for scheduled reports needs implementation',
    );
  }

  /// Generate PDF report
  Future<List<int>> _generatePdfReport(
    String reportType,
    dynamic reportData,
  ) async {
    // Note: This is a placeholder. In a real implementation, you would:
    // 1. Use PdfExportService to generate the report
    // 2. Return the bytes instead of saving to file
    // For now, we'll throw an error to indicate this needs implementation
    throw UnimplementedError(
      'PDF generation for scheduled reports needs implementation',
    );
  }
}

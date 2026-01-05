import '../models/report_schedule_model.dart';
import '../utils/error_handler.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Service for managing report schedules
class ReportScheduleService {
  static final ReportScheduleService _instance =
      ReportScheduleService._internal();
  factory ReportScheduleService() => _instance;
  ReportScheduleService._internal();

  late final SupabaseClient _supabase;

  void _initializeClient() {
    _supabase = Supabase.instance.client;
  }

  /// Get all schedules
  Future<List<ReportScheduleModel>> getAllSchedules() async {
    return await ErrorHandler.handleAsync(() async {
      _initializeClient();

      final response = await _supabase
          .from('report_schedules')
          .select()
          .order('created_at', ascending: false);

      return (response as List<dynamic>)
          .map(
            (json) =>
                ReportScheduleModel.fromJson(json as Map<String, dynamic>),
          )
          .toList();
    }, context: 'ReportScheduleService.getAllSchedules');
  }

  /// Get active schedules only
  Future<List<ReportScheduleModel>> getActiveSchedules() async {
    return await ErrorHandler.handleAsync(() async {
      _initializeClient();

      final response = await _supabase
          .from('report_schedules')
          .select()
          .eq('is_active', true)
          .order('next_run_at', ascending: true);

      return (response as List<dynamic>)
          .map(
            (json) =>
                ReportScheduleModel.fromJson(json as Map<String, dynamic>),
          )
          .toList();
    }, context: 'ReportScheduleService.getActiveSchedules');
  }

  /// Get schedule by ID
  Future<ReportScheduleModel?> getScheduleById(String id) async {
    return await ErrorHandler.handleAsync(() async {
      _initializeClient();

      final response = await _supabase
          .from('report_schedules')
          .select()
          .eq('id', id)
          .single();

      return ReportScheduleModel.fromJson(response);
    }, context: 'ReportScheduleService.getScheduleById');
  }

  /// Create new schedule
  Future<ReportScheduleModel> createSchedule(
    ReportScheduleModel schedule,
  ) async {
    return await ErrorHandler.handleAsync(() async {
      _initializeClient();

      // Calculate next run time
      final scheduleWithNextRun = schedule.copyWith(
        nextRunAt: _calculateNextRunTime(schedule),
      );

      final response = await _supabase
          .from('report_schedules')
          .insert(scheduleWithNextRun.toJson())
          .select()
          .single();

      return ReportScheduleModel.fromJson(response);
    }, context: 'ReportScheduleService.createSchedule');
  }

  /// Update schedule
  Future<ReportScheduleModel> updateSchedule(
    ReportScheduleModel schedule,
  ) async {
    return await ErrorHandler.handleAsync(() async {
      _initializeClient();

      final updatedSchedule = schedule.copyWith(
        updatedAt: DateTime.now(),
        nextRunAt: _calculateNextRunTime(schedule),
      );

      final response = await _supabase
          .from('report_schedules')
          .update(updatedSchedule.toJson())
          .eq('id', schedule.id)
          .select()
          .single();

      return ReportScheduleModel.fromJson(response);
    }, context: 'ReportScheduleService.updateSchedule');
  }

  /// Delete schedule
  Future<void> deleteSchedule(String id) async {
    return await ErrorHandler.handleAsync(() async {
      _initializeClient();

      await _supabase.from('report_schedules').delete().eq('id', id);
    }, context: 'ReportScheduleService.deleteSchedule');
  }

  /// Toggle schedule active status
  Future<void> toggleScheduleStatus(String id, bool isActive) async {
    return await ErrorHandler.handleAsync(() async {
      _initializeClient();

      await _supabase
          .from('report_schedules')
          .update({
            'is_active': isActive,
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', id);
    }, context: 'ReportScheduleService.toggleScheduleStatus');
  }

  /// Get due schedules (ready to run)
  Future<List<ReportScheduleModel>> getDueSchedules() async {
    return await ErrorHandler.handleAsync(() async {
      _initializeClient();

      final now = DateTime.now();

      final response = await _supabase
          .from('report_schedules')
          .select()
          .eq('is_active', true)
          .lte('next_run_at', now.toIso8601String())
          .order('next_run_at', ascending: true);

      return (response as List<dynamic>)
          .map(
            (json) =>
                ReportScheduleModel.fromJson(json as Map<String, dynamic>),
          )
          .toList();
    }, context: 'ReportScheduleService.getDueSchedules');
  }

  /// Mark schedule as executed
  Future<void> markScheduleExecuted(String id) async {
    return await ErrorHandler.handleAsync(() async {
      _initializeClient();

      final schedule = await getScheduleById(id);
      if (schedule == null) return;

      final now = DateTime.now();
      final nextRun = _calculateNextRunTime(schedule);

      await _supabase
          .from('report_schedules')
          .update({
            'last_run_at': now.toIso8601String(),
            'next_run_at': nextRun.toIso8601String(),
            'updated_at': now.toIso8601String(),
          })
          .eq('id', id);
    }, context: 'ReportScheduleService.markScheduleExecuted');
  }

  /// Calculate next run time based on frequency
  DateTime _calculateNextRunTime(ReportScheduleModel schedule) {
    final now = DateTime.now();
    final timeParts = schedule.time.split(':');
    final hour = int.parse(timeParts[0]);
    final minute = int.parse(timeParts[1]);

    DateTime nextRun;

    switch (schedule.frequency) {
      case 'daily':
        nextRun = DateTime(now.year, now.month, now.day, hour, minute);
        if (nextRun.isBefore(now)) {
          nextRun = nextRun.add(const Duration(days: 1));
        }
        break;

      case 'weekly':
        final targetDay = _getWeekdayNumber(schedule.dayOfWeek ?? 'monday');
        nextRun = DateTime(now.year, now.month, now.day, hour, minute);

        // Find next occurrence of target weekday
        while (nextRun.weekday != targetDay || nextRun.isBefore(now)) {
          nextRun = nextRun.add(const Duration(days: 1));
        }
        break;

      case 'monthly':
        final targetDay = schedule.dayOfMonth ?? 1;
        nextRun = DateTime(now.year, now.month, targetDay, hour, minute);

        if (nextRun.isBefore(now)) {
          // Move to next month
          if (now.month == 12) {
            nextRun = DateTime(now.year + 1, 1, targetDay, hour, minute);
          } else {
            nextRun = DateTime(
              now.year,
              now.month + 1,
              targetDay,
              hour,
              minute,
            );
          }
        }
        break;

      case 'quarterly':
        // Find next quarter start
        int targetMonth = ((now.month - 1) ~/ 3 + 1) * 3 + 1;
        int targetYear = now.year;

        if (targetMonth > 12) {
          targetMonth = 1;
          targetYear++;
        }

        nextRun = DateTime(targetYear, targetMonth, 1, hour, minute);

        if (nextRun.isBefore(now)) {
          targetMonth += 3;
          if (targetMonth > 12) {
            targetMonth = 1;
            targetYear++;
          }
          nextRun = DateTime(targetYear, targetMonth, 1, hour, minute);
        }
        break;

      default:
        nextRun = now.add(const Duration(days: 1));
    }

    return nextRun;
  }

  /// Get weekday number from name
  int _getWeekdayNumber(String dayName) {
    switch (dayName.toLowerCase()) {
      case 'monday':
        return 1;
      case 'tuesday':
        return 2;
      case 'wednesday':
        return 3;
      case 'thursday':
        return 4;
      case 'friday':
        return 5;
      case 'saturday':
        return 6;
      case 'sunday':
        return 7;
      default:
        return 1;
    }
  }

  /// Execute schedule manually
  Future<void> executeScheduleManually(String id) async {
    return await ErrorHandler.handleAsync(() async {
      // This would trigger the actual report generation
      // For now, just mark as executed
      await markScheduleExecuted(id);
    }, context: 'ReportScheduleService.executeScheduleManually');
  }
}

/// Model for scheduled report configuration
class ScheduledReportModel {
  final String id;
  final String name;
  final String reportType;
  final String frequency;
  final int? dayOfWeek;
  final int? dayOfMonth;
  final String timeOfDay;
  final List<String> recipients;
  final Map<String, dynamic> parameters;
  final String format;
  final String? createdByUserId;
  final bool isActive;
  final DateTime? lastRunAt;
  final DateTime? nextRunAt;
  final DateTime createdAt;
  final DateTime updatedAt;

  ScheduledReportModel({
    required this.id,
    required this.name,
    required this.reportType,
    required this.frequency,
    this.dayOfWeek,
    this.dayOfMonth,
    required this.timeOfDay,
    required this.recipients,
    required this.parameters,
    required this.format,
    this.createdByUserId,
    required this.isActive,
    this.lastRunAt,
    this.nextRunAt,
    required this.createdAt,
    required this.updatedAt,
  });

  factory ScheduledReportModel.fromMap(Map<String, dynamic> map) {
    return ScheduledReportModel(
      id: map['id'] as String,
      name: map['name'] as String,
      reportType: map['report_type'] as String,
      frequency: map['frequency'] as String,
      dayOfWeek: map['day_of_week'] as int?,
      dayOfMonth: map['day_of_month'] as int?,
      timeOfDay: map['time_of_day'] as String,
      recipients: List<String>.from(map['recipients'] as List),
      parameters: Map<String, dynamic>.from(map['parameters'] as Map? ?? {}),
      format: map['format'] as String,
      createdByUserId: map['created_by_user_id'] as String?,
      isActive: map['is_active'] as bool,
      lastRunAt: map['last_run_at'] != null
          ? DateTime.parse(map['last_run_at'] as String)
          : null,
      nextRunAt: map['next_run_at'] != null
          ? DateTime.parse(map['next_run_at'] as String)
          : null,
      createdAt: DateTime.parse(map['created_at'] as String),
      updatedAt: DateTime.parse(map['updated_at'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'report_type': reportType,
      'frequency': frequency,
      'day_of_week': dayOfWeek,
      'day_of_month': dayOfMonth,
      'time_of_day': timeOfDay,
      'recipients': recipients,
      'parameters': parameters,
      'format': format,
      'created_by_user_id': createdByUserId,
      'is_active': isActive,
      'last_run_at': lastRunAt?.toIso8601String(),
      'next_run_at': nextRunAt?.toIso8601String(),
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  ScheduledReportModel copyWith({
    String? id,
    String? name,
    String? reportType,
    String? frequency,
    int? dayOfWeek,
    int? dayOfMonth,
    String? timeOfDay,
    List<String>? recipients,
    Map<String, dynamic>? parameters,
    String? format,
    String? createdByUserId,
    bool? isActive,
    DateTime? lastRunAt,
    DateTime? nextRunAt,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return ScheduledReportModel(
      id: id ?? this.id,
      name: name ?? this.name,
      reportType: reportType ?? this.reportType,
      frequency: frequency ?? this.frequency,
      dayOfWeek: dayOfWeek ?? this.dayOfWeek,
      dayOfMonth: dayOfMonth ?? this.dayOfMonth,
      timeOfDay: timeOfDay ?? this.timeOfDay,
      recipients: recipients ?? this.recipients,
      parameters: parameters ?? this.parameters,
      format: format ?? this.format,
      createdByUserId: createdByUserId ?? this.createdByUserId,
      isActive: isActive ?? this.isActive,
      lastRunAt: lastRunAt ?? this.lastRunAt,
      nextRunAt: nextRunAt ?? this.nextRunAt,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  String get frequencyDisplay {
    switch (frequency) {
      case 'daily':
        return 'Daily at $timeOfDay';
      case 'weekly':
        final days = [
          'Sunday',
          'Monday',
          'Tuesday',
          'Wednesday',
          'Thursday',
          'Friday',
          'Saturday',
        ];
        return 'Weekly on ${days[dayOfWeek ?? 0]} at $timeOfDay';
      case 'monthly':
        return 'Monthly on day $dayOfMonth at $timeOfDay';
      default:
        return frequency;
    }
  }

  String get reportTypeDisplay {
    switch (reportType) {
      case 'sales':
        return 'Sales Report';
      case 'conversion':
        return 'Quote Conversion Report';
      case 'revenue':
        return 'Revenue Report';
      case 'clients':
        return 'Client Statistics';
      case 'items':
        return 'Item Performance';
      case 'inventory':
        return 'Inventory Report';
      case 'user_activity':
        return 'User Activity';
      case 'user_performance':
        return 'User Performance';
      default:
        return reportType;
    }
  }
}

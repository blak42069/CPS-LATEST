/// Model for scheduled reports
class ReportScheduleModel {
  final String id;
  final String name;
  final String
  reportType; // 'sales', 'revenue', 'conversion', 'client', 'inventory', etc.
  final String frequency; // 'daily', 'weekly', 'monthly', 'quarterly'
  final String? dayOfWeek; // For weekly: 'monday', 'tuesday', etc.
  final int? dayOfMonth; // For monthly: 1-31
  final String time; // Time to run: 'HH:mm' format
  final List<String> recipientEmails; // Email addresses to send report to
  final Map<String, dynamic>? filterCriteria; // Report-specific filters
  final String format; // 'pdf', 'excel', 'both'
  final bool isActive;
  final DateTime? lastRunAt;
  final DateTime? nextRunAt;
  final String createdBy;
  final DateTime createdAt;
  final DateTime updatedAt;

  ReportScheduleModel({
    required this.id,
    required this.name,
    required this.reportType,
    required this.frequency,
    this.dayOfWeek,
    this.dayOfMonth,
    required this.time,
    required this.recipientEmails,
    this.filterCriteria,
    required this.format,
    required this.isActive,
    this.lastRunAt,
    this.nextRunAt,
    required this.createdBy,
    required this.createdAt,
    required this.updatedAt,
  });

  factory ReportScheduleModel.fromJson(Map<String, dynamic> json) {
    return ReportScheduleModel(
      id: json['id'] as String,
      name: json['name'] as String,
      reportType: json['report_type'] as String,
      frequency: json['frequency'] as String,
      dayOfWeek: json['day_of_week'] as String?,
      dayOfMonth: json['day_of_month'] as int?,
      time: json['time'] as String,
      recipientEmails: List<String>.from(json['recipient_emails'] as List),
      filterCriteria: json['filter_criteria'] as Map<String, dynamic>?,
      format: json['format'] as String,
      isActive: json['is_active'] as bool? ?? true,
      lastRunAt: json['last_run_at'] != null
          ? DateTime.parse(json['last_run_at'] as String)
          : null,
      nextRunAt: json['next_run_at'] != null
          ? DateTime.parse(json['next_run_at'] as String)
          : null,
      createdBy: json['created_by'] as String,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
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
      'time': time,
      'recipient_emails': recipientEmails,
      'filter_criteria': filterCriteria,
      'format': format,
      'is_active': isActive,
      'last_run_at': lastRunAt?.toIso8601String(),
      'next_run_at': nextRunAt?.toIso8601String(),
      'created_by': createdBy,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  /// Get human-readable frequency description
  String get frequencyDescription {
    switch (frequency) {
      case 'daily':
        return 'Every day at $time';
      case 'weekly':
        return 'Every ${dayOfWeek ?? 'week'} at $time';
      case 'monthly':
        return 'Day ${dayOfMonth ?? 1} of every month at $time';
      case 'quarterly':
        return 'Every quarter at $time';
      default:
        return 'Custom schedule';
    }
  }

  /// Get status text
  String get statusText {
    if (!isActive) return 'Inactive';
    if (nextRunAt == null) return 'Pending';
    final now = DateTime.now();
    if (nextRunAt!.isBefore(now)) return 'Overdue';
    return 'Scheduled';
  }

  ReportScheduleModel copyWith({
    String? id,
    String? name,
    String? reportType,
    String? frequency,
    String? dayOfWeek,
    int? dayOfMonth,
    String? time,
    List<String>? recipientEmails,
    Map<String, dynamic>? filterCriteria,
    String? format,
    bool? isActive,
    DateTime? lastRunAt,
    DateTime? nextRunAt,
    String? createdBy,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return ReportScheduleModel(
      id: id ?? this.id,
      name: name ?? this.name,
      reportType: reportType ?? this.reportType,
      frequency: frequency ?? this.frequency,
      dayOfWeek: dayOfWeek ?? this.dayOfWeek,
      dayOfMonth: dayOfMonth ?? this.dayOfMonth,
      time: time ?? this.time,
      recipientEmails: recipientEmails ?? this.recipientEmails,
      filterCriteria: filterCriteria ?? this.filterCriteria,
      format: format ?? this.format,
      isActive: isActive ?? this.isActive,
      lastRunAt: lastRunAt ?? this.lastRunAt,
      nextRunAt: nextRunAt ?? this.nextRunAt,
      createdBy: createdBy ?? this.createdBy,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

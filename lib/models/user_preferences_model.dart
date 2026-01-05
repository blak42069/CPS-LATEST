import 'dart:convert';

/// User preferences model
class UserPreferencesModel {
  final String id;
  final String userId;

  // UI Preferences
  final String theme; // 'dark' or 'light'
  final String language; // 'en', 'af', etc.
  final int itemsPerPage;
  final String defaultView; // 'grid' or 'list'

  // Quote/Invoice Defaults
  final double defaultDiscount;
  final String defaultTermsAndConditions;
  final bool includeSurveySection;
  final bool includeSurveyPhone;
  final bool includePreparerPhone;
  final bool surveyCompletedByMe;
  final bool sameDeliveryAsInvoice;

  // Report Preferences
  final String defaultReportPeriod; // 'day', 'week', 'month'
  final String defaultSalesGroupBy; // 'day', 'week', 'month', 'client', 'user'

  // Notification Preferences
  final bool emailNotifications;
  final bool pushNotifications;
  final bool quoteReminders;

  // Display Preferences
  final bool showArchivedItems;
  final bool autoRefreshData;
  final bool compactMode;

  // Custom preferences (extensible)
  final Map<String, dynamic> customPreferences;

  // Timestamps
  final DateTime createdAt;
  final DateTime updatedAt;

  UserPreferencesModel({
    required this.id,
    required this.userId,
    this.theme = 'dark',
    this.language = 'en',
    this.itemsPerPage = 20,
    this.defaultView = 'grid',
    this.defaultDiscount = 0.0,
    this.defaultTermsAndConditions =
        'Quotes valid for 60 days from quotation date. Our standard T\'s & C\'s apply',
    this.includeSurveySection = true,
    this.includeSurveyPhone = false,
    this.includePreparerPhone = false,
    this.surveyCompletedByMe = true,
    this.sameDeliveryAsInvoice = false,
    this.defaultReportPeriod = 'month',
    this.defaultSalesGroupBy = 'month',
    this.emailNotifications = true,
    this.pushNotifications = true,
    this.quoteReminders = true,
    this.showArchivedItems = false,
    this.autoRefreshData = true,
    this.compactMode = false,
    Map<String, dynamic>? customPreferences,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) : customPreferences = customPreferences ?? {},
       createdAt = createdAt ?? DateTime.now(),
       updatedAt = updatedAt ?? DateTime.now();

  /// Convert to database map
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'user_id': userId,
      'theme': theme,
      'language': language,
      'items_per_page': itemsPerPage,
      'default_view': defaultView,
      'default_discount': defaultDiscount,
      'default_terms_and_conditions': defaultTermsAndConditions,
      'include_survey_section': includeSurveySection,
      'include_survey_phone': includeSurveyPhone,
      'include_preparer_phone': includePreparerPhone,
      'survey_completed_by_me': surveyCompletedByMe,
      'same_delivery_as_invoice': sameDeliveryAsInvoice,
      'default_report_period': defaultReportPeriod,
      'default_sales_group_by': defaultSalesGroupBy,
      'email_notifications': emailNotifications,
      'push_notifications': pushNotifications,
      'quote_reminders': quoteReminders,
      'show_archived_items': showArchivedItems,
      'auto_refresh_data': autoRefreshData,
      'compact_mode': compactMode,
      'custom_preferences': jsonEncode(customPreferences),
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  /// Create from database map
  factory UserPreferencesModel.fromMap(Map<String, dynamic> map) {
    return UserPreferencesModel(
      id: map['id'] as String,
      userId: map['user_id'] as String,
      theme: map['theme'] as String? ?? 'dark',
      language: map['language'] as String? ?? 'en',
      itemsPerPage: map['items_per_page'] as int? ?? 20,
      defaultView: map['default_view'] as String? ?? 'grid',
      defaultDiscount: (map['default_discount'] as num?)?.toDouble() ?? 0.0,
      defaultTermsAndConditions:
          map['default_terms_and_conditions'] as String? ??
          'Quotes valid for 60 days from quotation date. Our standard T\'s & C\'s apply',
      includeSurveySection: map['include_survey_section'] as bool? ?? true,
      includeSurveyPhone: map['include_survey_phone'] as bool? ?? false,
      includePreparerPhone: map['include_preparer_phone'] as bool? ?? false,
      surveyCompletedByMe: map['survey_completed_by_me'] as bool? ?? true,
      sameDeliveryAsInvoice: map['same_delivery_as_invoice'] as bool? ?? false,
      defaultReportPeriod: map['default_report_period'] as String? ?? 'month',
      defaultSalesGroupBy: map['default_sales_group_by'] as String? ?? 'month',
      emailNotifications: map['email_notifications'] as bool? ?? true,
      pushNotifications: map['push_notifications'] as bool? ?? true,
      quoteReminders: map['quote_reminders'] as bool? ?? true,
      showArchivedItems: map['show_archived_items'] as bool? ?? false,
      autoRefreshData: map['auto_refresh_data'] as bool? ?? true,
      compactMode: map['compact_mode'] as bool? ?? false,
      customPreferences: map['custom_preferences'] != null
          ? (map['custom_preferences'] is String
                ? jsonDecode(map['custom_preferences'] as String)
                      as Map<String, dynamic>
                : map['custom_preferences'] as Map<String, dynamic>)
          : {},
      createdAt: map['created_at'] != null
          ? DateTime.parse(map['created_at'] as String)
          : DateTime.now(),
      updatedAt: map['updated_at'] != null
          ? DateTime.parse(map['updated_at'] as String)
          : DateTime.now(),
    );
  }

  /// Create a copy with updated fields
  UserPreferencesModel copyWith({
    String? id,
    String? userId,
    String? theme,
    String? language,
    int? itemsPerPage,
    String? defaultView,
    double? defaultDiscount,
    String? defaultTermsAndConditions,
    bool? includeSurveySection,
    bool? includeSurveyPhone,
    bool? includePreparerPhone,
    bool? surveyCompletedByMe,
    bool? sameDeliveryAsInvoice,
    String? defaultReportPeriod,
    String? defaultSalesGroupBy,
    bool? emailNotifications,
    bool? pushNotifications,
    bool? quoteReminders,
    bool? showArchivedItems,
    bool? autoRefreshData,
    bool? compactMode,
    Map<String, dynamic>? customPreferences,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return UserPreferencesModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      theme: theme ?? this.theme,
      language: language ?? this.language,
      itemsPerPage: itemsPerPage ?? this.itemsPerPage,
      defaultView: defaultView ?? this.defaultView,
      defaultDiscount: defaultDiscount ?? this.defaultDiscount,
      defaultTermsAndConditions:
          defaultTermsAndConditions ?? this.defaultTermsAndConditions,
      includeSurveySection: includeSurveySection ?? this.includeSurveySection,
      includeSurveyPhone: includeSurveyPhone ?? this.includeSurveyPhone,
      includePreparerPhone: includePreparerPhone ?? this.includePreparerPhone,
      surveyCompletedByMe: surveyCompletedByMe ?? this.surveyCompletedByMe,
      sameDeliveryAsInvoice:
          sameDeliveryAsInvoice ?? this.sameDeliveryAsInvoice,
      defaultReportPeriod: defaultReportPeriod ?? this.defaultReportPeriod,
      defaultSalesGroupBy: defaultSalesGroupBy ?? this.defaultSalesGroupBy,
      emailNotifications: emailNotifications ?? this.emailNotifications,
      pushNotifications: pushNotifications ?? this.pushNotifications,
      quoteReminders: quoteReminders ?? this.quoteReminders,
      showArchivedItems: showArchivedItems ?? this.showArchivedItems,
      autoRefreshData: autoRefreshData ?? this.autoRefreshData,
      compactMode: compactMode ?? this.compactMode,
      customPreferences: customPreferences ?? this.customPreferences,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  /// Convert to JSON
  Map<String, dynamic> toJson() => toMap();

  /// Create from JSON
  factory UserPreferencesModel.fromJson(Map<String, dynamic> json) =>
      UserPreferencesModel.fromMap(json);

  @override
  String toString() {
    return 'UserPreferencesModel(id: $id, userId: $userId, theme: $theme, language: $language)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is UserPreferencesModel &&
        other.id == id &&
        other.userId == userId;
  }

  @override
  int get hashCode => id.hashCode ^ userId.hashCode;
}

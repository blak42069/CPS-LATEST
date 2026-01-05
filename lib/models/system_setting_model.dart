import 'package:uuid/uuid.dart';

/// Model for general system settings
class SystemSettingModel {
  final String id;
  final String settingKey;
  final String? settingValue;
  final String settingType; // 'string', 'number', 'boolean', 'json'
  final String? description;
  final bool isEditable;
  final String category;
  final String? updatedBy;
  final DateTime createdAt;
  final DateTime updatedAt;

  SystemSettingModel({
    required this.id,
    required this.settingKey,
    this.settingValue,
    required this.settingType,
    this.description,
    this.isEditable = true,
    this.category = 'general',
    this.updatedBy,
    required this.createdAt,
    required this.updatedAt,
  });

  /// Create a new system setting
  factory SystemSettingModel.create({
    required String settingKey,
    String? settingValue,
    required String settingType,
    String? description,
    bool isEditable = true,
    String category = 'general',
    String? updatedBy,
  }) {
    final now = DateTime.now();
    return SystemSettingModel(
      id: const Uuid().v4(),
      settingKey: settingKey,
      settingValue: settingValue,
      settingType: settingType,
      description: description,
      isEditable: isEditable,
      category: category,
      updatedBy: updatedBy,
      createdAt: now,
      updatedAt: now,
    );
  }

  /// Create from Supabase map
  factory SystemSettingModel.fromMap(Map<String, dynamic> map) {
    return SystemSettingModel(
      id: map['id'] as String,
      settingKey: map['setting_key'] as String,
      settingValue: map['setting_value'] as String?,
      settingType: map['setting_type'] as String,
      description: map['description'] as String?,
      isEditable: map['is_editable'] as bool? ?? true,
      category: map['category'] as String? ?? 'general',
      updatedBy: map['updated_by'] as String?,
      createdAt: DateTime.parse(map['created_at'] as String),
      updatedAt: DateTime.parse(map['updated_at'] as String),
    );
  }

  /// Convert to Supabase map
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'setting_key': settingKey,
      'setting_value': settingValue,
      'setting_type': settingType,
      'description': description,
      'is_editable': isEditable,
      'category': category,
      'updated_by': updatedBy,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  /// Create a copy with updated fields
  SystemSettingModel copyWith({
    String? id,
    String? settingKey,
    String? settingValue,
    String? settingType,
    String? description,
    bool? isEditable,
    String? category,
    String? updatedBy,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return SystemSettingModel(
      id: id ?? this.id,
      settingKey: settingKey ?? this.settingKey,
      settingValue: settingValue ?? this.settingValue,
      settingType: settingType ?? this.settingType,
      description: description ?? this.description,
      isEditable: isEditable ?? this.isEditable,
      category: category ?? this.category,
      updatedBy: updatedBy ?? this.updatedBy,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  /// Get typed value based on setting_type
  dynamic getTypedValue() {
    if (settingValue == null) return null;

    switch (settingType) {
      case 'number':
        return num.tryParse(settingValue!);
      case 'boolean':
        return settingValue!.toLowerCase() == 'true';
      case 'json':
        // Would need json.decode here if needed
        return settingValue;
      case 'string':
      default:
        return settingValue;
    }
  }
}

/// Model for custom user roles
class CustomRoleModel {
  final String id;
  final String name;
  final String description;
  final List<String>
  permissionIds; // List of permission IDs assigned to this role
  final bool isSystemRole; // System roles (Admin, User) cannot be deleted
  final bool isActive;
  final int userCount; // Number of users assigned to this role
  final String createdBy;
  final DateTime createdAt;
  final DateTime updatedAt;

  CustomRoleModel({
    required this.id,
    required this.name,
    required this.description,
    required this.permissionIds,
    required this.isSystemRole,
    required this.isActive,
    this.userCount = 0,
    required this.createdBy,
    required this.createdAt,
    required this.updatedAt,
  });

  factory CustomRoleModel.fromJson(Map<String, dynamic> json) {
    return CustomRoleModel(
      id: json['id'] as String,
      name: json['name'] as String,
      description: json['description'] as String? ?? '',
      permissionIds: json['permission_ids'] != null
          ? List<String>.from(json['permission_ids'] as List)
          : [],
      isSystemRole: json['is_system_role'] as bool? ?? false,
      isActive: json['is_active'] as bool? ?? true,
      userCount: json['user_count'] as int? ?? 0,
      createdBy: json['created_by'] as String,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'description': description,
      'permission_ids': permissionIds,
      'is_system_role': isSystemRole,
      'is_active': isActive,
      'user_count': userCount,
      'created_by': createdBy,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  CustomRoleModel copyWith({
    String? id,
    String? name,
    String? description,
    List<String>? permissionIds,
    bool? isSystemRole,
    bool? isActive,
    int? userCount,
    String? createdBy,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return CustomRoleModel(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      permissionIds: permissionIds ?? this.permissionIds,
      isSystemRole: isSystemRole ?? this.isSystemRole,
      isActive: isActive ?? this.isActive,
      userCount: userCount ?? this.userCount,
      createdBy: createdBy ?? this.createdBy,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  /// Check if role can be deleted
  bool get canBeDeleted => !isSystemRole && userCount == 0;

  /// Check if role can be edited
  bool get canBeEdited => !isSystemRole;
}

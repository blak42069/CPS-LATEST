import 'dart:convert';

/// Model to store tooltip state for a user
class TooltipStateModel {
  final String id;
  final String userId;
  
  /// Set of permission IDs for which tooltips have been shown
  final Set<String> shownTooltipIds;
  
  /// Timestamp when tooltips were last checked for new permissions
  final DateTime lastPermissionCheck;
  
  /// Timestamps for when each tooltip was first shown
  final Map<String, DateTime> tooltipShownDates;
  
  final DateTime createdAt;
  final DateTime updatedAt;

  TooltipStateModel({
    required this.id,
    required this.userId,
    Set<String>? shownTooltipIds,
    DateTime? lastPermissionCheck,
    Map<String, DateTime>? tooltipShownDates,
    DateTime? createdAt,
    DateTime? updatedAt,
  })  : shownTooltipIds = shownTooltipIds ?? {},
        lastPermissionCheck = lastPermissionCheck ?? DateTime.now(),
        tooltipShownDates = tooltipShownDates ?? {},
        createdAt = createdAt ?? DateTime.now(),
        updatedAt = updatedAt ?? DateTime.now();

  /// Convert to database map
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'user_id': userId,
      'shown_tooltip_ids': jsonEncode(shownTooltipIds.toList()),
      'last_permission_check': lastPermissionCheck.toIso8601String(),
      'tooltip_shown_dates': jsonEncode(tooltipShownDates.map(
        (key, value) => MapEntry(key, value.toIso8601String()),
      )),
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  /// Create from database map
  factory TooltipStateModel.fromMap(Map<String, dynamic> map) {
    final shownIds = map['shown_tooltip_ids'] != null
        ? (map['shown_tooltip_ids'] is String
            ? (jsonDecode(map['shown_tooltip_ids'] as String) as List)
                .map((e) => e.toString())
                .toSet()
            : (map['shown_tooltip_ids'] as List)
                .map((e) => e.toString())
                .toSet())
        : <String>{};

    final shownDates = map['tooltip_shown_dates'] != null
        ? (map['tooltip_shown_dates'] is String
            ? (jsonDecode(map['tooltip_shown_dates'] as String)
                    as Map<String, dynamic>)
                .map((key, value) => MapEntry(
                    key, DateTime.parse(value as String)))
            : (map['tooltip_shown_dates'] as Map<String, dynamic>)
                .map((key, value) => MapEntry(
                    key,
                    value is String
                        ? DateTime.parse(value)
                        : DateTime.parse(value.toString()))))
        : <String, DateTime>{};

    return TooltipStateModel(
      id: map['id'] as String,
      userId: map['user_id'] as String,
      shownTooltipIds: shownIds,
      lastPermissionCheck: map['last_permission_check'] != null
          ? DateTime.parse(map['last_permission_check'] as String)
          : DateTime.now(),
      tooltipShownDates: shownDates,
      createdAt: map['created_at'] != null
          ? DateTime.parse(map['created_at'] as String)
          : DateTime.now(),
      updatedAt: map['updated_at'] != null
          ? DateTime.parse(map['updated_at'] as String)
          : DateTime.now(),
    );
  }

  /// Create a copy with updated fields
  TooltipStateModel copyWith({
    String? id,
    String? userId,
    Set<String>? shownTooltipIds,
    DateTime? lastPermissionCheck,
    Map<String, DateTime>? tooltipShownDates,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return TooltipStateModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      shownTooltipIds: shownTooltipIds ?? this.shownTooltipIds,
      lastPermissionCheck: lastPermissionCheck ?? this.lastPermissionCheck,
      tooltipShownDates: tooltipShownDates ?? this.tooltipShownDates,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  /// Check if a tooltip has been shown for a permission
  bool hasShownTooltip(String permissionId) {
    return shownTooltipIds.contains(permissionId);
  }

  /// Mark a tooltip as shown
  TooltipStateModel markTooltipShown(String permissionId) {
    final newShownIds = Set<String>.from(shownTooltipIds)..add(permissionId);
    final newShownDates = Map<String, DateTime>.from(tooltipShownDates)
      ..[permissionId] = DateTime.now();
    
    return copyWith(
      shownTooltipIds: newShownIds,
      tooltipShownDates: newShownDates,
      updatedAt: DateTime.now(),
    );
  }

  /// Get new permissions that haven't had tooltips shown yet
  Set<String> getNewPermissions(Set<String> currentPermissions) {
    return currentPermissions.difference(shownTooltipIds);
  }

  @override
  String toString() {
    return 'TooltipStateModel(userId: $userId, shownCount: ${shownTooltipIds.length})';
  }
}


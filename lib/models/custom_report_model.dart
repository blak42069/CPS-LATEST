/// Model for custom report configuration
class CustomReportModel {
  final String id;
  final String name;
  final String? description;
  final CustomReportConfiguration configuration;
  final String? createdByUserId;
  final bool isShared;
  final DateTime createdAt;
  final DateTime updatedAt;

  CustomReportModel({
    required this.id,
    required this.name,
    this.description,
    required this.configuration,
    this.createdByUserId,
    required this.isShared,
    required this.createdAt,
    required this.updatedAt,
  });

  factory CustomReportModel.fromMap(Map<String, dynamic> map) {
    return CustomReportModel(
      id: map['id'] as String,
      name: map['name'] as String,
      description: map['description'] as String?,
      configuration: CustomReportConfiguration.fromJson(
        map['configuration'] as Map<String, dynamic>,
      ),
      createdByUserId: map['created_by_user_id'] as String?,
      isShared: map['is_shared'] as bool,
      createdAt: DateTime.parse(map['created_at'] as String),
      updatedAt: DateTime.parse(map['updated_at'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'description': description,
      'configuration': configuration.toJson(),
      'created_by_user_id': createdByUserId,
      'is_shared': isShared,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }
}

/// Configuration for a custom report
class CustomReportConfiguration {
  final String dataSource; // 'quotes', 'items', 'clients', 'users'
  final List<ReportField> fields;
  final List<ReportFilter> filters;
  final String? groupBy;
  final List<ReportAggregation> aggregations;
  final ReportOrderBy? orderBy;
  final int? limit;

  CustomReportConfiguration({
    required this.dataSource,
    required this.fields,
    this.filters = const [],
    this.groupBy,
    this.aggregations = const [],
    this.orderBy,
    this.limit,
  });

  factory CustomReportConfiguration.fromJson(Map<String, dynamic> json) {
    return CustomReportConfiguration(
      dataSource: json['dataSource'] as String,
      fields: (json['fields'] as List)
          .map((f) => ReportField.fromJson(f as Map<String, dynamic>))
          .toList(),
      filters:
          (json['filters'] as List?)
              ?.map((f) => ReportFilter.fromJson(f as Map<String, dynamic>))
              .toList() ??
          [],
      groupBy: json['groupBy'] as String?,
      aggregations:
          (json['aggregations'] as List?)
              ?.map(
                (a) => ReportAggregation.fromJson(a as Map<String, dynamic>),
              )
              .toList() ??
          [],
      orderBy: json['orderBy'] != null
          ? ReportOrderBy.fromJson(json['orderBy'] as Map<String, dynamic>)
          : null,
      limit: json['limit'] as int?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'dataSource': dataSource,
      'fields': fields.map((f) => f.toJson()).toList(),
      'filters': filters.map((f) => f.toJson()).toList(),
      'groupBy': groupBy,
      'aggregations': aggregations.map((a) => a.toJson()).toList(),
      'orderBy': orderBy?.toJson(),
      'limit': limit,
    };
  }
}

/// Field to include in report
class ReportField {
  final String name;
  final String displayName;
  final String? alias;

  ReportField({required this.name, required this.displayName, this.alias});

  factory ReportField.fromJson(Map<String, dynamic> json) {
    return ReportField(
      name: json['name'] as String,
      displayName: json['displayName'] as String,
      alias: json['alias'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {'name': name, 'displayName': displayName, 'alias': alias};
  }
}

/// Filter condition for report
class ReportFilter {
  final String field;
  final String
  operator; // 'eq', 'neq', 'gt', 'gte', 'lt', 'lte', 'like', 'in', 'between'
  final dynamic value;
  final dynamic value2; // For 'between' operator

  ReportFilter({
    required this.field,
    required this.operator,
    required this.value,
    this.value2,
  });

  factory ReportFilter.fromJson(Map<String, dynamic> json) {
    return ReportFilter(
      field: json['field'] as String,
      operator: json['operator'] as String,
      value: json['value'],
      value2: json['value2'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'field': field,
      'operator': operator,
      'value': value,
      'value2': value2,
    };
  }

  String get operatorDisplay {
    switch (operator) {
      case 'eq':
        return 'equals';
      case 'neq':
        return 'not equals';
      case 'gt':
        return 'greater than';
      case 'gte':
        return 'greater than or equal';
      case 'lt':
        return 'less than';
      case 'lte':
        return 'less than or equal';
      case 'like':
        return 'contains';
      case 'in':
        return 'in list';
      case 'between':
        return 'between';
      default:
        return operator;
    }
  }
}

/// Aggregation function for report
class ReportAggregation {
  final String field;
  final String function; // 'sum', 'avg', 'count', 'min', 'max'
  final String alias;

  ReportAggregation({
    required this.field,
    required this.function,
    required this.alias,
  });

  factory ReportAggregation.fromJson(Map<String, dynamic> json) {
    return ReportAggregation(
      field: json['field'] as String,
      function: json['function'] as String,
      alias: json['alias'] as String,
    );
  }

  Map<String, dynamic> toJson() {
    return {'field': field, 'function': function, 'alias': alias};
  }
}

/// Order by clause for report
class ReportOrderBy {
  final String field;
  final String direction; // 'asc', 'desc'

  ReportOrderBy({required this.field, required this.direction});

  factory ReportOrderBy.fromJson(Map<String, dynamic> json) {
    return ReportOrderBy(
      field: json['field'] as String,
      direction: json['direction'] as String,
    );
  }

  Map<String, dynamic> toJson() {
    return {'field': field, 'direction': direction};
  }
}

/// Result of executing a custom report
class CustomReportResult {
  final List<String> columns;
  final List<Map<String, dynamic>> rows;
  final int totalRows;

  CustomReportResult({
    required this.columns,
    required this.rows,
    required this.totalRows,
  });

  factory CustomReportResult.fromJson(Map<String, dynamic> json) {
    return CustomReportResult(
      columns: List<String>.from(json['columns'] as List),
      rows: List<Map<String, dynamic>>.from(json['rows'] as List),
      totalRows: json['totalRows'] as int,
    );
  }

  Map<String, dynamic> toJson() {
    return {'columns': columns, 'rows': rows, 'totalRows': totalRows};
  }
}

/// Available data sources for custom reports
class ReportDataSource {
  final String id;
  final String name;
  final String tableName;
  final List<ReportFieldDefinition> availableFields;

  ReportDataSource({
    required this.id,
    required this.name,
    required this.tableName,
    required this.availableFields,
  });
}

/// Field definition for a data source
class ReportFieldDefinition {
  final String name;
  final String displayName;
  final String dataType; // 'string', 'number', 'date', 'boolean'
  final bool isAggregatable;
  final bool isFilterable;
  final bool isGroupable;

  ReportFieldDefinition({
    required this.name,
    required this.displayName,
    required this.dataType,
    this.isAggregatable = false,
    this.isFilterable = true,
    this.isGroupable = false,
  });
}

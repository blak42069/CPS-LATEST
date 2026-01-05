import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/custom_report_model.dart';
import '../models/permission_model_v2.dart';
import '../services/permission_service.dart';
import '../utils/logger.dart';
import '../utils/error_handler.dart';

/// Service for managing custom reports
class CustomReportsService {
  static final Logger _logger = Logger.getLogger('CustomReportsService');
  late final SupabaseClient _supabase;
  final PermissionService _permissionService = PermissionService();

  void _initializeClient() {
    _supabase = Supabase.instance.client;
  }

  Future<void> _ensureInitialized() async {
    _initializeClient();
  }

  /// Get all custom reports for the current user
  Future<List<CustomReportModel>> getAllCustomReports() async {
    return await ErrorHandler.handleAsync(() async {
      await _ensureInitialized();

      // Check permission
      await _permissionService.requirePermission(Permission.viewCustomReports);

      _logger.i('Fetching all custom reports');

      final response = await _supabase
          .from('custom_reports')
          .select()
          .order('created_at', ascending: false);

      final reports = (response as List<dynamic>)
          .map(
            (data) => CustomReportModel.fromMap(data as Map<String, dynamic>),
          )
          .toList();

      _logger.i('Fetched ${reports.length} custom reports');
      return reports;
    }, context: 'Failed to fetch custom reports');
  }

  /// Get shared custom reports
  Future<List<CustomReportModel>> getSharedReports() async {
    return await ErrorHandler.handleAsync(() async {
      await _ensureInitialized();

      // Check permission
      await _permissionService.requirePermission(Permission.viewCustomReports);

      _logger.i('Fetching shared custom reports');

      final response = await _supabase
          .from('custom_reports')
          .select()
          .eq('is_shared', true)
          .order('created_at', ascending: false);

      final reports = (response as List<dynamic>)
          .map(
            (data) => CustomReportModel.fromMap(data as Map<String, dynamic>),
          )
          .toList();

      _logger.i('Fetched ${reports.length} shared reports');
      return reports;
    }, context: 'Failed to fetch shared reports');
  }

  /// Create a new custom report
  Future<CustomReportModel> createCustomReport(
    Map<String, dynamic> data,
  ) async {
    return await ErrorHandler.handleAsync(() async {
      await _ensureInitialized();

      // Check permission
      await _permissionService.requirePermission(
        Permission.createCustomReports,
      );

      _logger.i('Creating new custom report: ${data['name']}');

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

      // Validate configuration
      final config = CustomReportConfiguration.fromJson(
        data['configuration'] as Map<String, dynamic>,
      );
      if (!validateConfiguration(config)) {
        throw Exception('Invalid report configuration');
      }

      // Prepare data
      final reportData = {...data, 'created_by_user_id': userId};

      final response = await _supabase
          .from('custom_reports')
          .insert(reportData)
          .select()
          .single();

      final report = CustomReportModel.fromMap(response);
      _logger.i('Created custom report: ${report.id}');

      return report;
    }, context: 'Failed to create custom report');
  }

  /// Update an existing custom report
  Future<void> updateCustomReport(String id, Map<String, dynamic> data) async {
    return await ErrorHandler.handleAsync(() async {
      await _ensureInitialized();

      // Check permission
      await _permissionService.requirePermission(Permission.editCustomReports);

      _logger.i('Updating custom report: $id');

      // Validate configuration if provided
      if (data.containsKey('configuration')) {
        final config = CustomReportConfiguration.fromJson(
          data['configuration'] as Map<String, dynamic>,
        );
        if (!validateConfiguration(config)) {
          throw Exception('Invalid report configuration');
        }
      }

      data['updated_at'] = DateTime.now().toIso8601String();

      await _supabase.from('custom_reports').update(data).eq('id', id);

      _logger.i('Updated custom report: $id');
    }, context: 'Failed to update custom report');
  }

  /// Delete a custom report
  Future<void> deleteCustomReport(String id) async {
    return await ErrorHandler.handleAsync(() async {
      await _ensureInitialized();

      // Check permission
      await _permissionService.requirePermission(
        Permission.deleteCustomReports,
      );

      _logger.i('Deleting custom report: $id');

      await _supabase.from('custom_reports').delete().eq('id', id);

      _logger.i('Deleted custom report: $id');
    }, context: 'Failed to delete custom report');
  }

  /// Toggle report sharing
  Future<void> toggleReportSharing(String id, bool isShared) async {
    return await ErrorHandler.handleAsync(() async {
      await _ensureInitialized();

      // Check permission
      await _permissionService.requirePermission(Permission.shareCustomReports);

      _logger.i('Toggling report sharing: $id to $isShared');

      await _supabase
          .from('custom_reports')
          .update({
            'is_shared': isShared,
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', id);

      _logger.i('Toggled report sharing: $id');
    }, context: 'Failed to toggle report sharing');
  }

  /// Execute a custom report
  Future<CustomReportResult> executeCustomReport(
    CustomReportModel report,
  ) async {
    return await ErrorHandler.handleAsync(() async {
      await _ensureInitialized();

      // Check permission
      await _permissionService.requirePermission(Permission.runCustomReports);

      _logger.i('Executing custom report: ${report.name}');

      // Build SQL query from configuration
      final query = buildQuery(report.configuration);

      _logger.d('Generated query: $query');

      // Execute query
      final response = await _supabase.rpc<List<dynamic>>(
        'execute_custom_report',
        params: {'query_text': query},
      );

      // Parse results
      final rows = response;
      final columns = rows.isNotEmpty
          ? (rows[0] as Map<String, dynamic>).keys.toList()
          : <String>[];

      final result = CustomReportResult(
        columns: columns,
        rows: rows.map((row) => Map<String, dynamic>.from(row as Map)).toList(),
        totalRows: rows.length,
      );

      _logger.i('Executed custom report: ${result.totalRows} rows returned');

      return result;
    }, context: 'Failed to execute custom report');
  }

  /// Validate report configuration
  bool validateConfiguration(CustomReportConfiguration config) {
    // Check data source
    if (config.dataSource.isEmpty) {
      _logger.w('Data source is required');
      return false;
    }

    // Check fields
    if (config.fields.isEmpty) {
      _logger.w('At least one field is required');
      return false;
    }

    // Validate field names (prevent SQL injection)
    for (final field in config.fields) {
      if (!_isValidIdentifier(field.name)) {
        _logger.w('Invalid field name: ${field.name}');
        return false;
      }
    }

    // Validate filters
    for (final filter in config.filters) {
      if (!_isValidIdentifier(filter.field)) {
        _logger.w('Invalid filter field: ${filter.field}');
        return false;
      }
    }

    // Validate aggregations
    for (final agg in config.aggregations) {
      if (!_isValidIdentifier(agg.field)) {
        _logger.w('Invalid aggregation field: ${agg.field}');
        return false;
      }
      if (![
        'sum',
        'avg',
        'count',
        'min',
        'max',
      ].contains(agg.function.toLowerCase())) {
        _logger.w('Invalid aggregation function: ${agg.function}');
        return false;
      }
    }

    return true;
  }

  /// Build SQL query from configuration
  String buildQuery(CustomReportConfiguration config) {
    final buffer = StringBuffer();

    // SELECT clause
    buffer.write('SELECT ');

    final selectParts = <String>[];

    // Add fields
    for (final field in config.fields) {
      if (field.alias != null && field.alias!.isNotEmpty) {
        selectParts.add('${field.name} AS ${field.alias}');
      } else {
        selectParts.add(field.name);
      }
    }

    // Add aggregations
    for (final agg in config.aggregations) {
      selectParts.add(
        '${agg.function.toUpperCase()}(${agg.field}) AS ${agg.alias}',
      );
    }

    buffer.write(selectParts.join(', '));

    // FROM clause
    buffer.write(' FROM ${config.dataSource}');

    // WHERE clause
    if (config.filters.isNotEmpty) {
      buffer.write(' WHERE ');
      final filterConditions = config.filters
          .map((f) => _buildFilterCondition(f))
          .toList();
      buffer.write(filterConditions.join(' AND '));
    }

    // GROUP BY clause
    if (config.groupBy != null && config.groupBy!.isNotEmpty) {
      buffer.write(' GROUP BY ${config.groupBy}');
    }

    // ORDER BY clause
    if (config.orderBy != null) {
      buffer.write(
        ' ORDER BY ${config.orderBy!.field} ${config.orderBy!.direction.toUpperCase()}',
      );
    }

    // LIMIT clause
    if (config.limit != null && config.limit! > 0) {
      buffer.write(' LIMIT ${config.limit}');
    }

    return buffer.toString();
  }

  /// Build filter condition
  String _buildFilterCondition(ReportFilter filter) {
    final field = filter.field;
    final value = _formatValue(filter.value);

    switch (filter.operator.toLowerCase()) {
      case 'eq':
        return '$field = $value';
      case 'neq':
        return '$field != $value';
      case 'gt':
        return '$field > $value';
      case 'gte':
        return '$field >= $value';
      case 'lt':
        return '$field < $value';
      case 'lte':
        return '$field <= $value';
      case 'like':
        return '$field LIKE \'%${filter.value}%\'';
      case 'in':
        final values = (filter.value as List).map(_formatValue).join(', ');
        return '$field IN ($values)';
      case 'between':
        final value2 = _formatValue(filter.value2);
        return '$field BETWEEN $value AND $value2';
      default:
        return '$field = $value';
    }
  }

  /// Format value for SQL
  String _formatValue(dynamic value) {
    if (value == null) return 'NULL';
    if (value is String) return '\'${value.replaceAll('\'', '\'\'')}\'';
    if (value is DateTime) return '\'${value.toIso8601String()}\'';
    if (value is bool) return value ? 'TRUE' : 'FALSE';
    return value.toString();
  }

  /// Check if identifier is valid (prevent SQL injection)
  bool _isValidIdentifier(String identifier) {
    // Allow alphanumeric, underscore, and dot (for table.column)
    final regex = RegExp(r'^[a-zA-Z_][a-zA-Z0-9_\.]*$');
    return regex.hasMatch(identifier);
  }

  /// Get available data sources
  List<ReportDataSource> getAvailableDataSources() {
    return [
      ReportDataSource(
        id: 'quotes',
        name: 'Quotes & Invoices',
        tableName: 'quotes',
        availableFields: [
          ReportFieldDefinition(
            name: 'id',
            displayName: 'ID',
            dataType: 'string',
          ),
          ReportFieldDefinition(
            name: 'document_number',
            displayName: 'Document Number',
            dataType: 'string',
          ),
          ReportFieldDefinition(
            name: 'document_type',
            displayName: 'Type',
            dataType: 'string',
            isFilterable: true,
            isGroupable: true,
          ),
          ReportFieldDefinition(
            name: 'status',
            displayName: 'Status',
            dataType: 'string',
            isFilterable: true,
            isGroupable: true,
          ),
          ReportFieldDefinition(
            name: 'total',
            displayName: 'Total',
            dataType: 'number',
            isAggregatable: true,
          ),
          ReportFieldDefinition(
            name: 'subtotal',
            displayName: 'Subtotal',
            dataType: 'number',
            isAggregatable: true,
          ),
          ReportFieldDefinition(
            name: 'tax_amount',
            displayName: 'Tax Amount',
            dataType: 'number',
            isAggregatable: true,
          ),
          ReportFieldDefinition(
            name: 'created_at',
            displayName: 'Created Date',
            dataType: 'date',
            isFilterable: true,
            isGroupable: true,
          ),
          ReportFieldDefinition(
            name: 'client_name',
            displayName: 'Client Name',
            dataType: 'string',
            isFilterable: true,
            isGroupable: true,
          ),
          ReportFieldDefinition(
            name: 'created_by_user_name',
            displayName: 'Created By',
            dataType: 'string',
            isFilterable: true,
            isGroupable: true,
          ),
        ],
      ),
      ReportDataSource(
        id: 'items',
        name: 'Items & Products',
        tableName: 'items',
        availableFields: [
          ReportFieldDefinition(
            name: 'id',
            displayName: 'ID',
            dataType: 'string',
          ),
          ReportFieldDefinition(
            name: 'item_code',
            displayName: 'Item Code',
            dataType: 'string',
            isFilterable: true,
          ),
          ReportFieldDefinition(
            name: 'description',
            displayName: 'Description',
            dataType: 'string',
            isFilterable: true,
          ),
          ReportFieldDefinition(
            name: 'category',
            displayName: 'Category',
            dataType: 'string',
            isFilterable: true,
            isGroupable: true,
          ),
          ReportFieldDefinition(
            name: 'unit_price',
            displayName: 'Unit Price',
            dataType: 'number',
            isAggregatable: true,
          ),
          ReportFieldDefinition(
            name: 'quantity',
            displayName: 'Quantity',
            dataType: 'number',
            isAggregatable: true,
          ),
          ReportFieldDefinition(
            name: 'low_stock_threshold',
            displayName: 'Low Stock Threshold',
            dataType: 'number',
          ),
          ReportFieldDefinition(
            name: 'created_at',
            displayName: 'Created Date',
            dataType: 'date',
            isFilterable: true,
          ),
        ],
      ),
      ReportDataSource(
        id: 'clients',
        name: 'Clients',
        tableName: 'clients',
        availableFields: [
          ReportFieldDefinition(
            name: 'id',
            displayName: 'ID',
            dataType: 'string',
          ),
          ReportFieldDefinition(
            name: 'name',
            displayName: 'Name',
            dataType: 'string',
            isFilterable: true,
          ),
          ReportFieldDefinition(
            name: 'email',
            displayName: 'Email',
            dataType: 'string',
            isFilterable: true,
          ),
          ReportFieldDefinition(
            name: 'phone',
            displayName: 'Phone',
            dataType: 'string',
          ),
          ReportFieldDefinition(
            name: 'address',
            displayName: 'Address',
            dataType: 'string',
          ),
          ReportFieldDefinition(
            name: 'city',
            displayName: 'City',
            dataType: 'string',
            isFilterable: true,
            isGroupable: true,
          ),
          ReportFieldDefinition(
            name: 'created_at',
            displayName: 'Created Date',
            dataType: 'date',
            isFilterable: true,
            isGroupable: true,
          ),
          ReportFieldDefinition(
            name: 'is_active',
            displayName: 'Active',
            dataType: 'boolean',
            isFilterable: true,
          ),
        ],
      ),
      ReportDataSource(
        id: 'users',
        name: 'Users',
        tableName: 'users',
        availableFields: [
          ReportFieldDefinition(
            name: 'id',
            displayName: 'ID',
            dataType: 'string',
          ),
          ReportFieldDefinition(
            name: 'first_name',
            displayName: 'First Name',
            dataType: 'string',
            isFilterable: true,
          ),
          ReportFieldDefinition(
            name: 'last_name',
            displayName: 'Last Name',
            dataType: 'string',
            isFilterable: true,
          ),
          ReportFieldDefinition(
            name: 'email',
            displayName: 'Email',
            dataType: 'string',
            isFilterable: true,
          ),
          ReportFieldDefinition(
            name: 'is_admin',
            displayName: 'Is Admin',
            dataType: 'boolean',
            isFilterable: true,
          ),
          ReportFieldDefinition(
            name: 'is_active',
            displayName: 'Active',
            dataType: 'boolean',
            isFilterable: true,
          ),
          ReportFieldDefinition(
            name: 'created_at',
            displayName: 'Created Date',
            dataType: 'date',
            isFilterable: true,
            isGroupable: true,
          ),
        ],
      ),
    ];
  }
}

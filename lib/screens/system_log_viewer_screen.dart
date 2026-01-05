import 'package:flutter/material.dart' hide Border;
import 'package:intl/intl.dart';
import 'package:excel/excel.dart' as excel_pkg;
import 'package:flutter/material.dart' show Border;
import 'package:file_selector/file_selector.dart';
import 'package:fl_chart/fl_chart.dart';
import 'dart:convert';
import 'dart:typed_data';
import '../models/system_log_model.dart';
import '../models/user_model.dart';
import '../services/system_log_service.dart';
import '../services/realtime_service.dart';
import '../services/special_access_service.dart';
import '../utils/constants.dart';
import '../utils/helpers.dart';
import '../widgets/app_drawer.dart';
import '../widgets/custom_card.dart';
import '../widgets/loading_indicator.dart';

/// System Log Viewer Screen
/// Only accessible by Super Admins
/// Displays system activity logs with filtering and search
class SystemLogViewerScreen extends StatefulWidget {
  final UserModel? currentUser;

  const SystemLogViewerScreen({super.key, this.currentUser});

  @override
  State<SystemLogViewerScreen> createState() => _SystemLogViewerScreenState();
}

class _SystemLogViewerScreenState extends State<SystemLogViewerScreen> {
  final SystemLogService _logService = SystemLogService();
  final RealtimeService _realtime = RealtimeService();
  final SpecialAccessService _accessService = SpecialAccessService();
  final TextEditingController _searchController = TextEditingController();

  bool _isLoading = true;
  List<SystemLogModel> _filteredLogs = [];

  String? _selectedLevel;
  String? _selectedCategory;
  DateTime? _startDate;
  DateTime? _endDate;

  final List<String> _logLevels = ['info', 'warning', 'error', 'critical'];
  final List<String> _categories = [
    'auth',
    'quote',
    'item',
    'client',
    'user',
    'system',
    'permission',
    'report',
  ];

  @override
  void initState() {
    super.initState();
    _checkAccessAndLoadLogs();
    _realtime.initialize();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _checkAccessAndLoadLogs() async {
    setState(() => _isLoading = true);

    try {
      final isSuperAdmin = await _accessService.isSuperAdmin();

      if (!isSuperAdmin) {
        if (mounted) {
          Helpers.showErrorSnackbar(context, 'Access denied: Super Admin only');
          Navigator.pop(context);
        }
        return;
      }

      await _loadLogs();
    } catch (e) {
      if (mounted) {
        Helpers.showErrorSnackbar(
          context,
          'Error checking access: ${e.toString()}',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _loadLogs() async {}

  void _applyFilters() {}

  Future<void> _selectDateRange() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      initialDateRange: _startDate != null && _endDate != null
          ? DateTimeRange(start: _startDate!, end: _endDate!)
          : null,
    );

    if (picked != null) {
      setState(() {
        _startDate = picked.start;
        _endDate = picked.end;
      });
      await _loadLogs();
    }
  }

  Future<void> _clearFilters() async {
    setState(() {
      _selectedLevel = null;
      _selectedCategory = null;
      _startDate = null;
      _endDate = null;
      _searchController.clear();
    });
    await _loadLogs();
  }

  Color _getLogLevelColor(String level) {
    switch (level.toLowerCase()) {
      case 'info':
        return Colors.blue;
      case 'warning':
        return Colors.orange;
      case 'error':
        return Colors.red;
      case 'critical':
        return Colors.purple;
      default:
        return Colors.grey;
    }
  }

  IconData _getCategoryIcon(String category) {
    switch (category.toLowerCase()) {
      case 'auth':
        return Icons.login;
      case 'quote':
        return Icons.description;
      case 'item':
        return Icons.inventory;
      case 'client':
        return Icons.business;
      case 'user':
        return Icons.person;
      case 'system':
        return Icons.settings;
      case 'permission':
        return Icons.admin_panel_settings;
      case 'report':
        return Icons.analytics;
      default:
        return Icons.info;
    }
  }

  void _showLogDetails(SystemLogModel log) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.grey[900],
        title: const Text('Log Details', style: TextStyle(color: Colors.white)),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildDetailRow('Level', log.logLevel.toUpperCase()),
              _buildDetailRow('Category', log.category),
              _buildDetailRow('Action', log.action),
              _buildDetailRow('Message', log.message),
              if (log.userName != null) _buildDetailRow('User', log.userName!),
              if (log.entityType != null)
                _buildDetailRow('Entity Type', log.entityType!),
              if (log.entityId != null)
                _buildDetailRow('Entity ID', log.entityId!),
              _buildDetailRow('Time', Helpers.formatDateTime(log.createdAt)),
              if (log.ipAddress != null)
                _buildDetailRow('IP Address', log.ipAddress!),
              if (log.userAgent != null)
                _buildDetailRow('User Agent', log.userAgent!),
              if (log.metadata != null) ...[
                const SizedBox(height: 16),
                const Text(
                  'Metadata:',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.grey[850],
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.orange.withAlpha(128)),
                  ),
                  child: SelectableText(
                    _formatJson(log.metadata!),
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 12,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close', style: TextStyle(color: Colors.orange)),
          ),
        ],
      ),
    );
  }

  String _formatJson(Map<String, dynamic> json) {
    try {
      const encoder = JsonEncoder.withIndent('  ');
      return encoder.convert(json);
    } catch (e) {
      return json.toString();
    }
  }

  Future<void> _exportToExcel() async {
    try {
      setState(() => _isLoading = true);

      // Create Excel workbook
      final excel = excel_pkg.Excel.createExcel();
      final sheet = excel['Logs'];

      // Add headers
      final headers = [
        'Timestamp',
        'Level',
        'Category',
        'Action',
        'Message',
        'User',
        'Entity Type',
        'Entity ID',
        'IP Address',
        'User Agent',
        'Metadata',
      ];

      for (int i = 0; i < headers.length; i++) {
        final cell = sheet.cell(
          excel_pkg.CellIndex.indexByColumnRow(columnIndex: i, rowIndex: 0),
        );
        cell.value = excel_pkg.TextCellValue(headers[i]);
        cell.cellStyle = excel_pkg.CellStyle(
          bold: true,
          backgroundColorHex: excel_pkg.ExcelColor.fromHexString('#FF9800'),
        );
      }

      // Add data rows
      for (int i = 0; i < _filteredLogs.length; i++) {
        final log = _filteredLogs[i];
        final rowIndex = i + 1;

        sheet
            .cell(
              excel_pkg.CellIndex.indexByColumnRow(
                columnIndex: 0,
                rowIndex: rowIndex,
              ),
            )
            .value = excel_pkg.TextCellValue(
          Helpers.formatDateTime(log.createdAt),
        );
        sheet
            .cell(
              excel_pkg.CellIndex.indexByColumnRow(
                columnIndex: 1,
                rowIndex: rowIndex,
              ),
            )
            .value = excel_pkg.TextCellValue(
          log.logLevel.toUpperCase(),
        );
        sheet
            .cell(
              excel_pkg.CellIndex.indexByColumnRow(
                columnIndex: 2,
                rowIndex: rowIndex,
              ),
            )
            .value = excel_pkg.TextCellValue(
          log.category,
        );
        sheet
            .cell(
              excel_pkg.CellIndex.indexByColumnRow(
                columnIndex: 3,
                rowIndex: rowIndex,
              ),
            )
            .value = excel_pkg.TextCellValue(
          log.action,
        );
        sheet
            .cell(
              excel_pkg.CellIndex.indexByColumnRow(
                columnIndex: 4,
                rowIndex: rowIndex,
              ),
            )
            .value = excel_pkg.TextCellValue(
          log.message,
        );
        sheet
            .cell(
              excel_pkg.CellIndex.indexByColumnRow(
                columnIndex: 5,
                rowIndex: rowIndex,
              ),
            )
            .value = excel_pkg.TextCellValue(
          log.userName ?? '',
        );
        sheet
            .cell(
              excel_pkg.CellIndex.indexByColumnRow(
                columnIndex: 6,
                rowIndex: rowIndex,
              ),
            )
            .value = excel_pkg.TextCellValue(
          log.entityType ?? '',
        );
        sheet
            .cell(
              excel_pkg.CellIndex.indexByColumnRow(
                columnIndex: 7,
                rowIndex: rowIndex,
              ),
            )
            .value = excel_pkg.TextCellValue(
          log.entityId ?? '',
        );
        sheet
            .cell(
              excel_pkg.CellIndex.indexByColumnRow(
                columnIndex: 8,
                rowIndex: rowIndex,
              ),
            )
            .value = excel_pkg.TextCellValue(
          log.ipAddress ?? '',
        );
        sheet
            .cell(
              excel_pkg.CellIndex.indexByColumnRow(
                columnIndex: 9,
                rowIndex: rowIndex,
              ),
            )
            .value = excel_pkg.TextCellValue(
          log.userAgent ?? '',
        );
        sheet
            .cell(
              excel_pkg.CellIndex.indexByColumnRow(
                columnIndex: 10,
                rowIndex: rowIndex,
              ),
            )
            .value = excel_pkg.TextCellValue(
          log.metadata?.toString() ?? '',
        );
      }

      // Save file
      final bytes = excel.encode();
      if (bytes != null) {
        final fileName =
            'system_logs_${DateFormat('yyyy-MM-dd_HHmmss').format(DateTime.now())}.xlsx';
        final path = await getSaveLocation(suggestedName: fileName);

        if (path != null) {
          final file = XFile.fromData(
            Uint8List.fromList(bytes),
            name: fileName,
            mimeType:
                'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
          );
          await file.saveTo(path.path);

          if (mounted) {
            Helpers.showSuccessSnackbar(
              context,
              'Logs exported to Excel successfully',
            );
          }
        }
      }
    } catch (e) {
      if (mounted) {
        Helpers.showErrorSnackbar(
          context,
          'Error exporting to Excel: ${e.toString()}',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _exportToCSV() async {
    try {
      setState(() => _isLoading = true);

      // Create CSV content
      final buffer = StringBuffer();

      // Add headers
      buffer.writeln(
        'Timestamp,Level,Category,Action,Message,User,Entity Type,Entity ID,IP Address,User Agent,Metadata',
      );

      // Add data rows
      for (final log in _filteredLogs) {
        buffer.writeln(
          [
            '"${Helpers.formatDateTime(log.createdAt)}"',
            '"${log.logLevel.toUpperCase()}"',
            '"${log.category}"',
            '"${log.action}"',
            '"${log.message.replaceAll('"', '""')}"',
            '"${log.userName ?? ''}"',
            '"${log.entityType ?? ''}"',
            '"${log.entityId ?? ''}"',
            '"${log.ipAddress ?? ''}"',
            '"${log.userAgent ?? ''}"',
            '"${log.metadata?.toString().replaceAll('"', '""') ?? ''}"',
          ].join(','),
        );
      }

      // Save file
      final fileName =
          'system_logs_${DateFormat('yyyy-MM-dd_HHmmss').format(DateTime.now())}.csv';
      final path = await getSaveLocation(suggestedName: fileName);

      if (path != null) {
        final file = XFile.fromData(
          Uint8List.fromList(buffer.toString().codeUnits),
          name: fileName,
          mimeType: 'text/csv',
        );
        await file.saveTo(path.path);

        if (mounted) {
          Helpers.showSuccessSnackbar(
            context,
            'Logs exported to CSV successfully',
          );
        }
      }
    } catch (e) {
      if (mounted) {
        Helpers.showErrorSnackbar(
          context,
          'Error exporting to CSV: ${e.toString()}',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _showExportOptions() {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.grey[900],
        title: const Text('Export Logs', style: TextStyle(color: Colors.white)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.table_chart, color: Colors.green),
              title: const Text(
                'Export to Excel',
                style: TextStyle(color: Colors.white),
              ),
              subtitle: Text(
                '${_filteredLogs.length} logs',
                style: const TextStyle(color: Colors.white70),
              ),
              onTap: () {
                Navigator.pop(context);
                _exportToExcel();
              },
            ),
            ListTile(
              leading: const Icon(Icons.description, color: Colors.blue),
              title: const Text(
                'Export to CSV',
                style: TextStyle(color: Colors.white),
              ),
              subtitle: Text(
                '${_filteredLogs.length} logs',
                style: const TextStyle(color: Colors.white70),
              ),
              onTap: () {
                Navigator.pop(context);
                _exportToCSV();
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel', style: TextStyle(color: Colors.orange)),
          ),
        ],
      ),
    );
  }

  void _showStatistics() async {
    try {
      setState(() => _isLoading = true);

      final stats = await _logService.getLogStatistics(
        startDate: _startDate,
        endDate: _endDate,
      );

      if (!mounted) return;

      setState(() => _isLoading = false);

      showDialog<void>(
        context: context,
        builder: (context) => _LogStatisticsDialog(statistics: stats),
      );
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        Helpers.showErrorSnackbar(
          context,
          'Error loading statistics: ${e.toString()}',
        );
      }
    }
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              '$label:',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                color: Colors.white70,
              ),
            ),
          ),
          Expanded(
            child: SelectableText(
              value,
              style: const TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('System Logs'),
        actions: [
          IconButton(
            icon: const Icon(Icons.bar_chart),
            onPressed: _showStatistics,
            tooltip: 'Statistics',
          ),
          IconButton(
            icon: const Icon(Icons.download),
            onPressed: _showExportOptions,
            tooltip: 'Export',
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadLogs,
            tooltip: 'Refresh',
          ),
          IconButton(
            icon: const Icon(Icons.filter_alt_off),
            onPressed: _clearFilters,
            tooltip: 'Clear Filters',
          ),
        ],
      ),
      drawer: AppDrawer(
        currentScreen: 'system_logs',
        currentUser: widget.currentUser,
      ),
      body: Container(
        decoration: BoxDecoration(
          image: DecorationImage(
            image: AssetImage(AppConstants.coverPath),
            fit: BoxFit.cover,
            colorFilter: ColorFilter.mode(
              Colors.black.withAlpha(179),
              BlendMode.darken,
            ),
          ),
        ),
        child: _isLoading
            ? const Center(child: LoadingIndicator())
            : Column(
                children: [
                  // Filters
                  CustomCard(
                    useGlassmorphism: true,
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        children: [
                          // Search bar
                          TextField(
                            controller: _searchController,
                            style: const TextStyle(color: Colors.white),
                            decoration: InputDecoration(
                              hintText: 'Search logs...',
                              hintStyle: const TextStyle(color: Colors.white70),
                              prefixIcon: const Icon(
                                Icons.search,
                                color: Colors.white70,
                              ),
                              suffixIcon: _searchController.text.isNotEmpty
                                  ? IconButton(
                                      icon: const Icon(
                                        Icons.clear,
                                        color: Colors.white70,
                                      ),
                                      onPressed: () {
                                        _searchController.clear();
                                        _applyFilters();
                                        setState(() {});
                                      },
                                    )
                                  : null,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: const BorderSide(
                                  color: Colors.white30,
                                ),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: const BorderSide(
                                  color: Colors.white30,
                                ),
                              ),
                            ),
                            onChanged: (value) {
                              _applyFilters();
                              setState(() {});
                            },
                          ),
                          const SizedBox(height: 16),
                          // Filter dropdowns
                          Row(
                            children: [
                              Expanded(
                                child: DropdownButtonFormField<String>(
                                  initialValue: _selectedLevel,
                                  decoration: const InputDecoration(
                                    labelText: 'Level',
                                    labelStyle: TextStyle(
                                      color: Colors.white70,
                                    ),
                                    border: OutlineInputBorder(),
                                  ),
                                  dropdownColor: Colors.grey[900],
                                  style: const TextStyle(color: Colors.white),
                                  items: [
                                    const DropdownMenuItem(
                                      value: null,
                                      child: Text('All Levels'),
                                    ),
                                    ..._logLevels.map(
                                      (level) => DropdownMenuItem(
                                        value: level,
                                        child: Text(level.toUpperCase()),
                                      ),
                                    ),
                                  ],
                                  onChanged: (value) {
                                    setState(() => _selectedLevel = value);
                                    _loadLogs();
                                  },
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: DropdownButtonFormField<String>(
                                  initialValue: _selectedCategory,
                                  decoration: const InputDecoration(
                                    labelText: 'Category',
                                    labelStyle: TextStyle(
                                      color: Colors.white70,
                                    ),
                                    border: OutlineInputBorder(),
                                  ),
                                  dropdownColor: Colors.grey[900],
                                  style: const TextStyle(color: Colors.white),
                                  items: [
                                    const DropdownMenuItem(
                                      value: null,
                                      child: Text('All Categories'),
                                    ),
                                    ..._categories.map(
                                      (category) => DropdownMenuItem(
                                        value: category,
                                        child: Text(category.toUpperCase()),
                                      ),
                                    ),
                                  ],
                                  onChanged: (value) {
                                    setState(() => _selectedCategory = value);
                                    _loadLogs();
                                  },
                                ),
                              ),
                              const SizedBox(width: 16),
                              ElevatedButton.icon(
                                onPressed: _selectDateRange,
                                icon: const Icon(Icons.date_range),
                                label: Text(
                                  _startDate != null && _endDate != null
                                      ? '${DateFormat('MMM d').format(_startDate!)} - ${DateFormat('MMM d').format(_endDate!)}'
                                      : 'Date Range',
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  StreamBuilder<List<Map<String, dynamic>>>(
                    stream: _realtime.systemLogsStream(
                      from: _startDate,
                      to: _endDate,
                      level: _selectedLevel,
                    ),
                    builder: (context, snapshot) {
                      final maps = snapshot.data ?? const [];
                      final logs =
                          maps.map((m) => SystemLogModel.fromJson(m)).toList();
                      final searchTerm =
                          _searchController.text.toLowerCase();
                      final filtered = logs.where((log) {
                        if (searchTerm.isNotEmpty) {
                          return log.message
                                  .toLowerCase()
                                  .contains(searchTerm) ||
                              (log.userName
                                      ?.toLowerCase()
                                      .contains(searchTerm) ??
                                  false);
                        }
                        return true;
                      }).toList();
                      _filteredLogs = filtered;
                      return Expanded(
                        child: filtered.isEmpty
                            ? const Center(
                                child: Text(
                                  'No logs found',
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: 16,
                                  ),
                                ),
                              )
                            : Column(
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 16),
                                    child: Text(
                                      '${filtered.length} logs found',
                                      style: const TextStyle(
                                        color: Colors.white70,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Expanded(
                                    child: ListView.builder(
                                      padding: const EdgeInsets.all(16),
                                      itemCount: filtered.length,
                                      itemBuilder: (context, index) {
                                        final log = filtered[index];
                                        return CustomCard(
                                          useGlassmorphism: true,
                                          child: ListTile(
                                            leading: Container(
                                              width: 40,
                                              height: 40,
                                              decoration: BoxDecoration(
                                                color: _getLogLevelColor(
                                                  log.logLevel,
                                                ).withAlpha(51),
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                              ),
                                              child: Icon(
                                                _getCategoryIcon(
                                                  log.category,
                                                ),
                                                color: _getLogLevelColor(
                                                    log.logLevel),
                                              ),
                                            ),
                                            title: Text(
                                              log.message,
                                              style: const TextStyle(
                                                  color: Colors.white),
                                              maxLines: 2,
                                              overflow:
                                                  TextOverflow.ellipsis,
                                            ),
                                            subtitle: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                const SizedBox(height: 4),
                                                Row(
                                                  children: [
                                                    Container(
                                                      padding:
                                                          const EdgeInsets
                                                              .symmetric(
                                                        horizontal: 6,
                                                        vertical: 2,
                                                      ),
                                                      decoration:
                                                          BoxDecoration(
                                                        color:
                                                            _getLogLevelColor(
                                                          log.logLevel,
                                                        ),
                                                        borderRadius:
                                                            BorderRadius
                                                                .circular(4),
                                                      ),
                                                      child: Text(
                                                        log.logLevel
                                                            .toUpperCase(),
                                                        style: const TextStyle(
                                                          color:
                                                              Colors.white,
                                                          fontSize: 10,
                                                          fontWeight:
                                                              FontWeight.bold,
                                                        ),
                                                      ),
                                                    ),
                                                    const SizedBox(width: 8),
                                                    Text(
                                                      log.category
                                                          .toUpperCase(),
                                                      style:
                                                          const TextStyle(
                                                        color:
                                                            Colors.white70,
                                                        fontSize: 12,
                                                      ),
                                                    ),
                                                    if (log.userName != null)
                                                      ...[
                                                        const SizedBox(
                                                            width: 8),
                                                        Text(
                                                          '• ${log.userName}',
                                                          style:
                                                              const TextStyle(
                                                            color:
                                                                Colors.white70,
                                                            fontSize: 12,
                                                          ),
                                                        ),
                                                      ],
                                                  ],
                                                ),
                                                const SizedBox(height: 4),
                                                Text(
                                                  Helpers.formatDateTime(
                                                      log.createdAt),
                                                  style: const TextStyle(
                                                    color: Colors.white54,
                                                    fontSize: 11,
                                                  ),
                                                ),
                                              ],
                                            ),
                                            trailing: IconButton(
                                              icon: const Icon(
                                                Icons.info_outline,
                                                color: Colors.white70,
                                              ),
                                              onPressed: () =>
                                                  _showLogDetails(log),
                                            ),
                                            onTap: () =>
                                                _showLogDetails(log),
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                ],
                              ),
                      );
                    },
                  ),
                ],
              ),
      ),
    );
  }
}

/// Log Statistics Dialog Widget
class _LogStatisticsDialog extends StatelessWidget {
  final Map<String, dynamic> statistics;

  const _LogStatisticsDialog({required this.statistics});

  @override
  Widget build(BuildContext context) {
    final totalLogs = statistics['total_logs'] as int;
    final infoCount = statistics['info_count'] as int;
    final warningCount = statistics['warning_count'] as int;
    final errorCount = statistics['error_count'] as int;
    final criticalCount = statistics['critical_count'] as int;
    final categoryBreakdown =
        statistics['category_breakdown'] as Map<String, int>;

    return Dialog(
      backgroundColor: Colors.grey[900],
      child: Container(
        width: 800,
        padding: const EdgeInsets.all(24),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Log Statistics',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 24),

              // Summary Cards
              Row(
                children: [
                  Expanded(
                    child: _StatCard(
                      title: 'Total Logs',
                      value: totalLogs.toString(),
                      icon: Icons.list_alt,
                      color: Colors.blue,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: _StatCard(
                      title: 'Info',
                      value: infoCount.toString(),
                      icon: Icons.info,
                      color: Colors.blue,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: _StatCard(
                      title: 'Warnings',
                      value: warningCount.toString(),
                      icon: Icons.warning,
                      color: Colors.orange,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: _StatCard(
                      title: 'Errors',
                      value: errorCount.toString(),
                      icon: Icons.error,
                      color: Colors.red,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: _StatCard(
                      title: 'Critical',
                      value: criticalCount.toString(),
                      icon: Icons.crisis_alert,
                      color: Colors.purple,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: _StatCard(
                      title: 'Categories',
                      value: categoryBreakdown.length.toString(),
                      icon: Icons.category,
                      color: Colors.teal,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 32),

              // Log Level Distribution Chart
              const Text(
                'Log Level Distribution',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 250,
                child: totalLogs > 0
                    ? Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: PieChart(
                              PieChartData(
                                sections: [
                                  PieChartSectionData(
                                    value: infoCount.toDouble(),
                                    title: '$infoCount',
                                    color: Colors.blue,
                                    radius: 100,
                                    titleStyle: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white,
                                    ),
                                  ),
                                  PieChartSectionData(
                                    value: warningCount.toDouble(),
                                    title: '$warningCount',
                                    color: Colors.orange,
                                    radius: 100,
                                    titleStyle: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white,
                                    ),
                                  ),
                                  PieChartSectionData(
                                    value: errorCount.toDouble(),
                                    title: '$errorCount',
                                    color: Colors.red,
                                    radius: 100,
                                    titleStyle: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white,
                                    ),
                                  ),
                                  PieChartSectionData(
                                    value: criticalCount.toDouble(),
                                    title: '$criticalCount',
                                    color: Colors.purple,
                                    radius: 100,
                                    titleStyle: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white,
                                    ),
                                  ),
                                ],
                                sectionsSpace: 2,
                                centerSpaceRadius: 40,
                              ),
                            ),
                          ),
                          const SizedBox(width: 32),
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _LegendItem(
                                  color: Colors.blue,
                                  label: 'Info',
                                  value: infoCount,
                                ),
                                const SizedBox(height: 8),
                                _LegendItem(
                                  color: Colors.orange,
                                  label: 'Warning',
                                  value: warningCount,
                                ),
                                const SizedBox(height: 8),
                                _LegendItem(
                                  color: Colors.red,
                                  label: 'Error',
                                  value: errorCount,
                                ),
                                const SizedBox(height: 8),
                                _LegendItem(
                                  color: Colors.purple,
                                  label: 'Critical',
                                  value: criticalCount,
                                ),
                              ],
                            ),
                          ),
                        ],
                      )
                    : const Center(
                        child: Text(
                          'No data available',
                          style: TextStyle(color: Colors.white70),
                        ),
                      ),
              ),
              const SizedBox(height: 32),

              // Category Breakdown
              const Text(
                'Category Breakdown',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 16),
              if (categoryBreakdown.isEmpty)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(16.0),
                    child: Text(
                      'No category data available',
                      style: TextStyle(color: Colors.white70),
                    ),
                  ),
                )
              else
                SizedBox(
                  height: 300,
                  child: BarChart(
                    BarChartData(
                      alignment: BarChartAlignment.spaceAround,
                      maxY:
                          categoryBreakdown.values
                              .reduce((a, b) => a > b ? a : b)
                              .toDouble() *
                          1.2,
                      barTouchData: BarTouchData(
                        enabled: true,
                        touchTooltipData: BarTouchTooltipData(
                          getTooltipColor: (group) => Colors.grey[800]!,
                          getTooltipItem: (group, groupIndex, rod, rodIndex) {
                            return BarTooltipItem(
                              '${categoryBreakdown.keys.elementAt(groupIndex)}\n${rod.toY.toInt()} logs',
                              const TextStyle(color: Colors.white),
                            );
                          },
                        ),
                      ),
                      titlesData: FlTitlesData(
                        show: true,
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            getTitlesWidget: (value, meta) {
                              if (value.toInt() >= 0 &&
                                  value.toInt() < categoryBreakdown.length) {
                                return Padding(
                                  padding: const EdgeInsets.only(top: 8.0),
                                  child: Text(
                                    categoryBreakdown.keys
                                        .elementAt(value.toInt())
                                        .toUpperCase(),
                                    style: const TextStyle(
                                      color: Colors.white70,
                                      fontSize: 10,
                                    ),
                                  ),
                                );
                              }
                              return const Text('');
                            },
                          ),
                        ),
                        leftTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 40,
                            getTitlesWidget: (value, meta) {
                              return Text(
                                value.toInt().toString(),
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 12,
                                ),
                              );
                            },
                          ),
                        ),
                        topTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        rightTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                      ),
                      gridData: FlGridData(
                        show: true,
                        drawVerticalLine: false,
                        getDrawingHorizontalLine: (value) {
                          return FlLine(
                            color: Colors.white.withAlpha(26),
                            strokeWidth: 1,
                          );
                        },
                      ),
                      borderData: FlBorderData(show: false),
                      barGroups: List.generate(
                        categoryBreakdown.length,
                        (index) => BarChartGroupData(
                          x: index,
                          barRods: [
                            BarChartRodData(
                              toY: categoryBreakdown.values
                                  .elementAt(index)
                                  .toDouble(),
                              color: Colors.orange,
                              width: 20,
                              borderRadius: const BorderRadius.only(
                                topLeft: Radius.circular(6),
                                topRight: Radius.circular(6),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
}

/// Stat Card Widget
class _StatCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;

  const _StatCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey[850],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withAlpha(128)),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 32),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            style: const TextStyle(fontSize: 12, color: Colors.white70),
          ),
        ],
      ),
    );
  }
}

/// Legend Item Widget
class _LegendItem extends StatelessWidget {
  final Color color;
  final String label;
  final int value;

  const _LegendItem({
    required this.color,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 16,
          height: 16,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          '$label: $value',
          style: const TextStyle(color: Colors.white, fontSize: 14),
        ),
      ],
    );
  }
}

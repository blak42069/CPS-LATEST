import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/custom_report_model.dart';
import '../services/custom_reports_service.dart';
import '../services/permission_service.dart';
import '../models/permission_model_v2.dart';
import '../utils/helpers.dart';
import '../utils/constants.dart';
import '../widgets/custom_card.dart';
import '../screens/custom_report_builder_screen.dart';
import '../widgets/cps_loading_screen.dart';

class CustomReportsListScreen extends StatefulWidget {
  const CustomReportsListScreen({super.key});

  @override
  State<CustomReportsListScreen> createState() =>
      _CustomReportsListScreenState();
}

class _CustomReportsListScreenState extends State<CustomReportsListScreen>
    with SingleTickerProviderStateMixin {
  final CustomReportsService _service = CustomReportsService();
  final PermissionService _permissionService = PermissionService();

  late TabController _tabController;
  List<CustomReportModel> _myReports = [];
  List<CustomReportModel> _sharedReports = [];
  bool _isLoading = false;
  bool _canCreate = false;
  bool _canEdit = false;
  bool _canDelete = false;
  bool _canShare = false;
  bool _canRun = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _checkPermissions();
    _loadReports();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _checkPermissions() async {
    final canCreate = await _permissionService.hasPermission(
      Permission.createCustomReports,
    );
    final canEdit = await _permissionService.hasPermission(
      Permission.editCustomReports,
    );
    final canDelete = await _permissionService.hasPermission(
      Permission.deleteCustomReports,
    );
    final canShare = await _permissionService.hasPermission(
      Permission.shareCustomReports,
    );
    final canRun = await _permissionService.hasPermission(
      Permission.runCustomReports,
    );

    if (mounted) {
      setState(() {
        _canCreate = canCreate;
        _canEdit = canEdit;
        _canDelete = canDelete;
        _canShare = canShare;
        _canRun = canRun;
      });
    }
  }

  Future<void> _loadReports() async {
    setState(() => _isLoading = true);

    try {
      final myReports = await _service.getAllCustomReports();
      final sharedReports = await _service.getSharedReports();

      if (mounted) {
        setState(() {
          _myReports = myReports;
          _sharedReports = sharedReports;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        Helpers.showErrorSnackbar(context, 'Failed to load reports: $e');
      }
    }
  }

  Future<void> _createReport() async {
    if (!_canCreate) {
      Helpers.showErrorSnackbar(context, 'No permission to create reports');
      return;
    }

    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) => const CustomReportBuilderScreen(),
      ),
    );

    if (result == true) {
      await _loadReports();
    }
  }

  Future<void> _editReport(CustomReportModel report) async {
    if (!_canEdit) {
      Helpers.showErrorSnackbar(context, 'No permission to edit reports');
      return;
    }

    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) => CustomReportBuilderScreen(report: report),
      ),
    );

    if (result == true) {
      await _loadReports();
    }
  }

  Future<void> _deleteReport(CustomReportModel report) async {
    if (!_canDelete) {
      Helpers.showErrorSnackbar(context, 'No permission to delete reports');
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Report'),
        content: Text('Are you sure you want to delete "${report.name}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await _service.deleteCustomReport(report.id);
        if (mounted) {
          Helpers.showSuccessSnackbar(context, 'Report deleted successfully');
          await _loadReports();
        }
      } catch (e) {
        if (mounted) {
          Helpers.showErrorSnackbar(context, 'Failed to delete report: $e');
        }
      }
    }
  }

  Future<void> _toggleSharing(CustomReportModel report) async {
    if (!_canShare) {
      Helpers.showErrorSnackbar(context, 'No permission to share reports');
      return;
    }

    try {
      await _service.toggleReportSharing(report.id, !report.isShared);
      if (mounted) {
        Helpers.showSuccessSnackbar(
          context,
          report.isShared ? 'Report unshared' : 'Report shared',
        );
        await _loadReports();
      }
    } catch (e) {
      if (mounted) {
        Helpers.showErrorSnackbar(context, 'Failed to toggle sharing: $e');
      }
    }
  }

  Future<void> _runReport(CustomReportModel report) async {
    if (!_canRun) {
      Helpers.showErrorSnackbar(context, 'No permission to run reports');
      return;
    }

    try {
      // Show loading dialog
      if (mounted) {
        showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (context) => const Center(
            child: Card(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 16),
                    Text('Running custom report...'),
                  ],
                ),
              ),
            ),
          ),
        );
      }

      final result = await _service.executeCustomReport(report);

      if (mounted) {
        Navigator.pop(context); // Close loading dialog

        // Show results dialog
        showDialog<void>(
          context: context,
          builder: (context) => _buildResultsDialog(report, result),
        );
      }
    } catch (e) {
      if (mounted) {
        Navigator.pop(context); // Close loading dialog
        Helpers.showErrorSnackbar(context, 'Failed to run report: $e');
      }
    }
  }

  Widget _buildResultsDialog(
    CustomReportModel report,
    CustomReportResult result,
  ) {
    return Dialog(
      child: Container(
        width: 800,
        height: 600,
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.table_chart, color: AppConstants.primaryColor),
                const SizedBox(width: 12),
                Text(
                  report.name,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Spacer(),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text('${result.totalRows} rows returned'),
            const SizedBox(height: 16),
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: SingleChildScrollView(
                  child: DataTable(
                    columns: result.columns.map((col) {
                      return DataColumn(label: Text(col));
                    }).toList(),
                    rows: result.rows.map((row) {
                      return DataRow(
                        cells: result.columns.map((col) {
                          return DataCell(Text(row[col]?.toString() ?? ''));
                        }).toList(),
                      );
                    }).toList(),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Custom Reports'),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'My Reports', icon: Icon(Icons.person)),
            Tab(text: 'Shared Reports', icon: Icon(Icons.share)),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadReports,
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: _isLoading
          ? const CPSLoadingScreen()
          : TabBarView(
              controller: _tabController,
              children: [
                _buildReportsList(_myReports, isMyReports: true),
                _buildReportsList(_sharedReports, isMyReports: false),
              ],
            ),
      floatingActionButton: _canCreate
          ? FloatingActionButton.extended(
              onPressed: _createReport,
              icon: const Icon(Icons.add),
              label: const Text('New Report'),
              backgroundColor: AppConstants.primaryColor,
            )
          : null,
    );
  }

  Widget _buildReportsList(
    List<CustomReportModel> reports, {
    required bool isMyReports,
  }) {
    if (reports.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.assessment, size: 80, color: Colors.grey[400]),
            const SizedBox(height: 16),
            Text(
              isMyReports ? 'No Custom Reports' : 'No Shared Reports',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Colors.grey[600],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              isMyReports
                  ? 'Create a custom report to get started'
                  : 'No reports have been shared yet',
              style: TextStyle(color: Colors.grey[600]),
            ),
            if (isMyReports && _canCreate) ...[
              const SizedBox(height: 24),
              ElevatedButton.icon(
                onPressed: _createReport,
                icon: const Icon(Icons.add),
                label: const Text('Create Report'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppConstants.primaryColor,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 12,
                  ),
                ),
              ),
            ],
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadReports,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: reports.length,
        itemBuilder: (context, index) {
          return _buildReportCard(reports[index], isMyReports: isMyReports);
        },
      ),
    );
  }

  Widget _buildReportCard(
    CustomReportModel report, {
    required bool isMyReports,
  }) {
    return CustomCard(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        report.name,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      if (report.description != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          report.description!,
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.grey[400],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (report.isShared)
                  const Chip(
                    label: Text('Shared', style: TextStyle(fontSize: 12)),
                    backgroundColor: Colors.blue,
                    padding: EdgeInsets.symmetric(horizontal: 8),
                  ),
              ],
            ),
            const SizedBox(height: 12),

            // Report info
            Row(
              children: [
                Icon(Icons.storage, size: 16, color: Colors.grey[400]),
                const SizedBox(width: 8),
                Text(
                  'Data Source: ${report.configuration.dataSource}',
                  style: TextStyle(fontSize: 14, color: Colors.grey[400]),
                ),
                const SizedBox(width: 16),
                Icon(Icons.view_column, size: 16, color: Colors.grey[400]),
                const SizedBox(width: 8),
                Text(
                  '${report.configuration.fields.length} fields',
                  style: TextStyle(fontSize: 14, color: Colors.grey[400]),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Created: ${DateFormat('MMM dd, yyyy').format(report.createdAt)}',
              style: TextStyle(fontSize: 12, color: Colors.grey[500]),
            ),
            const SizedBox(height: 16),

            // Action buttons
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (_canRun)
                  TextButton.icon(
                    onPressed: () => _runReport(report),
                    icon: const Icon(Icons.play_arrow),
                    label: const Text('Run'),
                    style: TextButton.styleFrom(
                      foregroundColor: AppConstants.primaryColor,
                    ),
                  ),
                if (isMyReports && _canEdit)
                  TextButton.icon(
                    onPressed: () => _editReport(report),
                    icon: const Icon(Icons.edit),
                    label: const Text('Edit'),
                    style: TextButton.styleFrom(foregroundColor: Colors.blue),
                  ),
                if (isMyReports && _canShare)
                  TextButton.icon(
                    onPressed: () => _toggleSharing(report),
                    icon: Icon(
                      report.isShared ? Icons.share_outlined : Icons.share,
                    ),
                    label: Text(report.isShared ? 'Unshare' : 'Share'),
                    style: TextButton.styleFrom(foregroundColor: Colors.green),
                  ),
                if (isMyReports && _canDelete)
                  TextButton.icon(
                    onPressed: () => _deleteReport(report),
                    icon: const Icon(Icons.delete),
                    label: const Text('Delete'),
                    style: TextButton.styleFrom(foregroundColor: Colors.red),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

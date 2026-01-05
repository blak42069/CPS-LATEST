import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/scheduled_report_model.dart';
import '../services/scheduled_reports_service.dart';
import '../services/permission_service.dart';
import '../models/permission_model_v2.dart';
import '../utils/helpers.dart';
import '../utils/constants.dart';
import '../widgets/custom_card.dart';
import '../widgets/schedule_report_dialog.dart';
import '../widgets/cps_loading_screen.dart';

class ScheduledReportsScreen extends StatefulWidget {
  const ScheduledReportsScreen({super.key});

  @override
  State<ScheduledReportsScreen> createState() => _ScheduledReportsScreenState();
}

class _ScheduledReportsScreenState extends State<ScheduledReportsScreen> {
  final ScheduledReportsService _service = ScheduledReportsService();
  final PermissionService _permissionService = PermissionService();

  List<ScheduledReportModel> _schedules = [];
  bool _isLoading = false;
  bool _canCreate = false;
  bool _canEdit = false;
  bool _canDelete = false;
  bool _canRun = false;

  @override
  void initState() {
    super.initState();
    _checkPermissions();
    _loadSchedules();
  }

  Future<void> _checkPermissions() async {
    final canCreate = await _permissionService.hasPermission(
      Permission.scheduleReports,
    );
    final canEdit = await _permissionService.hasPermission(
      Permission.editScheduledReports,
    );
    final canDelete = await _permissionService.hasPermission(
      Permission.deleteScheduledReports,
    );
    final canRun = await _permissionService.hasPermission(
      Permission.runScheduledReports,
    );

    if (mounted) {
      setState(() {
        _canCreate = canCreate;
        _canEdit = canEdit;
        _canDelete = canDelete;
        _canRun = canRun;
      });
    }
  }

  Future<void> _loadSchedules() async {
    setState(() => _isLoading = true);

    try {
      final schedules = await _service.getAllScheduledReports();

      if (mounted) {
        setState(() {
          _schedules = schedules;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        Helpers.showErrorSnackbar(context, 'Failed to load schedules: $e');
      }
    }
  }

  Future<void> _createSchedule() async {
    if (!_canCreate) {
      Helpers.showErrorSnackbar(context, 'No permission to create schedules');
      return;
    }

    final result = await showDialog<bool>(
      context: context,
      builder: (context) => const ScheduleReportDialog(),
    );

    if (result == true) {
      await _loadSchedules();
    }
  }

  Future<void> _editSchedule(ScheduledReportModel schedule) async {
    if (!_canEdit) {
      Helpers.showErrorSnackbar(context, 'No permission to edit schedules');
      return;
    }

    final result = await showDialog<bool>(
      context: context,
      builder: (context) => ScheduleReportDialog(schedule: schedule),
    );

    if (result == true) {
      await _loadSchedules();
    }
  }

  Future<void> _deleteSchedule(ScheduledReportModel schedule) async {
    if (!_canDelete) {
      Helpers.showErrorSnackbar(context, 'No permission to delete schedules');
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Schedule'),
        content: Text('Are you sure you want to delete "${schedule.name}"?'),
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
        await _service.deleteScheduledReport(schedule.id);
        if (mounted) {
          Helpers.showSuccessSnackbar(context, 'Schedule deleted successfully');
          await _loadSchedules();
        }
      } catch (e) {
        if (mounted) {
          Helpers.showErrorSnackbar(context, 'Failed to delete schedule: $e');
        }
      }
    }
  }

  Future<void> _toggleSchedule(ScheduledReportModel schedule) async {
    if (!_canEdit) {
      Helpers.showErrorSnackbar(context, 'No permission to edit schedules');
      return;
    }

    try {
      await _service.toggleScheduleStatus(schedule.id, !schedule.isActive);
      if (mounted) {
        Helpers.showSuccessSnackbar(
          context,
          schedule.isActive ? 'Schedule disabled' : 'Schedule enabled',
        );
        await _loadSchedules();
      }
    } catch (e) {
      if (mounted) {
        Helpers.showErrorSnackbar(context, 'Failed to toggle schedule: $e');
      }
    }
  }

  Future<void> _runNow(ScheduledReportModel schedule) async {
    if (!_canRun) {
      Helpers.showErrorSnackbar(context, 'No permission to run schedules');
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Run Report Now'),
        content: Text(
          'Run "${schedule.name}" immediately and send to recipients?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppConstants.primaryColor,
              foregroundColor: Colors.white,
            ),
            child: const Text('Run Now'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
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
                      Text('Generating and sending report...'),
                    ],
                  ),
                ),
              ),
            ),
          );
        }

        await _service.executeScheduledReport(schedule);

        if (mounted) {
          Navigator.pop(context); // Close loading dialog
          Helpers.showSuccessSnackbar(
            context,
            'Report generated and sent successfully',
          );
          await _loadSchedules();
        }
      } catch (e) {
        if (mounted) {
          Navigator.pop(context); // Close loading dialog
          Helpers.showErrorSnackbar(context, 'Failed to run report: $e');
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Scheduled Reports'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadSchedules,
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: _isLoading
          ? const CPSLoadingScreen()
          : _schedules.isEmpty
          ? _buildEmptyState()
          : RefreshIndicator(
              onRefresh: _loadSchedules,
              child: ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: _schedules.length,
                itemBuilder: (context, index) {
                  return _buildScheduleCard(_schedules[index]);
                },
              ),
            ),
      floatingActionButton: _canCreate
          ? FloatingActionButton.extended(
              onPressed: _createSchedule,
              icon: const Icon(Icons.add),
              label: const Text('New Schedule'),
              backgroundColor: AppConstants.primaryColor,
            )
          : null,
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.schedule, size: 80, color: Colors.grey[400]),
          const SizedBox(height: 16),
          Text(
            'No Scheduled Reports',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Colors.grey[600],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Create a schedule to automatically generate and email reports',
            style: TextStyle(color: Colors.grey[600]),
            textAlign: TextAlign.center,
          ),
          if (_canCreate) ...[
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: _createSchedule,
              icon: const Icon(Icons.add),
              label: const Text('Create Schedule'),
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

  Widget _buildScheduleCard(ScheduledReportModel schedule) {
    return CustomCard(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header row
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        schedule.name,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        schedule.reportTypeDisplay,
                        style: TextStyle(fontSize: 14, color: Colors.grey[400]),
                      ),
                    ],
                  ),
                ),
                // Active/Inactive toggle
                Switch(
                  value: schedule.isActive,
                  onChanged: _canEdit ? (_) => _toggleSchedule(schedule) : null,
                  activeThumbColor: AppConstants.primaryColor,
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Schedule info
            _buildInfoRow(Icons.repeat, 'Frequency', schedule.frequencyDisplay),
            const SizedBox(height: 8),
            _buildInfoRow(
              Icons.email,
              'Recipients',
              '${schedule.recipients.length} recipient(s)',
            ),
            const SizedBox(height: 8),
            _buildInfoRow(
              Icons.file_present,
              'Format',
              schedule.format.toUpperCase(),
            ),

            if (schedule.lastRunAt != null) ...[
              const SizedBox(height: 8),
              _buildInfoRow(
                Icons.history,
                'Last Run',
                DateFormat('MMM dd, yyyy HH:mm').format(schedule.lastRunAt!),
              ),
            ],

            if (schedule.nextRunAt != null) ...[
              const SizedBox(height: 8),
              _buildInfoRow(
                Icons.schedule,
                'Next Run',
                DateFormat('MMM dd, yyyy HH:mm').format(schedule.nextRunAt!),
              ),
            ],

            const SizedBox(height: 16),

            // Action buttons
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (_canRun)
                  TextButton.icon(
                    onPressed: () => _runNow(schedule),
                    icon: const Icon(Icons.play_arrow),
                    label: const Text('Run Now'),
                    style: TextButton.styleFrom(
                      foregroundColor: AppConstants.primaryColor,
                    ),
                  ),
                if (_canEdit)
                  TextButton.icon(
                    onPressed: () => _editSchedule(schedule),
                    icon: const Icon(Icons.edit),
                    label: const Text('Edit'),
                    style: TextButton.styleFrom(foregroundColor: Colors.blue),
                  ),
                if (_canDelete)
                  TextButton.icon(
                    onPressed: () => _deleteSchedule(schedule),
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

  Widget _buildInfoRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 16, color: Colors.grey[400]),
        const SizedBox(width: 8),
        Text(
          '$label: ',
          style: TextStyle(fontSize: 14, color: Colors.grey[400]),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(fontSize: 14, color: Colors.white),
          ),
        ),
      ],
    );
  }
}

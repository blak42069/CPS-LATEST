import 'package:flutter/material.dart';
import '../models/scheduled_report_model.dart';
import '../services/scheduled_reports_service.dart';
import '../utils/helpers.dart';
import '../utils/constants.dart';

class ScheduleReportDialog extends StatefulWidget {
  final ScheduledReportModel? schedule;

  const ScheduleReportDialog({super.key, this.schedule});

  @override
  State<ScheduleReportDialog> createState() => _ScheduleReportDialogState();
}

class _ScheduleReportDialogState extends State<ScheduleReportDialog> {
  final _formKey = GlobalKey<FormState>();
  final ScheduledReportsService _service = ScheduledReportsService();

  late TextEditingController _nameController;
  late TextEditingController _recipientController;

  String _reportType = 'sales';
  String _frequency = 'daily';
  int _dayOfWeek = 1; // Monday
  int _dayOfMonth = 1;
  TimeOfDay _timeOfDay = const TimeOfDay(hour: 9, minute: 0);
  List<String> _recipients = [];
  String _format = 'excel';
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();

    _nameController = TextEditingController(text: widget.schedule?.name ?? '');
    _recipientController = TextEditingController();

    if (widget.schedule != null) {
      _reportType = widget.schedule!.reportType;
      _frequency = widget.schedule!.frequency;
      _dayOfWeek = widget.schedule!.dayOfWeek ?? 1;
      _dayOfMonth = widget.schedule!.dayOfMonth ?? 1;
      _recipients = List.from(widget.schedule!.recipients);
      _format = widget.schedule!.format;

      // Parse time
      final timeParts = widget.schedule!.timeOfDay.split(':');
      _timeOfDay = TimeOfDay(
        hour: int.parse(timeParts[0]),
        minute: int.parse(timeParts[1]),
      );
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _recipientController.dispose();
    super.dispose();
  }

  Future<void> _selectTime() async {
    final time = await showTimePicker(
      context: context,
      initialTime: _timeOfDay,
    );

    if (time != null) {
      setState(() {
        _timeOfDay = time;
      });
    }
  }

  void _addRecipient() {
    final email = _recipientController.text.trim();

    if (email.isEmpty) return;

    if (!Helpers.isValidEmail(email)) {
      Helpers.showErrorSnackbar(context, 'Invalid email address');
      return;
    }

    if (_recipients.contains(email)) {
      Helpers.showErrorSnackbar(context, 'Email already added');
      return;
    }

    setState(() {
      _recipients.add(email);
      _recipientController.clear();
    });
  }

  void _removeRecipient(String email) {
    setState(() {
      _recipients.remove(email);
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    if (_recipients.isEmpty) {
      Helpers.showErrorSnackbar(context, 'Add at least one recipient');
      return;
    }

    setState(() => _isLoading = true);

    try {
      final data = {
        'name': _nameController.text.trim(),
        'report_type': _reportType,
        'frequency': _frequency,
        'day_of_week': _frequency == 'weekly' ? _dayOfWeek : null,
        'day_of_month': _frequency == 'monthly' ? _dayOfMonth : null,
        'time_of_day':
            '${_timeOfDay.hour.toString().padLeft(2, '0')}:${_timeOfDay.minute.toString().padLeft(2, '0')}',
        'recipients': _recipients,
        'format': _format,
        'parameters': <String, dynamic>{},
        'is_active': true,
      };

      if (widget.schedule == null) {
        await _service.createScheduledReport(data);
      } else {
        await _service.updateScheduledReport(widget.schedule!.id, data);
      }

      if (mounted) {
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        Helpers.showErrorSnackbar(context, 'Failed to save schedule: $e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      child: Container(
        width: 600,
        constraints: const BoxConstraints(maxHeight: 700),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppConstants.primaryColor,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(4),
                  topRight: Radius.circular(4),
                ),
              ),
              child: Row(
                children: [
                  const Icon(Icons.schedule, color: Colors.white),
                  const SizedBox(width: 12),
                  Text(
                    widget.schedule == null
                        ? 'Create Schedule'
                        : 'Edit Schedule',
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),

            // Content
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Name
                      TextFormField(
                        controller: _nameController,
                        decoration: const InputDecoration(
                          labelText: 'Schedule Name',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.label),
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Name is required';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),

                      // Report Type
                      DropdownButtonFormField<String>(
                        initialValue: _reportType,
                        decoration: const InputDecoration(
                          labelText: 'Report Type',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.assessment),
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'sales',
                            child: Text('Sales Report'),
                          ),
                          DropdownMenuItem(
                            value: 'conversion',
                            child: Text('Quote Conversion'),
                          ),
                          DropdownMenuItem(
                            value: 'revenue',
                            child: Text('Revenue Report'),
                          ),
                          DropdownMenuItem(
                            value: 'clients',
                            child: Text('Client Statistics'),
                          ),
                          DropdownMenuItem(
                            value: 'items',
                            child: Text('Item Performance'),
                          ),
                          DropdownMenuItem(
                            value: 'inventory',
                            child: Text('Inventory Report'),
                          ),
                          DropdownMenuItem(
                            value: 'user_activity',
                            child: Text('User Activity'),
                          ),
                          DropdownMenuItem(
                            value: 'user_performance',
                            child: Text('User Performance'),
                          ),
                        ],
                        onChanged: (value) {
                          setState(() {
                            _reportType = value!;
                          });
                        },
                      ),
                      const SizedBox(height: 16),

                      // Frequency
                      DropdownButtonFormField<String>(
                        initialValue: _frequency,
                        decoration: const InputDecoration(
                          labelText: 'Frequency',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.repeat),
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'daily',
                            child: Text('Daily'),
                          ),
                          DropdownMenuItem(
                            value: 'weekly',
                            child: Text('Weekly'),
                          ),
                          DropdownMenuItem(
                            value: 'monthly',
                            child: Text('Monthly'),
                          ),
                        ],
                        onChanged: (value) {
                          setState(() {
                            _frequency = value!;
                          });
                        },
                      ),
                      const SizedBox(height: 16),

                      // Day of Week (for weekly)
                      if (_frequency == 'weekly')
                        DropdownButtonFormField<int>(
                          initialValue: _dayOfWeek,
                          decoration: const InputDecoration(
                            labelText: 'Day of Week',
                            border: OutlineInputBorder(),
                            prefixIcon: Icon(Icons.calendar_today),
                          ),
                          items: const [
                            DropdownMenuItem(value: 0, child: Text('Sunday')),
                            DropdownMenuItem(value: 1, child: Text('Monday')),
                            DropdownMenuItem(value: 2, child: Text('Tuesday')),
                            DropdownMenuItem(
                              value: 3,
                              child: Text('Wednesday'),
                            ),
                            DropdownMenuItem(value: 4, child: Text('Thursday')),
                            DropdownMenuItem(value: 5, child: Text('Friday')),
                            DropdownMenuItem(value: 6, child: Text('Saturday')),
                          ],
                          onChanged: (value) {
                            setState(() {
                              _dayOfWeek = value!;
                            });
                          },
                        ),

                      // Day of Month (for monthly)
                      if (_frequency == 'monthly')
                        DropdownButtonFormField<int>(
                          initialValue: _dayOfMonth,
                          decoration: const InputDecoration(
                            labelText: 'Day of Month',
                            border: OutlineInputBorder(),
                            prefixIcon: Icon(Icons.calendar_month),
                          ),
                          items: List.generate(31, (index) {
                            final day = index + 1;
                            return DropdownMenuItem(
                              value: day,
                              child: Text('Day $day'),
                            );
                          }),
                          onChanged: (value) {
                            setState(() {
                              _dayOfMonth = value!;
                            });
                          },
                        ),

                      if (_frequency == 'weekly' || _frequency == 'monthly')
                        const SizedBox(height: 16),

                      // Time of Day
                      InkWell(
                        onTap: _selectTime,
                        child: InputDecorator(
                          decoration: const InputDecoration(
                            labelText: 'Time of Day',
                            border: OutlineInputBorder(),
                            prefixIcon: Icon(Icons.access_time),
                          ),
                          child: Text(
                            _timeOfDay.format(context),
                            style: const TextStyle(fontSize: 16),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Format
                      DropdownButtonFormField<String>(
                        initialValue: _format,
                        decoration: const InputDecoration(
                          labelText: 'Export Format',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.file_present),
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'excel',
                            child: Text('Excel'),
                          ),
                          DropdownMenuItem(value: 'pdf', child: Text('PDF')),
                          DropdownMenuItem(
                            value: 'both',
                            child: Text('Both (Excel & PDF)'),
                          ),
                        ],
                        onChanged: (value) {
                          setState(() {
                            _format = value!;
                          });
                        },
                      ),
                      const SizedBox(height: 16),

                      // Recipients
                      const Text(
                        'Recipients',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _recipientController,
                              decoration: const InputDecoration(
                                labelText: 'Email Address',
                                border: OutlineInputBorder(),
                                prefixIcon: Icon(Icons.email),
                              ),
                              keyboardType: TextInputType.emailAddress,
                              onSubmitted: (_) => _addRecipient(),
                            ),
                          ),
                          const SizedBox(width: 8),
                          ElevatedButton.icon(
                            onPressed: _addRecipient,
                            icon: const Icon(Icons.add),
                            label: const Text('Add'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppConstants.primaryColor,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 20,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),

                      // Recipients list
                      if (_recipients.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            border: Border.all(color: Colors.grey[700]!),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: _recipients.map((email) {
                              return Chip(
                                label: Text(email),
                                deleteIcon: const Icon(Icons.close, size: 18),
                                onDeleted: () => _removeRecipient(email),
                                backgroundColor: AppConstants.primaryColor
                                    .withValues(alpha: 0.2 * 255),
                              );
                            }).toList(),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),

            // Footer
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: Colors.grey[800]!)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: _isLoading ? null : () => Navigator.pop(context),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton.icon(
                    onPressed: _isLoading ? null : _save,
                    icon: _isLoading
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.save),
                    label: Text(widget.schedule == null ? 'Create' : 'Update'),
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
              ),
            ),
          ],
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/document_number_audit_model.dart';
import '../services/document_number_management_service.dart';
import '../services/permission_service.dart';
import '../services/auth_service.dart';
import '../models/permission_model_v2.dart';
import '../widgets/base_scaffold.dart';
import 'package:intl/intl.dart';
import '../widgets/cps_loading_screen.dart';

/// Screen for managing document numbers and viewing audit trail
/// Super Admin only - for error corrections
class DocumentNumberManagementScreen extends StatefulWidget {
  const DocumentNumberManagementScreen({super.key});

  @override
  State<DocumentNumberManagementScreen> createState() =>
      _DocumentNumberManagementScreenState();
}

class _DocumentNumberManagementScreenState
    extends State<DocumentNumberManagementScreen> {
  final _service = DocumentNumberManagementService();
  final _permissionService = PermissionService();
  final _authService = AuthService();

  bool _isLoading = true;
  bool _canEdit = false;
  List<DocumentCounter> _counters = [];
  List<DocumentNumberAudit> _auditTrail = [];
  Map<String, int> _documentCounts = {};
  Map<String, dynamic> _auditStats = {};

  String? _selectedDocumentType;

  @override
  void initState() {
    super.initState();
    _checkPermissions();
  }

  Future<void> _checkPermissions() async {
    final canView = await _permissionService.hasPermission(
      Permission.viewDocumentNumbers,
    );

    if (!canView) {
      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'You do not have permission to view document numbers',
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
      return;
    }

    final canEdit = await _permissionService.hasPermission(
      Permission.editDocumentNumbers,
    );

    setState(() {
      _canEdit = canEdit;
    });

    await _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);

    try {
      // Ensure audit table exists
      await _service.ensureAuditTableExists();

      // Load all data in parallel
      final results = await Future.wait([
        _service.getDocumentCounters(),
        _service.getAuditTrail(documentType: _selectedDocumentType),
        _service.getDocumentCounts(),
        _service.getAuditStatistics(),
      ]);

      setState(() {
        _counters = results[0] as List<DocumentCounter>;
        _auditTrail = results[1] as List<DocumentNumberAudit>;
        _documentCounts = results[2] as Map<String, int>;
        _auditStats = results[3] as Map<String, dynamic>;
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading data: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _showEditDialog(DocumentCounter counter) {
    if (!_canEdit) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('You do not have permission to edit document numbers'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final formKey = GlobalKey<FormState>();
    final newNumberController = TextEditingController(
      text: counter.lastNumber.toString(),
    );
    final reasonController = TextEditingController();

    final totalDocs = _documentCounts[counter.documentType] ?? 0;
    final suggestedNumber = _service.getSuggestedNextNumber(totalDocs);

    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.grey[900],
        title: Row(
          children: [
            const Icon(Icons.edit, color: Colors.orange),
            const SizedBox(width: 8),
            Text(
              'Edit ${counter.documentTypeDisplay} Counter',
              style: const TextStyle(color: Colors.white),
            ),
          ],
        ),
        content: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Current info
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.grey[850],
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildInfoRow(
                        'Current Number:',
                        counter.lastNumber.toString(),
                      ),
                      _buildInfoRow(
                        'Next Number:',
                        counter.nextNumber.toString(),
                      ),
                      _buildInfoRow('Total Documents:', totalDocs.toString()),
                      _buildInfoRow(
                        'Suggested Safe Number:',
                        suggestedNumber.toString(),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Warning
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.orange.withValues(alpha: 0.1),
                    border: Border.all(color: Colors.orange),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.warning, color: Colors.orange, size: 20),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Changing document numbers can cause duplicates. Use with caution!',
                          style: TextStyle(color: Colors.orange, fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // New number input
                TextFormField(
                  controller: newNumberController,
                  decoration: const InputDecoration(
                    labelText: 'New Counter Value',
                    hintText: 'Enter new counter value',
                    border: OutlineInputBorder(),
                    labelStyle: TextStyle(color: Colors.white70),
                    hintStyle: TextStyle(color: Colors.white38),
                  ),
                  style: const TextStyle(color: Colors.white),
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Please enter a number';
                    }
                    final number = int.tryParse(value);
                    if (number == null) {
                      return 'Please enter a valid number';
                    }
                    final error = _service.validateNumberChange(
                      currentNumber: counter.lastNumber,
                      newNumber: number,
                      totalDocuments: totalDocs,
                    );
                    return error;
                  },
                ),
                const SizedBox(height: 16),

                // Reason input
                TextFormField(
                  controller: reasonController,
                  decoration: const InputDecoration(
                    labelText: 'Reason for Change',
                    hintText: 'Enter reason (required)',
                    border: OutlineInputBorder(),
                    labelStyle: TextStyle(color: Colors.white70),
                    hintStyle: TextStyle(color: Colors.white38),
                  ),
                  style: const TextStyle(color: Colors.white),
                  maxLines: 3,
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Please enter a reason';
                    }
                    if (value.trim().length < 10) {
                      return 'Reason must be at least 10 characters';
                    }
                    return null;
                  },
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (formKey.currentState!.validate()) {
                Navigator.of(context).pop();
                await _updateCounter(
                  counter.documentType,
                  int.parse(newNumberController.text),
                  reasonController.text.trim(),
                );
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
            child: const Text('Update'),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(color: Colors.white70, fontSize: 13),
          ),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _updateCounter(
    String documentType,
    int newNumber,
    String reason,
  ) async {
    try {
      final user = await _authService.getCurrentUser();
      if (user == null) {
        throw Exception('User not found');
      }

      await _service.updateDocumentCounter(
        documentType: documentType,
        newNumber: newNumber,
        userId: user.id,
        userName: '${user.firstName} ${user.lastName}',
        reason: reason,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Document counter updated successfully'),
            backgroundColor: Colors.green,
          ),
        );
      }

      await _loadData();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error updating counter: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _showAuditDetails(DocumentNumberAudit audit) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.grey[900],
        title: const Row(
          children: [
            Icon(Icons.info_outline, color: Colors.blue),
            SizedBox(width: 8),
            Text('Audit Entry Details', style: TextStyle(color: Colors.white)),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildDetailRow('Document Type:', audit.documentTypeDisplay),
              _buildDetailRow('Old Number:', audit.oldNumber.toString()),
              _buildDetailRow('New Number:', audit.newNumber.toString()),
              _buildDetailRow(
                'Difference:',
                '${audit.newNumber - audit.oldNumber > 0 ? '+' : ''}${audit.newNumber - audit.oldNumber}',
              ),
              _buildDetailRow('Changed By:', audit.changedByName),
              _buildDetailRow(
                'Changed At:',
                DateFormat('dd MMM yyyy HH:mm').format(audit.changedAt),
              ),
              const Divider(color: Colors.white24),
              const Text(
                'Reason:',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                audit.reason,
                style: const TextStyle(color: Colors.white, fontSize: 13),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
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
              label,
              style: const TextStyle(color: Colors.white70, fontSize: 13),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(color: Colors.white, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BaseScaffold(
      title: 'Document Number Management',
      body: _isLoading
          ? const CPSLoadingScreen()
          : RefreshIndicator(
              onRefresh: _loadData,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Important Notice
                    _buildFormatNotice(),
                    const SizedBox(height: 24),

                    // Statistics Cards
                    _buildStatisticsSection(),
                    const SizedBox(height: 24),

                    // Document Counters
                    _buildCountersSection(),
                    const SizedBox(height: 24),

                    // Audit Trail
                    _buildAuditTrailSection(),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildFormatNotice() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.blue.withValues(alpha: 0.1),
        border: Border.all(color: Colors.blue),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.info_outline, color: Colors.blue, size: 24),
              SizedBox(width: 12),
              Text(
                'Document Number Format (FIXED)',
                style: TextStyle(
                  color: Colors.blue,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Text(
            'The document numbering format is FIXED and cannot be changed:',
            style: TextStyle(color: Colors.white70, fontSize: 13),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.grey[850],
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Quote Format: QT#XXXX-(dd-mm-yy)_CCXXXX',
                  style: TextStyle(
                    color: Colors.orange,
                    fontSize: 13,
                    fontFamily: 'monospace',
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Invoice Format: INV#XXXX-(dd-mm-yy)_CCXXXX',
                  style: TextStyle(
                    color: Colors.green,
                    fontSize: 13,
                    fontFamily: 'monospace',
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(height: 12),
                Text(
                  'Example: QT#0042-(15-11-25)_JO0003',
                  style: TextStyle(color: Colors.white, fontSize: 13),
                ),
                SizedBox(height: 8),
                Text(
                  '• QT# = Quote prefix (fixed)',
                  style: TextStyle(color: Colors.white70, fontSize: 12),
                ),
                Text(
                  '• 0042 = Sequential counter (you can edit this)',
                  style: TextStyle(color: Colors.white70, fontSize: 12),
                ),
                Text(
                  '• (15-11-25) = Date (auto-generated)',
                  style: TextStyle(color: Colors.white70, fontSize: 12),
                ),
                Text(
                  '• JO0003 = Client code (auto-generated)',
                  style: TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'This screen allows you to manage ONLY the sequential counter portion for error corrections.',
            style: TextStyle(
              color: Colors.blue,
              fontSize: 12,
              fontStyle: FontStyle.italic,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatisticsSection() {
    final totalChanges = _auditStats['total'] ?? 0;
    final quoteChanges = _auditStats['quote_changes'] ?? 0;
    final invoiceChanges = _auditStats['invoice_changes'] ?? 0;
    final lastChange = _auditStats['last_change'] as DateTime?;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Statistics',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _buildStatCard(
                'Total Changes',
                totalChanges.toString(),
                Icons.edit,
                Colors.blue,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildStatCard(
                'Quote Changes',
                quoteChanges.toString(),
                Icons.description,
                Colors.orange,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _buildStatCard(
                'Invoice Changes',
                invoiceChanges.toString(),
                Icons.receipt,
                Colors.green,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildStatCard(
                'Last Change',
                lastChange != null
                    ? DateFormat('dd MMM yyyy').format(lastChange)
                    : 'Never',
                Icons.schedule,
                Colors.purple,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildStatCard(
    String label,
    String value,
    IconData icon,
    Color color,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey[850],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCountersSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Document Counters',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 12),
        ..._counters.map((counter) => _buildCounterCard(counter)),
      ],
    );
  }

  Widget _buildCounterCard(DocumentCounter counter) {
    final totalDocs = _documentCounts[counter.documentType] ?? 0;
    final isOutOfSync = counter.lastNumber != totalDocs;

    return Card(
      color: Colors.grey[850],
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  counter.documentType == 'quote'
                      ? Icons.description
                      : Icons.receipt,
                  color: counter.documentType == 'quote'
                      ? Colors.orange
                      : Colors.green,
                  size: 32,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        counter.documentTypeDisplay,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        'Prefix: ${counter.prefix}',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                if (_canEdit)
                  IconButton(
                    icon: const Icon(Icons.edit, color: Colors.orange),
                    onPressed: () => _showEditDialog(counter),
                    tooltip: 'Edit Counter',
                  ),
              ],
            ),
            const SizedBox(height: 12),
            const Divider(color: Colors.white24),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _buildCounterInfo(
                    'Current Number',
                    counter.lastNumber.toString(),
                  ),
                ),
                Expanded(
                  child: _buildCounterInfo(
                    'Next Number',
                    counter.nextNumber.toString(),
                  ),
                ),
                Expanded(
                  child: _buildCounterInfo(
                    'Total Documents',
                    totalDocs.toString(),
                  ),
                ),
              ],
            ),
            if (isOutOfSync) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.orange.withValues(alpha: 0.1),
                  border: Border.all(color: Colors.orange),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.warning, color: Colors.orange, size: 16),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Counter is out of sync with total documents',
                        style: TextStyle(color: Colors.orange, fontSize: 12),
                      ),
                    ),
                    if (_canEdit)
                      TextButton(
                        onPressed: () =>
                            _resetCounterToDocCount(counter.documentType),
                        child: const Text(
                          'Fix',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 8),
            Text(
              'Last updated: ${DateFormat('dd MMM yyyy HH:mm').format(counter.updatedAt)}',
              style: const TextStyle(color: Colors.white54, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCounterInfo(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(color: Colors.white70, fontSize: 12),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  Future<void> _resetCounterToDocCount(String documentType) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.grey[900],
        title: const Text(
          'Reset Counter?',
          style: TextStyle(color: Colors.white),
        ),
        content: const Text(
          'This will reset the counter to match the total number of documents created. This is a safe operation.',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
            child: const Text('Reset'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        final user = await _authService.getCurrentUser();
        if (user == null) throw Exception('User not found');

        await _service.resetCounterToDocumentCount(
          documentType: documentType,
          userId: user.id,
          userName: '${user.firstName} ${user.lastName}',
        );

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Counter reset successfully'),
              backgroundColor: Colors.green,
            ),
          );
        }

        await _loadData();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error resetting counter: $e'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  Widget _buildAuditTrailSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Audit Trail',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ),
            DropdownButton<String?>(
              value: _selectedDocumentType,
              hint: const Text(
                'All Types',
                style: TextStyle(color: Colors.white70),
              ),
              dropdownColor: Colors.grey[850],
              style: const TextStyle(color: Colors.white),
              items: [
                const DropdownMenuItem(value: null, child: Text('All Types')),
                ..._counters.map(
                  (counter) => DropdownMenuItem(
                    value: counter.documentType,
                    child: Text(counter.documentTypeDisplay),
                  ),
                ),
              ],
              onChanged: (value) {
                setState(() {
                  _selectedDocumentType = value;
                });
                _loadData();
              },
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (_auditTrail.isEmpty)
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.grey[850],
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Center(
              child: Column(
                children: [
                  Icon(Icons.history, color: Colors.white38, size: 48),
                  SizedBox(height: 8),
                  Text(
                    'No audit entries found',
                    style: TextStyle(color: Colors.white70),
                  ),
                ],
              ),
            ),
          )
        else
          ..._auditTrail.map((audit) => _buildAuditCard(audit)),
      ],
    );
  }

  Widget _buildAuditCard(DocumentNumberAudit audit) {
    final isIncrease = audit.newNumber > audit.oldNumber;
    final difference = audit.newNumber - audit.oldNumber;

    return Card(
      color: Colors.grey[850],
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: () => _showAuditDetails(audit),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    audit.documentType == 'quote'
                        ? Icons.description
                        : Icons.receipt,
                    color: audit.documentType == 'quote'
                        ? Colors.orange
                        : Colors.green,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    audit.documentTypeDisplay,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: isIncrease
                          ? Colors.green.withValues(alpha: 0.2)
                          : Colors.red.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      '${isIncrease ? '+' : ''}$difference',
                      style: TextStyle(
                        color: isIncrease ? Colors.green : Colors.red,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                audit.changeDescription,
                style: const TextStyle(color: Colors.white70, fontSize: 13),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(Icons.person, color: Colors.white54, size: 14),
                  const SizedBox(width: 4),
                  Text(
                    audit.changedByName,
                    style: const TextStyle(color: Colors.white54, fontSize: 12),
                  ),
                  const SizedBox(width: 16),
                  const Icon(Icons.schedule, color: Colors.white54, size: 14),
                  const SizedBox(width: 4),
                  Text(
                    DateFormat('dd MMM yyyy HH:mm').format(audit.changedAt),
                    style: const TextStyle(color: Colors.white54, fontSize: 12),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Reason: ${audit.reason}',
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 12,
                  fontStyle: FontStyle.italic,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

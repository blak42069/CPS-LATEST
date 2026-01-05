import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/quote_version_comparison.dart';
import '../models/quote_model.dart';
import '../services/quote_version_service.dart';
import '../utils/constants.dart';
import '../utils/helpers.dart';
import '../widgets/cps_loading_screen.dart';

class QuoteVersionComparisonScreen extends StatefulWidget {
  final String versionId1;
  final String versionId2;

  const QuoteVersionComparisonScreen({
    super.key,
    required this.versionId1,
    required this.versionId2,
  });

  @override
  State<QuoteVersionComparisonScreen> createState() =>
      _QuoteVersionComparisonScreenState();
}

class _QuoteVersionComparisonScreenState
    extends State<QuoteVersionComparisonScreen> {
  final QuoteVersionService _versionService = QuoteVersionService();
  bool _isLoading = true;
  QuoteVersionComparison? _comparison;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadComparison();
  }

  Future<void> _loadComparison() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final comparison = await _versionService.compareVersions(
        widget.versionId1,
        widget.versionId2,
      );
      setState(() {
        _comparison = comparison;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage = 'Error comparing versions: ${e.toString()}';
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Compare Versions'),
        backgroundColor: AppConstants.primaryColor,
      ),
      body: _isLoading
          ? const CPSLoadingScreen()
          : _errorMessage != null
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.error_outline, size: 64, color: Colors.red),
                  const SizedBox(height: 16),
                  Text(
                    _errorMessage!,
                    style: const TextStyle(color: Colors.red),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: _loadComparison,
                    child: const Text('Retry'),
                  ),
                ],
              ),
            )
          : _comparison == null
          ? const Center(child: Text('No comparison data available'))
          : _buildComparisonView(),
    );
  }

  Widget _buildComparisonView() {
    final comparison = _comparison!;

    return Column(
      children: [
        // Header showing version info
        Container(
          padding: const EdgeInsets.all(16),
          color: Colors.grey[200],
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Version ${comparison.version1.versionNumber}',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      DateFormat(
                        'dd/MM/yyyy HH:mm',
                      ).format(comparison.version1.createdAt),
                      style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                    ),
                    Text(
                      'By: ${comparison.version1.createdByUserName}',
                      style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.arrow_forward, color: AppConstants.primaryColor),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Version ${comparison.version2.versionNumber}',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      DateFormat(
                        'dd/MM/yyyy HH:mm',
                      ).format(comparison.version2.createdAt),
                      style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                    ),
                    Text(
                      'By: ${comparison.version2.createdByUserName}',
                      style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        // Changes summary
        Container(
          padding: const EdgeInsets.all(16),
          color: comparison.hasChanges ? Colors.orange[50] : Colors.green[50],
          child: Row(
            children: [
              Icon(
                comparison.hasChanges
                    ? Icons.change_circle
                    : Icons.check_circle,
                color: comparison.hasChanges ? Colors.orange : Colors.green,
              ),
              const SizedBox(width: 12),
              Text(
                comparison.hasChanges
                    ? '${comparison.changeCount} change${comparison.changeCount == 1 ? '' : 's'} detected'
                    : 'No changes detected',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: comparison.hasChanges
                      ? Colors.orange[900]
                      : Colors.green[900],
                ),
              ),
            ],
          ),
        ),

        // List of changes
        Expanded(
          child: comparison.hasChanges
              ? ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: comparison.changes.length,
                  itemBuilder: (context, index) {
                    final change = comparison.changes[index];
                    return _buildChangeCard(change);
                  },
                )
              : const Center(
                  child: Text(
                    'These versions are identical',
                    style: TextStyle(fontSize: 16, color: Colors.grey),
                  ),
                ),
        ),
      ],
    );
  }

  Widget _buildChangeCard(FieldChange change) {
    if (change.type == FieldChangeType.items) {
      return _buildItemsChangeCard(change.oldValue as ItemsChange);
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  _getIconForChangeType(change.type),
                  size: 20,
                  color: AppConstants.primaryColor,
                ),
                const SizedBox(width: 8),
                Text(
                  change.displayName,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Old Value',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey[600],
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.red[50],
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: Colors.red[200]!),
                        ),
                        child: Text(
                          change.oldValue?.toString() ?? '(empty)',
                          style: TextStyle(
                            color: Colors.red[900],
                            decoration: TextDecoration.lineThrough,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                const Icon(Icons.arrow_forward, color: Colors.grey),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'New Value',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey[600],
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.green[50],
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: Colors.green[200]!),
                        ),
                        child: Text(
                          change.newValue?.toString() ?? '(empty)',
                          style: TextStyle(
                            color: Colors.green[900],
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildItemsChangeCard(ItemsChange itemsChange) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.list_alt,
                  size: 20,
                  color: AppConstants.primaryColor,
                ),
                const SizedBox(width: 8),
                const Text(
                  'Items',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                const Spacer(),
                Text(
                  '${itemsChange.changeCount} change${itemsChange.changeCount == 1 ? '' : 's'}',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey[600],
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            if (itemsChange.addedItems.isNotEmpty) ...[
              const SizedBox(height: 16),
              _buildItemsSection(
                'Added Items',
                itemsChange.addedItems,
                Colors.green,
              ),
            ],
            if (itemsChange.removedItems.isNotEmpty) ...[
              const SizedBox(height: 16),
              _buildItemsSection(
                'Removed Items',
                itemsChange.removedItems,
                Colors.red,
              ),
            ],
            if (itemsChange.modifiedItems.isNotEmpty) ...[
              const SizedBox(height: 16),
              _buildModifiedItemsSection(itemsChange.modifiedItems),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildItemsSection(
    String title,
    List<QuoteItemModel> items,
    MaterialColor color,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: color.shade900,
          ),
        ),
        const SizedBox(height: 8),
        ...items.map(
          (item) => Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.shade50,
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: color.shade200),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${item.itemCode} - ${item.description}',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: color.shade900,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Qty: ${item.quantity} × ${Helpers.formatCurrency(item.unitPrice)} = ${Helpers.formatCurrency(item.total)}',
                  style: TextStyle(fontSize: 12, color: color.shade700),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildModifiedItemsSection(List<ItemFieldChange> modifiedItems) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Modified Items',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: Colors.orange[900],
          ),
        ),
        const SizedBox(height: 8),
        ...modifiedItems.map(
          (itemChange) => Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.orange[50],
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: Colors.orange[200]!),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  itemChange.newItem.itemCode,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.orange[900],
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Changed: ${itemChange.changedFields.join(', ')}',
                  style: TextStyle(fontSize: 12, color: Colors.orange[700]),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  IconData _getIconForChangeType(FieldChangeType type) {
    switch (type) {
      case FieldChangeType.text:
        return Icons.text_fields;
      case FieldChangeType.number:
        return Icons.numbers;
      case FieldChangeType.date:
        return Icons.calendar_today;
      case FieldChangeType.boolean:
        return Icons.toggle_on;
      case FieldChangeType.items:
        return Icons.list_alt;
    }
  }
}

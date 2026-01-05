import 'package:flutter/material.dart';
import '../services/item_request_service.dart';
import '../utils/constants.dart';
import '../utils/helpers.dart';
import '../widgets/loading_indicator.dart';
import 'package:intl/intl.dart';

class ItemRequestsScreen extends StatefulWidget {
  const ItemRequestsScreen({super.key});

  @override
  State<ItemRequestsScreen> createState() => _ItemRequestsScreenState();
}

class _ItemRequestsScreenState extends State<ItemRequestsScreen> {
  final ItemRequestService _itemRequestService = ItemRequestService();
  bool _isLoading = true;
  String? _errorMessage;
  List<Map<String, dynamic>> _itemRequests = [];

  @override
  void initState() {
    super.initState();
    _loadItemRequests();
  }

  Future<void> _loadItemRequests() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final requests = await _itemRequestService.getAllItemRequests();
      if (mounted) {
        setState(() {
          _itemRequests = requests;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.toString();
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _approveRequest(String notificationId, Map<String, dynamic> itemData) async {
    setState(() {
      _isLoading = true;
    });

    try {
      await _itemRequestService.approveItemRequest(notificationId, itemData);
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
        Helpers.showSuccessSnackbar(
          context,
          'Item request approved and added to database',
        );
        _loadItemRequests(); // Refresh list
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
        Helpers.showErrorSnackbar(
          context,
          'Error approving request: ${e.toString()}',
        );
      }
    }
  }

  Future<void> _rejectRequest(String notificationId) async {
    setState(() {
      _isLoading = true;
    });

    try {
      await _itemRequestService.rejectItemRequest(notificationId);
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
        Helpers.showInfoSnackbar(context, 'Item request rejected');
        _loadItemRequests(); // Refresh list
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
        Helpers.showErrorSnackbar(
          context,
          'Error rejecting request: ${e.toString()}',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading && _itemRequests.isEmpty) {
      return const LoadingIndicator(message: 'Loading item requests...');
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Item Requests'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadItemRequests,
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: _errorMessage != null
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.error_outline,
                    size: 64,
                    color: Theme.of(context).colorScheme.error,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Error loading item requests',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _errorMessage!,
                    style: Theme.of(context).textTheme.bodyMedium,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    onPressed: _loadItemRequests,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Retry'),
                  ),
                ],
              ),
            )
          : _itemRequests.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.inventory_2_outlined,
                        size: 64,
                        color: Theme.of(context)
                            .colorScheme
                            .onSurface
                            .withValues(alpha: 0.4),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'No item requests',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurface
                                  .withValues(alpha: 0.6),
                            ),
                      ),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _loadItemRequests,
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _itemRequests.length,
                    itemBuilder: (context, index) {
                      final request = _itemRequests[index];
                      return _buildRequestCard(context, request);
                    },
                  ),
                ),
    );
  }

  Widget _buildRequestCard(BuildContext context, Map<String, dynamic> request) {
    final itemData = request['item_data'] as Map<String, dynamic>;
    final requesterName = request['requester_name'] as String? ?? 'Unknown';
    final createdAt = request['created_at'] as String?;
    final isRead = request['is_read'] as bool? ?? false;

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: isRead ? 1 : 4,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.inventory_2,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Item Request from $requesterName',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                ),
                if (!isRead)
                  Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      color: Colors.blue,
                      shape: BoxShape.circle,
                    ),
                  ),
              ],
            ),
            if (createdAt != null) ...[
              const SizedBox(height: 8),
              Text(
                'Requested: ${_formatDate(createdAt)}',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context)
                          .colorScheme
                          .onSurface
                          .withValues(alpha: 0.6),
                    ),
              ),
            ],
            const Divider(height: 24),
            _buildItemDetailRow('Supplier Code', itemData['supplier_code'] as String? ?? ''),
            _buildItemDetailRow('Supplier Name', itemData['supplier_name'] as String? ?? ''),
            _buildItemDetailRow('Description', itemData['description'] as String? ?? ''),
            _buildItemDetailRow(
              'Unit Price',
              'R ${(itemData['unit_price'] as num?)?.toStringAsFixed(2) ?? '0.00'}',
            ),
            if (itemData['model_number'] != null)
              _buildItemDetailRow('Model Number', itemData['model_number'] as String),
            if (itemData['manufacturer_url'] != null)
              _buildItemDetailRow('Manufacturer URL', itemData['manufacturer_url'] as String),
            _buildItemDetailRow(
              'Stock Status',
              (itemData['in_stock_with_us'] as bool? ?? false)
                  ? 'In Stock With Us'
                  : ((itemData['in_stock_with_supplier'] as bool? ?? false)
                      ? 'In Stock With Supplier'
                      : 'Not in Stock'),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                ElevatedButton.icon(
                  onPressed: () => _rejectRequest(request['notification_id'] as String),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppConstants.errorColor,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 12,
                    ),
                  ),
                  icon: const Icon(Icons.close, size: 18),
                  label: const Text(
                    'Reject',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                ElevatedButton.icon(
                  onPressed: () => _approveRequest(
                    request['notification_id'] as String,
                    itemData,
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppConstants.successColor,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 12,
                    ),
                  ),
                  icon: const Icon(Icons.check, size: 18),
                  label: const Text(
                    'Approve',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildItemDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              '$label:',
              style: const TextStyle(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: Text(value),
          ),
        ],
      ),
    );
  }

  String _formatDate(String? dateString) {
    if (dateString == null) return 'Unknown';
    try {
      final date = DateTime.parse(dateString);
      return DateFormat('MMM dd, yyyy HH:mm').format(date);
    } catch (e) {
      return dateString;
    }
  }
}


import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../models/quote_model.dart';
import '../models/quote_version_model.dart';
import '../services/quote_version_service.dart';
import '../services/quote_service.dart';
import '../services/auth_service.dart';
import '../utils/constants.dart';
import '../utils/helpers.dart';
import '../utils/logger.dart';
import '../widgets/loading_indicator.dart';
import 'quote_version_comparison_screen.dart';

class QuoteVersionHistoryScreen extends StatefulWidget {
  final QuoteModel quote;

  const QuoteVersionHistoryScreen({super.key, required this.quote});

  @override
  State<QuoteVersionHistoryScreen> createState() =>
      _QuoteVersionHistoryScreenState();
}

class _QuoteVersionHistoryScreenState extends State<QuoteVersionHistoryScreen> {
  final QuoteVersionService _versionService = QuoteVersionService();
  static final Logger _logger = Logger.getLogger('QuoteVersionHistoryScreen');
  bool _isLoading = true;
  List<QuoteVersionModel> _versions = [];
  String? _errorMessage;
  bool _isCompareMode = false;
  final Set<String> _selectedVersionIds = {};

  @override
  void initState() {
    super.initState();
    _loadVersions();
  }

  Future<void> _loadVersions() async {
    final authService = Provider.of<AuthService>(context, listen: false);
    final quoteService = Provider.of<QuoteService>(context, listen: false);

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final versions = await _versionService.getVersionsForQuote(
        widget.quote.id,
      );

      // If no versions exist, create an initial version from the current quote
      if (versions.isEmpty) {
        try {
          final currentUser = await authService.getCurrentUser();

          if (currentUser != null) {
            // Reload quote to ensure we have the latest data
            final currentQuote = await quoteService.getQuoteById(
              widget.quote.id,
            );
            if (currentQuote != null) {
              await quoteService.createVersionForExistingQuote(
                quoteId: currentQuote.id,
                createdByUserName: currentUser.fullName,
                createdByUserId: currentUser.id,
                changeDescription: 'Initial quote version (backfilled)',
              );

              // Reload versions after creating
              final updatedVersions = await _versionService.getVersionsForQuote(
                widget.quote.id,
              );

              if (!mounted) return;
              setState(() {
                _versions = updatedVersions;
                _isLoading = false;
              });
              return;
            }
          }
        } catch (e) {
          // If creating version fails, just show empty list
          _logger.w('Failed to create initial version: $e');
        }
      }

      if (!mounted) return;
      setState(() {
        _versions = versions;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Error loading versions: ${e.toString()}';
        _isLoading = false;
      });
    }
  }

  Future<void> _restoreVersion(QuoteVersionModel version) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Restore Version'),
        content: Text(
          'Are you sure you want to restore version ${version.versionNumber}?\n\n'
          'This will create a new version with the data from version ${version.versionNumber}.',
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
            ),
            child: const Text('Restore'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      setState(() => _isLoading = true);

      // Get services before async call
      late final AuthService authService;
      late final QuoteService quoteService;

      if (mounted) {
        authService = Provider.of<AuthService>(context, listen: false);
        quoteService = Provider.of<QuoteService>(context, listen: false);
      } else {
        return;
      }

      final currentUser = await authService.getCurrentUser();

      if (currentUser == null) {
        throw Exception('User not logged in');
      }

      // Convert version to quote and update
      final restoredQuote = version.toQuote();

      await quoteService.updateQuoteWithVersion(
        quote: restoredQuote,
        updatedByUserName: currentUser.fullName,
        updatedByUserId: currentUser.id, // Pass user ID
        changeDescription: 'Restored from version ${version.versionNumber}',
      );

      if (mounted) {
        Helpers.showSuccessSnackbar(
          context,
          'Version ${version.versionNumber} restored successfully',
        );
        Navigator.pop(
          context,
          true,
        ); // Return true to indicate quote was updated
      }
    } catch (e) {
      if (mounted) {
        Helpers.showErrorSnackbar(
          context,
          'Error restoring version: ${e.toString()}',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _viewVersionDetails(QuoteVersionModel version) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Version ${version.versionNumber} Details'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildDetailRow(
                'Created',
                DateFormat('dd/MM/yyyy HH:mm').format(version.createdAt),
              ),
              _buildDetailRow('Created By', version.createdByUserName),
              _buildDetailRow('Change', version.changeDescription),
              const Divider(height: 24),
              _buildDetailRow('Client', version.clientName),
              _buildDetailRow('Document Type', version.documentType),
              _buildDetailRow(
                'Sub Total',
                Helpers.formatCurrency(version.subTotal),
              ),
              _buildDetailRow(
                'Discount',
                Helpers.formatCurrency(version.discount),
              ),
              _buildDetailRow('VAT', Helpers.formatCurrency(version.vat)),
              _buildDetailRow('Total', Helpers.formatCurrency(version.total)),
              const Divider(height: 24),
              const Text(
                'Items:',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
              const SizedBox(height: 8),
              ...version.items.map(
                (item) => Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    '• ${item.description} (${item.quantity} x ${Helpers.formatCurrency(item.unitPrice)})',
                    style: const TextStyle(fontSize: 14),
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _restoreVersion(version);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppConstants.primaryColor,
            ),
            child: const Text('Restore This Version'),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              '$label:',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }

  void _toggleCompareMode() {
    setState(() {
      _isCompareMode = !_isCompareMode;
      _selectedVersionIds.clear();
    });
  }

  void _compareSelectedVersions() {
    if (_selectedVersionIds.length != 2) {
      Helpers.showErrorSnackbar(
        context,
        'Please select exactly 2 versions to compare',
      );
      return;
    }

    final versionIds = _selectedVersionIds.toList();
    Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (context) => QuoteVersionComparisonScreen(
          versionId1: versionIds[0],
          versionId2: versionIds[1],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _isCompareMode
              ? 'Select 2 Versions (${_selectedVersionIds.length}/2)'
              : 'Version History - ${widget.quote.docNumber}',
        ),
        actions: [
          if (_isCompareMode) ...[
            IconButton(
              icon: const Icon(Icons.check),
              onPressed: _selectedVersionIds.length == 2
                  ? _compareSelectedVersions
                  : null,
              tooltip: 'Compare',
            ),
            IconButton(
              icon: const Icon(Icons.close),
              onPressed: _toggleCompareMode,
              tooltip: 'Cancel',
            ),
          ] else ...[
            if (_versions.length >= 2)
              IconButton(
                icon: const Icon(Icons.compare_arrows),
                onPressed: _toggleCompareMode,
                tooltip: 'Compare Versions',
              ),
            IconButton(
              icon: const Icon(Icons.refresh),
              onPressed: _loadVersions,
              tooltip: 'Refresh',
            ),
          ],
        ],
      ),
      body: _isLoading
          ? const LoadingIndicator(message: 'Loading versions...')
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
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: _loadVersions,
                    child: const Text('Retry'),
                  ),
                ],
              ),
            )
          : _versions.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.history, size: 64, color: Colors.grey[400]),
                  const SizedBox(height: 16),
                  Text(
                    'No version history yet',
                    style: TextStyle(fontSize: 18, color: Colors.grey[600]),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Versions will appear here when the quote is updated',
                    style: TextStyle(fontSize: 14, color: Colors.grey[500]),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _versions.length,
              itemBuilder: (context, index) {
                final version = _versions[index];
                final isSelected = _selectedVersionIds.contains(version.id);

                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  color: isSelected
                      ? AppConstants.primaryColor.withValues(alpha: 0.1)
                      : null,
                  child: ListTile(
                    leading: _isCompareMode
                        ? Checkbox(
                            value: isSelected,
                            onChanged: (value) {
                              setState(() {
                                if (value == true) {
                                  if (_selectedVersionIds.length < 2) {
                                    _selectedVersionIds.add(version.id);
                                  }
                                } else {
                                  _selectedVersionIds.remove(version.id);
                                }
                              });
                            },
                          )
                        : CircleAvatar(
                            backgroundColor: AppConstants.primaryColor,
                            child: Text(
                              'V${version.versionNumber}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                    title: Text(
                      version.changeDescription,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 4),
                        Text('By: ${version.createdByUserName}'),
                        Text(
                          DateFormat(
                            'dd/MM/yyyy HH:mm',
                          ).format(version.createdAt),
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey[600],
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Sub Total: ${Helpers.formatCurrency(version.subTotal)}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Discount: ${Helpers.formatCurrency(version.discount)}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'VAT: ${Helpers.formatCurrency(version.vat)}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                        Text(
                          'Total: ${Helpers.formatCurrency(version.total)}',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                            color: AppConstants.primaryColor,
                          ),
                        ),
                      ],
                    ),
                    trailing: _isCompareMode
                        ? null
                        : Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.visibility),
                                onPressed: () => _viewVersionDetails(version),
                                tooltip: 'View Details',
                              ),
                              IconButton(
                                icon: const Icon(Icons.restore),
                                onPressed: () => _restoreVersion(version),
                                tooltip: 'Restore',
                                color: AppConstants.primaryColor,
                              ),
                            ],
                          ),
                    isThreeLine: true,
                    onTap: _isCompareMode
                        ? () {
                            setState(() {
                              if (isSelected) {
                                _selectedVersionIds.remove(version.id);
                              } else if (_selectedVersionIds.length < 2) {
                                _selectedVersionIds.add(version.id);
                              }
                            });
                          }
                        : null,
                  ),
                );
              },
            ),
    );
  }
}

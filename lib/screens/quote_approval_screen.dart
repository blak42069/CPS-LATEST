import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/quote_model.dart';
import '../models/permission_model_v2.dart';
import '../services/quote_service.dart';
import '../services/pdf_service.dart';
import '../services/permission_service.dart';
import '../services/auth_service.dart';
import '../utils/helpers.dart';
import '../widgets/custom_card.dart';
import '../widgets/custom_button.dart';
import '../widgets/loading_indicator.dart';
import 'edit_quote_screen.dart';

/// Screen for super admins to approve or reject quotes
class QuoteApprovalScreen extends StatefulWidget {
  final QuoteModel quote;

  const QuoteApprovalScreen({
    super.key,
    required this.quote,
  });

  @override
  State<QuoteApprovalScreen> createState() => _QuoteApprovalScreenState();
}

class _QuoteApprovalScreenState extends State<QuoteApprovalScreen> {
  final PermissionService _permissionService = PermissionService();
  final AuthService _authService = AuthService();
  
  bool _isLoading = false;
  bool _canApprove = false;
  bool _canReject = false;
  bool _hasEdited = false;
  QuoteModel? _editedQuote;
  final TextEditingController _rejectionReasonController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _checkPermissions();
  }

  @override
  void dispose() {
    _rejectionReasonController.dispose();
    super.dispose();
  }

  Future<void> _checkPermissions() async {
    try {
      final user = await _authService.getCurrentUser();
      if (user != null) {
        _permissionService.setCurrentUser(user);
        await _permissionService.loadAndCachePermissions();
        
        final canApprove = await _permissionService.hasPermission(
          Permission.approveQuote,
        );
        final canReject = await _permissionService.hasPermission(
          Permission.rejectQuote,
        );
        if (mounted) {
          setState(() {
            _canApprove = canApprove;
            _canReject = canReject;
          });
        }
      }
    } catch (e) {
      if (mounted) {
        Helpers.showErrorSnackbar(
          context,
          'Error checking permissions: ${e.toString()}',
        );
      }
    }
  }

  Future<void> _generatePdf() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final pdfService = Provider.of<PdfService>(context, listen: false);
      final quoteService = Provider.of<QuoteService>(context, listen: false);

      // Reload quote from database to ensure we have the latest data
      final reloadedQuote = await quoteService.getQuoteById(widget.quote.id);
      if (!mounted) return;

      if (reloadedQuote == null) {
        throw Exception('Quote not found');
      }

      await pdfService.printDocument(reloadedQuote, context);
    } catch (e) {
      if (mounted) {
        Helpers.showErrorSnackbar(
          context,
          'Error generating PDF: ${e.toString()}',
        );
      }
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _savePdf() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final pdfService = Provider.of<PdfService>(context, listen: false);
      final quoteService = Provider.of<QuoteService>(context, listen: false);

      // Reload quote from database to ensure we have the latest data
      final reloadedQuote = await quoteService.getQuoteById(widget.quote.id);
      if (reloadedQuote == null) {
        throw Exception('Quote not found');
      }

      await pdfService.saveDocument(reloadedQuote);
      
      if (mounted) {
        Helpers.showSuccessSnackbar(context, 'PDF downloaded successfully');
      }
    } catch (e) {
      if (mounted) {
        Helpers.showErrorSnackbar(context, 'Error saving PDF: ${e.toString()}');
      }
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _editQuote() async {
    final quoteService = Provider.of<QuoteService>(context, listen: false);
    final quoteId = widget.quote.id;

    final updatedQuote = await Navigator.push<QuoteModel>(
      context,
      MaterialPageRoute<QuoteModel>(
        builder: (context) => EditQuoteScreen(quote: widget.quote),
      ),
    );

    if (!mounted) return;
    
    if (updatedQuote != null) {
      // Reload quote from database to get latest data
      final reloadedQuote = await quoteService.getQuoteById(quoteId);
      if (mounted && reloadedQuote != null) {
        setState(() {
          _hasEdited = true;
          _editedQuote = reloadedQuote;
        });
        Helpers.showSuccessSnackbar(
          context,
          'Quote updated. You can now approve it.',
        );
      }
    } else {
      // Reload quote from database to get latest data
      final reloadedQuote = await quoteService.getQuoteById(quoteId);
      if (mounted && reloadedQuote != null) {
        setState(() {
          _editedQuote = reloadedQuote;
        });
      }
    }
  }

  Future<void> _approveQuote() async {
    if (!_canApprove) {
      Helpers.showErrorSnackbar(context, 'No permission to approve quotes');
      return;
    }

    // Get Provider before any async operations
    final quoteService = Provider.of<QuoteService>(context, listen: false);

    // If quote was edited, show confirmation
    if (_hasEdited) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Approve Edited Quote'),
          content: const Text(
            'You have edited this quote. Approving will save your changes and notify the creator.\n\n'
            'Do you want to proceed?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Approve'),
            ),
          ],
        ),
      );

      if (confirmed != true) return;
    }

    if (!mounted) return;

    setState(() {
      _isLoading = true;
    });
    
    try {
      final updatedQuote = await quoteService.approveQuote(widget.quote.id);

      if (mounted) {
        Helpers.showSuccessSnackbar(
          context,
          'Quote approved successfully. Creator has been notified.',
        );
        Navigator.of(context).pop(updatedQuote);
      }
    } catch (e) {
      if (mounted) {
        Helpers.showErrorSnackbar(
          context,
          'Error approving quote: ${e.toString()}',
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _rejectQuote() async {
    if (!_canReject) {
      Helpers.showErrorSnackbar(context, 'No permission to reject quotes');
      return;
    }

    // If quote was edited, cannot reject
    if (_hasEdited) {
      Helpers.showErrorSnackbar(
        context,
        'Cannot reject a quote after editing it. Please approve it instead.',
      );
      return;
    }

    // Get Provider before any async operations
    final quoteService = Provider.of<QuoteService>(context, listen: false);

    // Show rejection dialog with reason field
    String? rejectionReason;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Reject Quote'),
        content: StatefulBuilder(
          builder: (context, setState) {
            return SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Quote: ${widget.quote.docNumber}\n'
                    'Client: ${widget.quote.clientName}\n\n'
                    'Please provide a reason for rejecting this quote and explain what needs to be changed:',
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    decoration: const InputDecoration(
                      labelText: 'Rejection Reason *',
                      hintText: 'Enter reason for rejection and what needs to be changed...',
                      border: OutlineInputBorder(),
                    ),
                    maxLines: 5,
                    onChanged: (value) {
                      setState(() {
                        rejectionReason = value;
                      });
                    },
                  ),
                ],
              ),
            );
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (rejectionReason != null && rejectionReason!.trim().isNotEmpty) {
                Navigator.of(context).pop(true);
              }
            },
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            child: const Text('Reject'),
          ),
        ],
      ),
    );

    if (confirmed != true || rejectionReason == null || rejectionReason!.trim().isEmpty) {
      if (mounted && confirmed == true) {
        Helpers.showErrorSnackbar(context, 'Rejection reason is required');
      }
      return;
    }

    if (!mounted) return;

    setState(() {
      _isLoading = true;
    });
    
    try {
      final updatedQuote = await quoteService.rejectQuote(
        widget.quote.id,
        reason: rejectionReason!.trim(),
      );

      if (mounted) {
        Helpers.showSuccessSnackbar(
          context,
          'Quote rejected. Creator has been notified with the reason.',
        );
        Navigator.of(context).pop(updatedQuote);
      }
    } catch (e) {
      if (mounted) {
        Helpers.showErrorSnackbar(
          context,
          'Error rejecting quote: ${e.toString()}',
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final quote = _editedQuote ?? widget.quote;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Approve/Reject Quote'),
        actions: [
          IconButton(
            icon: const Icon(Icons.download),
            onPressed: _savePdf,
            tooltip: 'Download PDF',
          ),
          IconButton(
            icon: const Icon(Icons.print),
            onPressed: _generatePdf,
            tooltip: 'Print',
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: LoadingIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Status Banner
                  if (quote.status == 'pending')
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: colorScheme.outline,
                          width: 2,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.pending,
                            color: colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Quote Pending Approval',
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.bold,
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'This quote requires your approval before it can be downloaded or converted to an invoice.',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                  const SizedBox(height: 24),

                  // Quote Details (Print View)
                  CustomCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Quote Header
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Quote #${quote.docNumber}',
                                    style: theme.textTheme.headlineSmall?.copyWith(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Date: ${Helpers.formatDate(quote.date)}',
                                    style: theme.textTheme.bodyMedium,
                                  ),
                                ],
                              ),
                            ),
                            if (_hasEdited)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: colorScheme.primaryContainer,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.edit,
                                      size: 16,
                                      color: colorScheme.onPrimaryContainer,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      'Edited',
                                      style: theme.textTheme.labelSmall?.copyWith(
                                        color: colorScheme.onPrimaryContainer,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                        const Divider(),
                        const SizedBox(height: 16),

                        // Client Information
                        Text(
                          'Client Information',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text('Name: ${quote.clientName}'),
                        Text('Code: ${quote.custCode}'),
                        Text('Address: ${quote.clientAddress}'),
                        if (quote.clientVatNumber.isNotEmpty)
                          Text('VAT Number: ${quote.clientVatNumber}'),

                        const SizedBox(height: 24),
                        const Divider(),

                        // Items
                        Text(
                          'Items',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 12),
                        ...quote.items.map((item) {
                          return Container(
                            margin: const EdgeInsets.only(bottom: 12),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              border: Border.all(
                                color: colorScheme.outline.withValues(alpha: 0.3),
                              ),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        item.description,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      Helpers.formatCurrency(item.total),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Code: ${item.itemCode} | Qty: ${item.quantity} | Unit Price: ${Helpers.formatCurrency(item.unitPrice)}',
                                  style: theme.textTheme.bodySmall,
                                ),
                              ],
                            ),
                          );
                        }),

                        const SizedBox(height: 24),
                        const Divider(),

                        // Summary
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Subtotal:',
                              style: theme.textTheme.bodyLarge,
                            ),
                            Text(
                              Helpers.formatCurrency(quote.subTotal),
                              style: theme.textTheme.bodyLarge,
                            ),
                          ],
                        ),
                        if (quote.discount > 0) ...[
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Discount:',
                                style: theme.textTheme.bodyLarge,
                              ),
                              Text(
                                Helpers.formatCurrency(quote.discount),
                                style: theme.textTheme.bodyLarge,
                              ),
                            ],
                          ),
                        ],
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Total:',
                              style: theme.textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              Helpers.formatCurrency(quote.total),
                              style: theme.textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),

                        if (quote.remarks.isNotEmpty) ...[
                          const SizedBox(height: 24),
                          const Divider(),
                          Text(
                            'Remarks',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(quote.remarks),
                        ],
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Action Buttons
                  CustomCard(
                    child: Column(
                      children: [
                        if (_canApprove && !_hasEdited) ...[
                          CustomButton(
                            text: 'Edit Quote',
                            onPressed: _editQuote,
                            icon: Icons.edit,
                            type: ButtonType.outline,
                            isLoading: _isLoading,
                          ),
                          const SizedBox(height: 12),
                        ],
                        if (_canApprove) ...[
                          CustomButton(
                            text: _hasEdited ? 'Approve Edited Quote' : 'Approve Quote',
                            onPressed: _approveQuote,
                            icon: Icons.check_circle,
                            type: ButtonType.primary,
                            isLoading: _isLoading,
                          ),
                        ],
                        if (_canReject && !_hasEdited) ...[
                          const SizedBox(height: 12),
                          CustomButton(
                            text: 'Reject Quote',
                            onPressed: _rejectQuote,
                            icon: Icons.cancel,
                            type: ButtonType.error,
                            isLoading: _isLoading,
                          ),
                        ],
                        if (_hasEdited) ...[
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: colorScheme.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.info_outline,
                                  color: colorScheme.onSurfaceVariant,
                                  size: 20,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'You have edited this quote. You can only approve it now, not reject it.',
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}


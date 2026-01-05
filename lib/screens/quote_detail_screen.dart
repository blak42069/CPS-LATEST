import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/quote_model.dart';
import '../models/permission_model_v2.dart';
import '../services/pdf_service.dart';
import '../services/quote_service.dart';
import '../services/excel_service.dart';
import '../services/auth_service.dart';
import '../services/permission_service.dart';
import '../providers/quotes_provider.dart';
import '../services/realtime_channel_manager.dart';
import '../services/document_number_service.dart';
import '../services/quote_approval_workflow_service.dart';

import '../utils/helpers.dart';
import '../widgets/custom_button.dart';
import '../widgets/custom_card.dart';
import '../widgets/loading_indicator.dart';
import '../widgets/confirmation_dialog.dart';
import '../widgets/navigation_back_button.dart';
import 'quote_version_history_screen.dart';
import 'edit_quote_screen.dart';
import 'quote_approval_screen.dart';

class QuoteDetailScreen extends StatefulWidget {
  final QuoteModel quote;
  final QuoteModel? proformaInvoice;
  final QuoteModel? invoice;

  const QuoteDetailScreen({
    super.key,
    required this.quote,
    this.proformaInvoice,
    this.invoice,
  });

  @override
  State<QuoteDetailScreen> createState() => _QuoteDetailScreenState();
}

class _QuoteDetailScreenState extends State<QuoteDetailScreen> {
  bool _isLoading = false;
  bool _invoiceGenerated = false;
  bool _canDelete = false;
  bool _canApprove = false;
  bool _canReject = false;
  bool _isUserApprover = false;
  bool _workflowEnabled = false;
  RealtimeChannel? _quoteChannel;

  @override
  void initState() {
    super.initState();
    _checkIfInvoiceExists();
    _checkDeletePermission();
    _checkApproveRejectPermissions();
    _checkWorkflowSettings();
    _subscribeToQuoteUpdates();
  }

  @override
  void dispose() {
    _unsubscribeFromQuoteUpdates();
    super.dispose();
  }

  /// Subscribe to realtime updates for this specific quote
  Future<void> _subscribeToQuoteUpdates() async {
    try {
      final channelManager = RealtimeChannelManager();
      await channelManager.initialize();

      _quoteChannel = await channelManager.subscribeToQuote(widget.quote.id, (
        eventType,
        newRecord,
        oldRecord,
      ) {
        if (!mounted) return;

        // Handle quote updates
        if (eventType == 'UPDATE' && newRecord != null) {
          // Refresh the quote from the provider
          final quotesProvider = Provider.of<QuotesProvider>(
            context,
            listen: false,
          );
          quotesProvider.refresh();

          // Show a subtle notification that the quote was updated
          if (mounted) {
            Helpers.showSuccessSnackbar(context, 'Quote updated');
          }
        } else if (eventType == 'DELETE') {
          // Quote was deleted, navigate back
          if (mounted) {
            Navigator.pop(context, true);
          }
        }
      });
    } catch (e) {
      // Silently fail - realtime is not critical for quote viewing
      debugPrint('Error subscribing to quote updates: $e');
    }
  }

  /// Unsubscribe from quote updates
  Future<void> _unsubscribeFromQuoteUpdates() async {
    if (_quoteChannel != null) {
      try {
        final channelManager = RealtimeChannelManager();
        await channelManager.unsubscribe('quotes:${widget.quote.id}:changes');
        _quoteChannel = null;
      } catch (e) {
        debugPrint('Error unsubscribing from quote updates: $e');
      }
    }
  }

  Future<void> _checkDeletePermission() async {
    try {
      final authService = Provider.of<AuthService>(context, listen: false);
      final permissionService = PermissionService();

      final user = await authService.getCurrentUser();
      if (user != null) {
        permissionService.setCurrentUser(user);
        await permissionService.loadAndCachePermissions();
        final hasPermission = await permissionService.hasPermission(
          Permission.deleteQuote,
        );

        if (mounted) {
          setState(() {
            _canDelete = hasPermission;
          });
        }
      }
    } catch (e) {
      // If permission check fails, user cannot delete
      if (mounted) {
        setState(() {
          _canDelete = false;
        });
      }
    }
  }

  Future<void> _checkApproveRejectPermissions() async {
    try {
      final authService = Provider.of<AuthService>(context, listen: false);
      final permissionService = PermissionService();

      final user = await authService.getCurrentUser();
      if (user != null) {
        permissionService.setCurrentUser(user);
        await permissionService.loadAndCachePermissions();
        final canApprove = await permissionService.hasPermission(
          Permission.approveQuote,
        );
        final canReject = await permissionService.hasPermission(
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
      // If permission check fails, user cannot approve/reject
      if (mounted) {
        setState(() {
          _canApprove = false;
          _canReject = false;
        });
      }
    }
  }

  Future<void> _checkWorkflowSettings() async {
    try {
      final workflowService = QuoteApprovalWorkflowService();
      final authService = Provider.of<AuthService>(context, listen: false);
      
      final user = await authService.getCurrentUser();
      if (user != null) {
        final isEnabled = await workflowService.isWorkflowEnabled();
        final isApprover = await workflowService.isUserApprover(user.id);

        if (mounted) {
          setState(() {
            _workflowEnabled = isEnabled;
            _isUserApprover = isApprover;
          });
        }
      }
    } catch (e) {
      // If check fails, assume workflow is disabled
      if (mounted) {
        setState(() {
          _workflowEnabled = false;
          _isUserApprover = false;
        });
      }
    }
  }

  // Check if quote can be downloaded/converted (must be approved or user is approver)
  bool _canDownloadOrConvert() {
    if (widget.quote.documentType.toLowerCase() != 'quote') {
      return true; // Invoices can always be downloaded
    }

    // If workflow is disabled, allow all actions
    if (!_workflowEnabled) {
      return true;
    }

    // If user is an approver, allow all actions
    if (_isUserApprover) {
      return true;
    }

    // If quote is approved, allow all actions
    if (widget.quote.status == 'approved') {
      return true;
    }

    // Otherwise, quote is pending and user is not approver - restrict actions
    return false;
  }

  Future<void> _checkIfInvoiceExists() async {
    try {
      final quoteService = Provider.of<QuoteService>(context, listen: false);
      final allQuotes = await quoteService.getAllQuotes();

      // Convert quote number to invoice number to check if it exists
      // Example: QT#0001-(03-11-24)_CC0123 -> INV#0001-(03-11-24)_CC0123
      final invoiceDocNumber = widget.quote.docNumber.replaceFirst(
        'QT#',
        'INV#',
      );

      // Check if an invoice with the converted doc number exists
      final invoiceExists = allQuotes.any(
        (quote) =>
            quote.documentType.toLowerCase() == 'invoice' &&
            quote.docNumber == invoiceDocNumber,
      );

      if (mounted) {
        setState(() {
          _invoiceGenerated = invoiceExists;
        });
      }
    } catch (e) {
      // Silently fail - invoice check is not critical
    }
  }

  Future<void> _generateDepositInvoice(int percentage) async {
    setState(() {
      _isLoading = true;
    });

    try {
      final quoteService = Provider.of<QuoteService>(context, listen: false);
      final quotesProvider = Provider.of<QuotesProvider>(
        context,
        listen: false,
      );
      
      // If generating from a deposit invoice, find the original quote first
      QuoteModel sourceQuote = widget.quote;
      String? parentDepositInvoiceDocNumber;
      
      if (widget.quote.documentType.toLowerCase() == 'deposit_invoice_60' ||
          widget.quote.documentType.toLowerCase() == 'deposit_invoice_40') {
        // Find the original quote
        final docNumberService = DocumentNumberService();
        final sequentialNumber = docNumberService.extractSequentialNumber(
          widget.quote.docNumber,
        );
        final clientCode = docNumberService.extractClientCode(
          widget.quote.docNumber,
        );
        
        final allQuotes = await quoteService.getAllQuotes();
        final originalQuote = allQuotes.firstWhere(
          (q) {
            if (q.documentType.toLowerCase() != 'quote') return false;
            final qSeqNum = docNumberService.extractSequentialNumber(q.docNumber);
            final qClientCode = docNumberService.extractClientCode(q.docNumber);
            return qSeqNum == sequentialNumber && qClientCode == clientCode;
          },
          orElse: () => throw Exception('Original quote not found'),
        );
        sourceQuote = originalQuote;
        
        // If generating 40% from a 60% deposit invoice, store the 60% invoice reference
        if (percentage == 40 && 
            widget.quote.documentType.toLowerCase() == 'deposit_invoice_60') {
          parentDepositInvoiceDocNumber = widget.quote.docNumber;
        }
      }
      
      final generatedInvoice = await quoteService.convertToDepositInvoice(
        sourceQuote,
        percentage,
        parentDepositInvoiceDocNumber: parentDepositInvoiceDocNumber,
      );

      // Notify provider to refresh quotes/invoices list
      await quotesProvider.refresh();

      if (mounted) {
        Helpers.showSuccessSnackbar(
          context,
          '$percentage% Deposit Invoice generated successfully',
        );

        // Automatically navigate to the generated invoice
        Navigator.pushReplacement<void, void>(
          context,
          MaterialPageRoute<void>(
            builder: (context) => QuoteDetailScreen(quote: generatedInvoice),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        Helpers.showErrorSnackbar(
          context,
          'Error generating deposit invoice: ${e.toString()}',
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

  Future<void> _generateInvoice() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final quoteService = Provider.of<QuoteService>(context, listen: false);
      final quotesProvider = Provider.of<QuotesProvider>(
        context,
        listen: false,
      );
      final generatedInvoice = await quoteService.convertToInvoice(
        widget.quote,
      );

      // Notify provider to refresh quotes/invoices list
      await quotesProvider.refresh();

      setState(() {
        _invoiceGenerated = true;
      });

      if (mounted) {
        Helpers.showSuccessSnackbar(context, 'Invoice generated successfully');

        // Automatically navigate to the generated invoice
        Navigator.pushReplacement<void, void>(
          context,
          MaterialPageRoute<void>(
            builder: (context) => QuoteDetailScreen(quote: generatedInvoice),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        Helpers.showErrorSnackbar(
          context,
          'Error generating invoice: ${e.toString()}',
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

  Future<void> _generatePdf() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final pdfService = Provider.of<PdfService>(context, listen: false);
      final quoteService = Provider.of<QuoteService>(context, listen: false);

      // Reload quote from database to ensure we have the latest data including remarks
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

      // Reload quote from database to ensure we have the latest data including remarks
      final reloadedQuote = await quoteService.getQuoteById(widget.quote.id);
      if (reloadedQuote == null) {
        throw Exception('Quote not found');
      }

      await pdfService.saveDocument(reloadedQuote);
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

  Future<void> _exportToExcel() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final quoteService = Provider.of<QuoteService>(context, listen: false);
      final quoteItems = await quoteService.getQuoteItems(widget.quote.id);

      // Cast List<dynamic> to List<Map<String, dynamic>>
      final quoteItemsMaps = quoteItems
          .map((item) => item as Map<String, dynamic>)
          .toList();

      await ExcelService.exportQuoteToExcel(widget.quote, quoteItemsMaps);

      if (mounted) {
        Helpers.showSuccessSnackbar(
          context,
          'Quote exported to Excel successfully',
        );
      }
    } catch (e) {
      if (mounted) {
        Helpers.showErrorSnackbar(
          context,
          'Error exporting to Excel: ${e.toString()}',
        );
      }
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _viewGeneratedInvoice() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final quoteService = Provider.of<QuoteService>(context, listen: false);

      // Convert quote number to invoice number
      // Example: QT#0001-(03-11-24)_CC0123 -> INV#0001-(03-11-24)_CC0123
      final invoiceDocNumber = widget.quote.docNumber.replaceFirst(
        'QT#',
        'INV#',
      );

      // Find the invoice with the converted doc number
      final quotes = await quoteService.getAllQuotes();
      final generatedInvoice = quotes.firstWhere(
        (q) =>
            q.docNumber == invoiceDocNumber &&
            q.documentType.toLowerCase() == 'invoice',
        orElse: () => throw Exception('Generated invoice not found'),
      );

      if (mounted) {
        Navigator.push<void>(
          context,
          MaterialPageRoute<void>(
            builder: (context) => QuoteDetailScreen(quote: generatedInvoice),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        Helpers.showErrorSnackbar(
          context,
          'Error finding generated invoice: ${e.toString()}',
        );
      }
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _viewOriginalQuote() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final quoteService = Provider.of<QuoteService>(context, listen: false);
      
      // First try to use the stored reference
      if (widget.quote.originalQuoteDocNumber != null &&
          widget.quote.originalQuoteDocNumber!.isNotEmpty) {
        final quotes = await quoteService.getAllQuotes();
        final originalQuote = quotes.firstWhere(
          (q) => q.docNumber == widget.quote.originalQuoteDocNumber &&
              q.documentType.toLowerCase() == 'quote',
          orElse: () => throw Exception('Original quote not found'),
        );
        
        if (mounted) {
          Navigator.push<void>(
            context,
            MaterialPageRoute<void>(
              builder: (context) => QuoteDetailScreen(quote: originalQuote),
            ),
          );
        }
        return;
      }
      
      // Fallback: Extract sequential number and client code from current document
      final docNumberService = DocumentNumberService();
      final sequentialNumber = docNumberService.extractSequentialNumber(
        widget.quote.docNumber,
      );
      final clientCode = docNumberService.extractClientCode(
        widget.quote.docNumber,
      );

      // Find the original quote with matching sequential number and client code
      final quotes = await quoteService.getAllQuotes();
      final originalQuote = quotes.firstWhere(
        (q) {
          if (q.documentType.toLowerCase() != 'quote') return false;
          final qSeqNum = docNumberService.extractSequentialNumber(q.docNumber);
          final qClientCode = docNumberService.extractClientCode(q.docNumber);
          return qSeqNum == sequentialNumber && qClientCode == clientCode;
        },
        orElse: () => throw Exception('Original quote not found'),
      );

      if (mounted) {
        Navigator.push<void>(
          context,
          MaterialPageRoute<void>(
            builder: (context) => QuoteDetailScreen(quote: originalQuote),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        Helpers.showErrorSnackbar(
          context,
          'Error finding original quote: ${e.toString()}',
        );
      }
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _viewParentDepositInvoice() async {
    if (widget.quote.parentDepositInvoiceDocNumber == null ||
        widget.quote.parentDepositInvoiceDocNumber!.isEmpty) {
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      final quoteService = Provider.of<QuoteService>(context, listen: false);
      final quotes = await quoteService.getAllQuotes();
      
      final parentInvoice = quotes.firstWhere(
        (q) => q.docNumber == widget.quote.parentDepositInvoiceDocNumber &&
            q.documentType.toLowerCase() == 'deposit_invoice_60',
        orElse: () => throw Exception('60% Deposit Invoice not found'),
      );

      if (mounted) {
        Navigator.push<void>(
          context,
          MaterialPageRoute<void>(
            builder: (context) => QuoteDetailScreen(quote: parentInvoice),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        Helpers.showErrorSnackbar(
          context,
          'Error finding 60% Deposit Invoice: ${e.toString()}',
        );
      }
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  void _viewVersionHistory() {
    Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (context) => QuoteVersionHistoryScreen(quote: widget.quote),
      ),
    );
  }

  void _navigateToQuoteDetail(QuoteModel quote) {
    if (!mounted) return;
    Navigator.pushReplacement<void, void>(
      context,
      MaterialPageRoute<void>(
        builder: (context) => QuoteDetailScreen(quote: quote),
      ),
    );
  }

  Future<void> _approveQuote() async {
    // Show confirmation dialog
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Approve Quote'),
        content: Text(
          'Are you sure you want to approve quote ${widget.quote.docNumber}?\n\n'
          'Client: ${widget.quote.clientName}\n'
          'Total: ${Helpers.formatCurrency(widget.quote.total)}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.primary,
            ),
            child: const Text('Approve'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() {
      _isLoading = true;
    });

    try {
      final quoteService = Provider.of<QuoteService>(context, listen: false);
      final updatedQuote = await quoteService.approveQuote(widget.quote.id);

      if (mounted) {
        Helpers.showSuccessSnackbar(context, 'Quote approved successfully');
        _navigateToQuoteDetail(updatedQuote);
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
                    'Client: ${widget.quote.clientName}\n'
                    'Total: ${Helpers.formatCurrency(widget.quote.total)}\n\n'
                    'Please provide a reason for rejecting this quote:',
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    decoration: const InputDecoration(
                      labelText: 'Rejection Reason *',
                      hintText: 'Enter reason for rejection...',
                      border: OutlineInputBorder(),
                    ),
                    maxLines: 4,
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

    if (confirmed != true || !mounted || rejectionReason == null || rejectionReason!.trim().isEmpty) {
      if (mounted && confirmed == true) {
        Helpers.showErrorSnackbar(context, 'Rejection reason is required');
      }
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      final quoteService = Provider.of<QuoteService>(context, listen: false);
      final updatedQuote = await quoteService.rejectQuote(
        widget.quote.id,
        reason: rejectionReason!.trim(),
      );

      if (mounted) {
        Helpers.showSuccessSnackbar(context, 'Quote rejected successfully');
        _navigateToQuoteDetail(updatedQuote);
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

  Future<void> _deleteQuote() async {
    // Get services before async operations
    final quoteService = Provider.of<QuoteService>(context, listen: false);

    // Show confirmation dialog with clear warning
    final documentType = widget.quote.documentType.toLowerCase();
    final confirmed = await ConfirmationDialog.showDeleteConfirmation(
      context,
      itemName: widget.quote.documentType,
      additionalMessage:
          'Are you sure you want to delete this $documentType?\n\n'
          'Document: ${widget.quote.docNumber}\n'
          'Client: ${widget.quote.clientName}\n\n'
          '⚠️ WARNING: This action cannot be undone!\n'
          'This will permanently delete:\n'
          '• The $documentType and all its items\n'
          '• All version history\n'
          '• All associated data',
    );

    if (!confirmed || !mounted) {
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      final quotesProvider = Provider.of<QuotesProvider>(
        context,
        listen: false,
      );
      await quoteService.deleteQuote(widget.quote.id);

      // Notify provider to refresh quotes/invoices list
      await quotesProvider.refresh();

      if (mounted) {
        Helpers.showSuccessSnackbar(
          context,
          '${widget.quote.documentType} deleted successfully',
        );
        // Pop with a result to indicate deletion so parent screens can refresh
        Navigator.pop(context, true); // true indicates deletion occurred
      }
    } catch (e) {
      if (mounted) {
        Helpers.showErrorSnackbar(
          context,
          'Error deleting ${widget.quote.documentType.toLowerCase()}: ${e.toString()}',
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

  // Helper method to capitalize first letter
  String _capitalizeFirst(String text) {
    if (text.isEmpty) return text;
    return text[0].toUpperCase() + text.substring(1);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('${_capitalizeFirst(widget.quote.documentType)} Details'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.file_download),
            onPressed: _exportToExcel,
            tooltip: 'Export to Excel',
          ),
          IconButton(
            icon: const Icon(Icons.history),
            onPressed: _viewVersionHistory,
            tooltip: 'Version History',
          ),
        ],
      ),
      body: _isLoading
          ? const LoadingIndicator(message: 'Processing...')
          : Stack(
              children: [
                SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Document Info
                  CustomCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _capitalizeFirst(widget.quote.documentType),
                                    style: const TextStyle(
                                      fontSize: 24,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Text(
                                    'Doc #: ${widget.quote.docNumber}',
                                    style: TextStyle(
                                      color: Colors.grey.shade600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: _getStatusColor(
                                  widget.quote.documentType,
                                ),
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Text(
                                'Date: ${Helpers.formatDate(widget.quote.date)}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        const Divider(),
                        const SizedBox(height: 16),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Client:',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(widget.quote.clientName),
                                  Text(widget.quote.clientAddress),
                                ],
                              ),
                            ),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Deliver To:',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(widget.quote.deliveryAddress),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Created by: ${widget.quote.createdByUserName}',
                          style: TextStyle(
                            color: Colors.grey.shade600,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Items
                  CustomCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Items',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 16),
                        ListView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: widget.quote.items.length,
                          itemBuilder: (context, index) {
                            final item = widget.quote.items[index];
                            return Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              decoration: BoxDecoration(
                                border: Border(
                                  bottom: BorderSide(
                                    color: Colors.grey.withValues(
                                      alpha: 77,
                                    ), // ~0.3 opacity
                                    width: 1,
                                  ),
                                ),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.only(bottom: 8.0),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Expanded(
                                          flex: 8,
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                item.description,
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                'Code: ${item.itemCode}',
                                                style: TextStyle(
                                                  color: Colors.grey.shade600,
                                                  fontSize: 12,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        Expanded(
                                          flex: 2,
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.end,
                                            children: [
                                              Text(
                                                'Qty: ${item.quantity}',
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          'Unit Price: ${Helpers.formatCurrency(item.unitPrice)}',
                                          style: TextStyle(
                                            fontSize: 13,
                                            color: Colors.grey.shade700,
                                          ),
                                        ),
                                        Text(
                                          'Total: ${Helpers.formatCurrency(item.total)}',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Summary
                  CustomCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Summary',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Subtotal:'),
                            Text(
                              Helpers.formatCurrency(widget.quote.subTotal),
                              textAlign: TextAlign.right,
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Discount:'),
                            Text(
                              Helpers.formatCurrency(widget.quote.discount),
                              textAlign: TextAlign.right,
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('VAT (15%):'),
                            Text(
                              Helpers.formatCurrency(widget.quote.vat),
                              textAlign: TextAlign.right,
                            ),
                          ],
                        ),
                        const Divider(),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Total:',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 18,
                              ),
                            ),
                            Text(
                              Helpers.formatCurrency(widget.quote.total),
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 18,
                              ),
                              textAlign: TextAlign.right,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Remarks
                  if (widget.quote.remarks.isNotEmpty)
                    CustomCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Remarks',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(widget.quote.remarks),
                          const SizedBox(height: 8),
                          // Only show quote validity text for quotes, not invoices
                          if (widget.quote.documentType.toLowerCase() ==
                              'quote')
                            Text(
                              widget.quote.termsAndConditions.isNotEmpty
                                  ? widget.quote.termsAndConditions
                                  : 'Quotes valid for 60 days from quotation date. Our standard T\'s & C\'s apply.',
                              style: const TextStyle(
                                fontStyle: FontStyle.italic,
                                fontSize: 13,
                                color: Colors.grey,
                              ),
                            ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 24),

                  // Actions - Bottom buttons
                  CustomCard(
                    useGlassmorphism: true,
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        // Download PDF button (restricted for pending quotes)
                        if (_canDownloadOrConvert() || widget.quote.documentType.toLowerCase() != 'quote') ...[
                          CustomButton(
                            text: 'Download PDF',
                            onPressed: _savePdf,
                            icon: Icons.download,
                            type: ButtonType.primary,
                          ),
                          const SizedBox(height: 12),
                        ] else ...[
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Theme.of(context).colorScheme.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.3),
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.info_outline,
                                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                                  size: 20,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Quote pending approval. Download will be available after approval.',
                                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],

                        // Print button (always available for viewing)
                        CustomButton(
                          text: 'Print',
                          onPressed: _generatePdf,
                          type: ButtonType.outline,
                          icon: Icons.print,
                        ),

                        // Edit Quote button (only for Quotes)
                        if (widget.quote.documentType.toLowerCase() ==
                            'quote') ...[
                          const SizedBox(height: 12),
                          CustomButton(
                            text: 'Edit Quote',
                            onPressed: () async {
                              // Capture services before async operations
                              final quoteService = Provider.of<QuoteService>(
                                context,
                                listen: false,
                              );
                              final quoteId = widget.quote.id;

                              final updatedQuote =
                                  await Navigator.push<QuoteModel>(
                                    context,
                                    MaterialPageRoute<QuoteModel>(
                                      builder: (context) =>
                                          EditQuoteScreen(quote: widget.quote),
                                    ),
                                  );

                              // If quote was updated, reload the screen with updated data
                              if (!mounted) return;
                              if (updatedQuote != null) {
                                _navigateToQuoteDetail(updatedQuote);
                              } else {
                                // Reload quote from database to get latest data
                                final reloadedQuote = await quoteService
                                    .getQuoteById(quoteId);
                                if (!mounted) return;
                                if (reloadedQuote != null) {
                                  _navigateToQuoteDetail(reloadedQuote);
                                }
                              }
                            },
                            type: ButtonType.outline,
                            icon: Icons.edit,
                          ),
                        ],

                        // Approve/Reject buttons (only for pending quotes)
                        if (widget.quote.documentType.toLowerCase() ==
                                'quote' &&
                            widget.quote.status == 'pending') ...[
                          if (_isUserApprover) ...[
                            const SizedBox(height: 12),
                            CustomButton(
                              text: 'Review & Approve/Reject Quote',
                              onPressed: () async {
                                final quoteService = Provider.of<QuoteService>(
                                  context,
                                  listen: false,
                                );
                                final quoteId = widget.quote.id;
                                
                                final updatedQuote = await Navigator.push<QuoteModel>(
                                  context,
                                  MaterialPageRoute<QuoteModel>(
                                    builder: (context) => QuoteApprovalScreen(
                                      quote: widget.quote,
                                    ),
                                  ),
                                );
                                
                                if (!mounted) return;
                                if (updatedQuote != null) {
                                  _navigateToQuoteDetail(updatedQuote);
                                } else {
                                  // Reload quote from database
                                  final reloadedQuote = await quoteService.getQuoteById(quoteId);
                                  if (mounted && reloadedQuote != null) {
                                    _navigateToQuoteDetail(reloadedQuote);
                                  }
                                }
                              },
                              type: ButtonType.primary,
                              icon: Icons.rate_review,
                              isLoading: _isLoading,
                            ),
                          ] else ...[
                            if (_canApprove) ...[
                              const SizedBox(height: 12),
                              CustomButton(
                                text: 'Approve Quote',
                                onPressed: _approveQuote,
                                type: ButtonType.primary,
                                icon: Icons.check_circle,
                                isLoading: _isLoading,
                              ),
                            ],
                            if (_canReject) ...[
                              const SizedBox(height: 12),
                              CustomButton(
                                text: 'Reject Quote',
                                onPressed: _rejectQuote,
                                type: ButtonType.error,
                                icon: Icons.cancel,
                                isLoading: _isLoading,
                              ),
                            ],
                          ],
                        ],

                        // Status badge for approved/rejected/pending quotes
                        if (widget.quote.documentType.toLowerCase() == 'quote') ...[
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: widget.quote.status == 'approved'
                                  ? Theme.of(context).colorScheme.primaryContainer
                                  : widget.quote.status == 'rejected'
                                      ? Theme.of(context).colorScheme.errorContainer
                                      : Theme.of(context).colorScheme.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: widget.quote.status == 'approved'
                                    ? Theme.of(context).colorScheme.primary
                                    : widget.quote.status == 'rejected'
                                        ? Theme.of(context).colorScheme.error
                                        : Theme.of(context).colorScheme.outline,
                                width: 2,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      widget.quote.status == 'approved'
                                          ? Icons.check_circle
                                          : widget.quote.status == 'rejected'
                                              ? Icons.cancel
                                              : Icons.pending,
                                      color: widget.quote.status == 'approved'
                                          ? Theme.of(context).colorScheme.onPrimaryContainer
                                          : widget.quote.status == 'rejected'
                                              ? Theme.of(context).colorScheme.onErrorContainer
                                              : Theme.of(context).colorScheme.onSurfaceVariant,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      widget.quote.status == 'approved'
                                          ? 'Quote Approved'
                                          : widget.quote.status == 'rejected'
                                              ? 'Quote Rejected'
                                              : 'Quote Pending Approval',
                                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                        fontWeight: FontWeight.bold,
                                        color: widget.quote.status == 'approved'
                                            ? Theme.of(context).colorScheme.onPrimaryContainer
                                            : widget.quote.status == 'rejected'
                                                ? Theme.of(context).colorScheme.onErrorContainer
                                                : Theme.of(context).colorScheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                                // Show rejection reason if rejected
                                if (widget.quote.status == 'rejected' &&
                                    widget.quote.rejectionReason != null &&
                                    widget.quote.rejectionReason!.isNotEmpty) ...[
                                  const SizedBox(height: 12),
                                  const Divider(),
                                  const SizedBox(height: 8),
                                  Text(
                                    'Rejection Reason:',
                                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                                      fontWeight: FontWeight.bold,
                                      color: Theme.of(context).colorScheme.onErrorContainer,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    widget.quote.rejectionReason!,
                                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                      color: Theme.of(context).colorScheme.onErrorContainer,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],

                        // Generate 60% Deposit Invoice button (only for Quotes, restricted for pending)
                        if (widget.quote.documentType.toLowerCase() == 'quote') ...[
                          if (_canDownloadOrConvert()) ...[
                            const SizedBox(height: 12),
                            CustomButton(
                              text: 'Generate 60% Deposit Invoice',
                              onPressed: () => _generateDepositInvoice(60),
                              type: ButtonType.primary,
                              icon: Icons.account_balance_wallet,
                              isLoading: _isLoading,
                            ),
                          ] else ...[
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.3),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.info_outline,
                                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Quote must be approved before generating invoices.',
                                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                        // Generate Complete Invoice button (only for Quotes, restricted for pending)
                        if (widget.quote.documentType.toLowerCase() == 'quote') ...[
                          if (_canDownloadOrConvert()) ...[
                            const SizedBox(height: 12),
                            CustomButton(
                              text: _invoiceGenerated
                                  ? 'Invoice Already Generated'
                                  : 'Generate Complete Invoice',
                              onPressed: _invoiceGenerated
                                  ? _viewGeneratedInvoice
                                  : () => _generateInvoice(),
                              type: _invoiceGenerated
                                  ? ButtonType.secondary
                                  : ButtonType.primary,
                              icon: Icons.receipt_long,
                              isLoading: _isLoading,
                            ),
                          ] else if (!_invoiceGenerated) ...[
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.3),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.info_outline,
                                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Quote must be approved before generating invoices.',
                                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],

                        // View Quote button (only for Invoices and Deposit Invoices)
                        if (widget.quote.documentType.toLowerCase() ==
                                'invoice' ||
                            widget.quote.documentType.toLowerCase() ==
                                'deposit_invoice_60' ||
                            widget.quote.documentType.toLowerCase() ==
                                'deposit_invoice_40') ...[
                          const SizedBox(height: 12),
                          CustomButton(
                            text: 'View Original Quote',
                            onPressed: _viewOriginalQuote,
                            type: ButtonType.secondary,
                            icon: Icons.description,
                          ),
                        ],
                        // View 60% Deposit Invoice button (only for 40% Remaining Invoices)
                        if (widget.quote.documentType.toLowerCase() ==
                                'deposit_invoice_40' &&
                            widget.quote.parentDepositInvoiceDocNumber != null &&
                            widget.quote.parentDepositInvoiceDocNumber!.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          CustomButton(
                            text: 'View 60% Deposit Invoice',
                            onPressed: _viewParentDepositInvoice,
                            type: ButtonType.secondary,
                            icon: Icons.account_balance_wallet,
                          ),
                        ],
                        // Generate Remaining 40% Invoice button (only for 60% Deposit Invoices)
                        if (widget.quote.documentType.toLowerCase() ==
                            'deposit_invoice_60') ...[
                          const SizedBox(height: 12),
                          CustomButton(
                            text: 'Generate Remaining 40% Invoice',
                            onPressed: () => _generateDepositInvoice(40),
                            type: ButtonType.primary,
                            icon: Icons.payment,
                            isLoading: _isLoading,
                          ),
                        ],

                        // Delete button (only for admins, shown for both quotes and invoices)
                        if (_canDelete) ...[
                          const SizedBox(height: 12),
                          CustomButton(
                            text: 'Delete ${widget.quote.documentType}',
                            onPressed: _deleteQuote,
                            type: ButtonType.error,
                            icon: Icons.delete_forever,
                            isLoading: _isLoading,
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
                // Back button at top right
                const NavigationBackButton(
                  backText: 'Back to Home',
                ),
              ],
            ),
    );
  }

  Color _getStatusColor(String documentType) {
    switch (documentType) {
      case 'Quote':
        return const Color(0xFFEF6C00); // Orange 800
      case 'Proforma Invoice':
        return Colors.orange.shade700;
      case 'Invoice':
        return Colors.green.shade700;
      default:
        return const Color(0xFFEF6C00); // Orange 800
    }
  }
}

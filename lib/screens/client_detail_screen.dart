import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/client_model.dart';
import '../models/quote_model.dart';
import '../models/user_model.dart';
import '../providers/quotes_provider.dart';
import '../services/auth_service.dart';
import '../utils/constants.dart';
import '../utils/helpers.dart';
import '../widgets/custom_card.dart';
import '../widgets/loading_indicator.dart';
import '../widgets/custom_button.dart';
import '../widgets/navigation_back_button.dart';
import '../widgets/permission_tooltip.dart';
import '../models/permission_model_v2.dart';
import 'quote_detail_screen.dart';
import 'add_client_screen.dart';
import 'improved_create_quote_screen.dart';

class ClientDetailScreen extends StatefulWidget {
  final ClientModel client;

  const ClientDetailScreen({super.key, required this.client});

  @override
  State<ClientDetailScreen> createState() => _ClientDetailScreenState();
}

class _ClientDetailScreenState extends State<ClientDetailScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  List<QuoteModel> _quotes = [];
  List<QuoteModel> _depositInvoices60 = [];
  List<QuoteModel> _depositInvoices40 = [];
  List<QuoteModel> _invoices = [];
  int _currentTabIndex = 0;
  final Map<int, ScrollController> _scrollControllers = {};
  bool _isExpanded = true;
  bool _showMinimizedHeader = false;
  UserModel? _currentUser;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _tabController.addListener(() {
      setState(() {
        _currentTabIndex = _tabController.index;
      });
    });
    // Initialize scroll controllers for each tab
    for (int i = 0; i < 4; i++) {
      _scrollControllers[i] = ScrollController();
    }
    _loadCurrentUser();
    _updateDocuments();
  }

  Future<void> _loadCurrentUser() async {
    try {
      final authService = Provider.of<AuthService>(context, listen: false);
      final user = await authService.getCurrentUser();
      if (mounted) {
        setState(() {
          _currentUser = user;
        });
      }
    } catch (e) {
      // Ignore errors
    }
  }

  bool _handleScrollNotification(ScrollNotification notification) {
    if (notification is ScrollUpdateNotification || notification is ScrollEndNotification) {
      final scrollOffset = notification.metrics.pixels;
      final shouldShowMinimized = scrollOffset > 150; // Show minimized after 150px scroll
      final shouldExpand = scrollOffset < 100; // Expand when within 100px of top
      
      if (shouldShowMinimized != _showMinimizedHeader || shouldExpand != _isExpanded) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            setState(() {
              _showMinimizedHeader = shouldShowMinimized;
              _isExpanded = shouldExpand;
            });
          }
        });
      }
    }
    return false;
  }

  void _scrollToTop() {
    // Scroll the active tab's list to top and expand client info
    final controller = _scrollControllers[_currentTabIndex];
    if (controller != null && controller.hasClients) {
      controller.animateTo(
        0,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      ).then((_) {
        // Expand client info after scrolling to top
        if (mounted) {
          setState(() {
            _isExpanded = true;
            _showMinimizedHeader = false;
          });
        }
      });
    } else {
      // If no scroll controller, just update state
      setState(() {
        _isExpanded = true;
        _showMinimizedHeader = false;
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Refresh when screen becomes visible again (e.g., navigating back)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _updateDocuments();
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    for (var controller in _scrollControllers.values) {
      controller.dispose();
    }
    _scrollControllers.clear();
    super.dispose();
  }

  void _updateDocuments() {
    if (!mounted) return;

    final quotesProvider = Provider.of<QuotesProvider>(context, listen: false);
    final allQuotes = quotesProvider.quotes;

    // Filter by client name (case-insensitive comparison)
    final clientQuotes = allQuotes
        .where(
          (q) => q.clientName.toLowerCase() == widget.client.name.toLowerCase(),
        )
        .toList();

    setState(() {
      _quotes = clientQuotes
          .where((q) => q.documentType.toLowerCase() == 'quote')
          .toList();
      _depositInvoices60 = clientQuotes
          .where((q) => q.documentType.toLowerCase() == 'deposit_invoice_60')
          .toList();
      _depositInvoices40 = clientQuotes
          .where((q) => q.documentType.toLowerCase() == 'deposit_invoice_40')
          .toList();
      _invoices = clientQuotes
          .where((q) => q.documentType.toLowerCase() == 'invoice')
          .toList();
    });
  }

  Future<void> _editClient() async {
    final result = await Navigator.push<dynamic>(
      context,
      MaterialPageRoute<dynamic>(
        builder: (context) => AddClientScreen(clientToEdit: widget.client),
      ),
    );

    // If client was updated, force refresh by popping back with updated client
    if (result != null && mounted) {
      // Pop back to clients screen with the updated client to trigger refresh
      Navigator.pop(context, result);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<QuotesProvider>(
      builder: (context, quotesProvider, child) {
        // Update documents when provider data changes
        final allQuotes = quotesProvider.quotes;
        final clientQuotes = allQuotes
            .where(
              (q) =>
                  q.clientName.toLowerCase() ==
                  widget.client.name.toLowerCase(),
            )
            .toList();

        final quotes = clientQuotes
            .where((q) => q.documentType.toLowerCase() == 'quote')
            .toList();
        final depositInvoices60 = clientQuotes
            .where((q) => q.documentType.toLowerCase() == 'deposit_invoice_60')
            .toList();
        final depositInvoices40 = clientQuotes
            .where((q) => q.documentType.toLowerCase() == 'deposit_invoice_40')
            .toList();
        final invoices = clientQuotes
            .where((q) => q.documentType.toLowerCase() == 'invoice')
            .toList();

        // Update state for tab labels
        if (quotes.length != _quotes.length ||
            depositInvoices60.length != _depositInvoices60.length ||
            depositInvoices40.length != _depositInvoices40.length ||
            invoices.length != _invoices.length) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              setState(() {
                _quotes = quotes;
                _depositInvoices60 = depositInvoices60;
                _depositInvoices40 = depositInvoices40;
                _invoices = invoices;
              });
            }
          });
        }

        return Scaffold(
          appBar: AppBar(
            title: Text(widget.client.name),
            bottom: TabBar(
              controller: _tabController,
              tabs: [
                Tab(
                  text: 'Quotes (${quotes.length})',
                  icon: const Icon(Icons.description),
                ),
                Tab(
                  text: '60% Deposit Invoices (${depositInvoices60.length})',
                  icon: const Icon(Icons.account_balance_wallet),
                ),
                Tab(
                  text: 'Remaining 40% Invoices (${depositInvoices40.length})',
                  icon: const Icon(Icons.payment),
                ),
                Tab(
                  text: 'Invoices (${invoices.length})',
                  icon: const Icon(Icons.receipt_long),
                ),
              ],
            ),
          ),
          body: quotesProvider.isLoading && quotes.isEmpty && invoices.isEmpty
              ? const LoadingIndicator(message: 'Loading client documents...')
              : NotificationListener<ScrollNotification>(
                  onNotification: _handleScrollNotification,
                  child: Stack(
                    children: [
                      Column(
                        children: [
                          // Client Info Card - Scrolls away normally, hidden when minimized header is shown
                          if (!_showMinimizedHeader)
                            _buildClientInfoCard(expanded: _isExpanded),
                          // Tab View
                          Expanded(
                            child: TabBarView(
                              controller: _tabController,
                              children: [
                                _buildDocumentList(quotes, 'quotes', 0),
                                _buildDocumentList(depositInvoices60, 'deposit_invoice_60', 1),
                                _buildDocumentList(depositInvoices40, 'deposit_invoice_40', 2),
                                _buildDocumentList(invoices, 'invoices', 3),
                              ],
                            ),
                          ),
                        ],
                      ),
                      // Minimized Header - Shows when scrolled down
                      if (_showMinimizedHeader)
                        Positioned(
                          top: 0,
                          left: 0,
                          right: 0,
                          child: GestureDetector(
                            onTap: _scrollToTop,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                              decoration: BoxDecoration(
                                color: Theme.of(context).scaffoldBackgroundColor,
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.1),
                                    blurRadius: 4,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: SafeArea(
                                bottom: false,
                                child: Row(
                                  children: [
                                    CircleAvatar(
                                      backgroundColor: AppConstants.primaryColor,
                                      radius: 20,
                                      child: const Icon(
                                        Icons.business,
                                        color: Colors.white,
                                        size: 20,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        widget.client.name,
                                        style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    Icon(
                                      Icons.expand_less,
                                      color: AppConstants.primaryColor,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      // Back button at top right
                      const NavigationBackButton(
                        backText: 'Back to Clients',
                      ),
                    ],
                  ),
                ),
          floatingActionButton: _currentTabIndex == 0
              ? PermissionTooltip(
                  userId: _currentUser?.id,
                  requiredPermission: Permission.createQuote,
                  child: FloatingActionButton.extended(
                    onPressed: () async {
                      // Get provider before async operation
                      final quotesProvider = Provider.of<QuotesProvider>(
                        context,
                        listen: false,
                      );
                      await Navigator.push<void>(
                        context,
                        MaterialPageRoute<void>(
                          builder: (context) => ImprovedCreateQuoteScreen(
                            preSelectedClient: widget.client,
                          ),
                        ),
                      );
                      // Refresh quotes after returning from create quote screen
                      if (!mounted) return;
                      quotesProvider.refresh();
                      _updateDocuments();
                    },
                    backgroundColor: AppConstants.primaryColor,
                    icon: const Icon(Icons.add),
                    label: const Text('Create Quote'),
                    tooltip: 'Create Quote',
                  ),
                )
              : null,
        );
      },
    );
  }

  Widget _buildClientInfoCard({required bool expanded}) {
    return CustomCard(
      margin: const EdgeInsets.all(16),
      useGlassmorphism: true,
      child: Stack(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    backgroundColor: AppConstants.primaryColor,
                    radius: 30,
                    child: const Icon(
                      Icons.business,
                      color: Colors.white,
                      size: 30,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Row(
                      children: [
                        Text(
                          widget.client.name,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        if (widget.client.clientCode.isNotEmpty) ...[
                          const SizedBox(width: 12),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: AppConstants.primaryColor
                                  .withValues(alpha: 0.3),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: AppConstants.primaryColor,
                                width: 1.5,
                              ),
                            ),
                            child: Text(
                              widget.client.clientCode,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
              if (expanded) ...[
                const SizedBox(height: 16),
                Divider(
                  color: Colors.white.withValues(alpha: 0.3),
                ),
                const SizedBox(height: 8),

                // Location
                if (widget.client.address.isNotEmpty)
                  _buildInfoRow(
                    Icons.location_on,
                    widget.client.address,
                  ),

                // VAT Number
                if (widget.client.vatNumber.isNotEmpty)
                  _buildInfoRow(
                    Icons.receipt,
                    'VAT No: ${widget.client.vatNumber}',
                  ),

                // Contact Person
                if (widget.client.contactFirstName.isNotEmpty)
                  _buildInfoRow(
                    Icons.person,
                    widget.client.contactFirstName,
                  ),

                // Mobile No
                if (widget.client.contactPhone.isNotEmpty)
                  _buildInfoRow(
                    Icons.phone,
                    widget.client.contactPhone,
                  ),

                // Email Address
                if (widget.client.contactEmail.isNotEmpty)
                  _buildInfoRow(
                    Icons.email,
                    widget.client.contactEmail,
                  ),
              ],
            ],
          ),
          // Edit button positioned in top right corner
          if (expanded)
            Positioned(
              top: 0,
              right: 0,
              child: IconButton(
                icon: const Icon(Icons.edit, color: Colors.white),
                onPressed: _editClient,
                tooltip: 'Edit Client',
                style: IconButton.styleFrom(
                  backgroundColor: Colors.transparent,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(icon, size: 16, color: AppConstants.primaryColor),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(color: Colors.white.withValues(alpha: 0.9)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDocumentList(List<QuoteModel> documents, String type, int tabIndex) {
    if (documents.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              type == 'quotes'
                  ? Icons.description_outlined
                  : type == 'deposit_invoice_60' || type == 'deposit_invoice_40'
                      ? Icons.account_balance_wallet_outlined
                      : Icons.receipt_long_outlined,
              size: 64,
              color: Colors.white.withValues(alpha: 0.3),
            ),
            const SizedBox(height: 16),
            Text(
              'No $type found for this client',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.7),
                fontSize: 16,
              ),
            ),
          ],
        ),
      );
    }

    final controller = _scrollControllers[tabIndex] ?? ScrollController();
    if (_scrollControllers[tabIndex] == null) {
      _scrollControllers[tabIndex] = controller;
    }

    return ListView.builder(
      controller: controller,
      padding: const EdgeInsets.all(16),
      itemCount: documents.length,
      itemBuilder: (context, index) {
        final document = documents[index];
        return Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: CustomCard(
            useGlassmorphism: true,
            onTap: () async {
              final deleted = await Navigator.push<bool>(
                context,
                MaterialPageRoute<bool>(
                  builder: (context) => QuoteDetailScreen(quote: document),
                ),
              );
              // Documents will auto-refresh via provider, but force update if deleted
              if (deleted == true && context.mounted) {
                final quotesProvider = Provider.of<QuotesProvider>(
                  context,
                  listen: false,
                );
                quotesProvider.refresh();
                _updateDocuments();
              }
            },
            child: Stack(
              children: [
                Column(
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
                                'Doc #: ${document.docNumber}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                  color: Colors.white,
                                ),
                              ),
                              if (document.custCode.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(
                                  'Client Code: ${document.custCode}',
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.6),
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: type == 'quotes'
                                ? Colors.blue
                                : type == 'deposit_invoice_60' || type == 'deposit_invoice_40'
                                    ? Colors.orange
                                    : Colors.green,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Text(
                            type == 'quotes'
                                ? 'Quote'
                                : type == 'deposit_invoice_60'
                                    ? '60% Deposit'
                                    : type == 'deposit_invoice_40'
                                        ? '40% Remaining'
                                        : 'Invoice',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Date: ${Helpers.formatDate(document.date)}',
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.9),
                                  fontSize: 12,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Created by: ${document.createdByUserName}',
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.7),
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              'Total: ${Helpers.formatCurrency(document.total)}',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                                fontSize: 14,
                              ),
                            ),
                            if (document.subTotal != document.total) ...[
                              const SizedBox(height: 2),
                              Text(
                                'Subtotal: ${Helpers.formatCurrency(document.subTotal)}',
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.7),
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                    if (document.discount > 0 || document.vat > 0) ...[
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          if (document.discount > 0)
                            Text(
                              'Discount: ${Helpers.formatCurrency(document.discount)}',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.7),
                                fontSize: 11,
                              ),
                            ),
                          if (document.vat > 0)
                            Text(
                              'VAT: ${Helpers.formatCurrency(document.vat)}',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.7),
                                fontSize: 11,
                              ),
                            ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 8),
                    Text(
                      'Items: ${document.items.length}',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.7),
                        fontSize: 11,
                      ),
                    ),
                    // View details button for deposit invoices
                    if (type == 'deposit_invoice_60' || type == 'deposit_invoice_40') ...[
                      const SizedBox(height: 12),
                      const Divider(color: Colors.white24),
                      const SizedBox(height: 8),
                      CustomButton(
                        text: type == 'deposit_invoice_60'
                            ? 'View 60% Deposit Invoice Details'
                            : 'View 40% Remaining Invoice Details',
                        onPressed: () async {
                          final deleted = await Navigator.push<bool>(
                            context,
                            MaterialPageRoute<bool>(
                              builder: (context) => QuoteDetailScreen(quote: document),
                            ),
                          );
                          // Documents will auto-refresh via provider
                          if (context.mounted) {
                            final quotesProvider = Provider.of<QuotesProvider>(
                              context,
                              listen: false,
                            );
                            quotesProvider.refresh();
                            _updateDocuments();
                          }
                          // Handle deletion if invoice was deleted
                          if (deleted == true && context.mounted) {
                            final quotesProvider = Provider.of<QuotesProvider>(
                              context,
                              listen: false,
                            );
                            quotesProvider.refresh();
                            _updateDocuments();
                          }
                        },
                        type: ButtonType.outline,
                        icon: Icons.info_outline,
                      ),
                    ],
                    // More details button for quotes only - placed at bottom of card
                    if (type == 'quotes') ...[
                      const SizedBox(height: 12),
                      const Divider(color: Colors.white24),
                      const SizedBox(height: 8),
                      CustomButton(
                        text: 'More details',
                        onPressed: () async {
                          final deleted = await Navigator.push<bool>(
                            context,
                            MaterialPageRoute<bool>(
                              builder: (context) => QuoteDetailScreen(quote: document),
                            ),
                          );
                          // Documents will auto-refresh via provider
                          if (context.mounted) {
                            final quotesProvider = Provider.of<QuotesProvider>(
                              context,
                              listen: false,
                            );
                            quotesProvider.refresh();
                            _updateDocuments();
                          }
                          // Handle deletion if quote was deleted
                          if (deleted == true && context.mounted) {
                            final quotesProvider = Provider.of<QuotesProvider>(
                              context,
                              listen: false,
                            );
                            quotesProvider.refresh();
                            _updateDocuments();
                          }
                        },
                        type: ButtonType.outline,
                        icon: Icons.info_outline,
                      ),
                    ],
                    // More details button for invoices - placed at bottom of card
                    if (type == 'invoices') ...[
                      const SizedBox(height: 12),
                      const Divider(color: Colors.white24),
                      const SizedBox(height: 8),
                      CustomButton(
                        text: 'More details',
                        onPressed: () async {
                          final deleted = await Navigator.push<bool>(
                            context,
                            MaterialPageRoute<bool>(
                              builder: (context) => QuoteDetailScreen(quote: document),
                            ),
                          );
                          // Documents will auto-refresh via provider
                          if (context.mounted) {
                            final quotesProvider = Provider.of<QuotesProvider>(
                              context,
                              listen: false,
                            );
                            quotesProvider.refresh();
                            _updateDocuments();
                          }
                          // Handle deletion if invoice was deleted
                          if (deleted == true && context.mounted) {
                            final quotesProvider = Provider.of<QuotesProvider>(
                              context,
                              listen: false,
                            );
                            quotesProvider.refresh();
                            _updateDocuments();
                          }
                        },
                        type: ButtonType.outline,
                        icon: Icons.info_outline,
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

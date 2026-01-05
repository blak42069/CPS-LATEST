import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import '../providers/quotes_provider.dart';

import '../models/item_model.dart';
import '../models/quote_model.dart';
import '../models/user_model.dart';
import '../models/client_model.dart';
import '../services/auth_service.dart';
import '../services/item_service.dart';
import '../services/quote_service.dart';
import '../services/client_service.dart';
import '../utils/helpers.dart';
import '../utils/constants.dart';
import '../widgets/loading_indicator.dart';
import '../widgets/base_scaffold.dart';
import 'item_detail_screen.dart';

class EditQuoteScreen extends StatefulWidget {
  final QuoteModel quote;

  const EditQuoteScreen({super.key, required this.quote});

  @override
  State<EditQuoteScreen> createState() => _EditQuoteScreenState();
}

class _EditQuoteScreenState extends State<EditQuoteScreen> {
  // Items
  List<ItemModel> _availableItems = [];
  late List<QuoteItemModel> _selectedItems;
  bool _isAddingCustomItem = false;
  final _customItemDescController = TextEditingController();
  final _customItemPriceController = TextEditingController();

  // Quote details
  final _remarksController = TextEditingController();
  final _discountController = TextEditingController();
  final _termsController = TextEditingController();

  // Survey and terms options
  bool _includeSurveySection = true;
  bool _includeSurveyPhone = false;
  bool _includePreparerPhone = false;

  // Site survey completed by options
  bool _surveyCompletedByMe = true;
  final _surveyCompletedByNameController = TextEditingController();
  final _surveyCompletedByEmailController = TextEditingController();
  final _surveyCompletedByPhoneController = TextEditingController();

  bool _isLoading = false;
  String? _errorMessage;
  UserModel? _currentUser;
  QuoteModel? _fullQuote; // Store the fully loaded quote with all fields

  @override
  void initState() {
    super.initState();
    // Start with the quote passed in, but we'll reload it to ensure all fields are present
    _initializeFromQuote(widget.quote);
    _loadInitialData();
  }

  void _initializeFromQuote(QuoteModel quote) {
    // Initialize with quote data
    _selectedItems = List.from(quote.items);
    _remarksController.text = quote.remarks;
    _discountController.text = quote.discount.toStringAsFixed(2);
    _termsController.text = quote.termsAndConditions;
    _includeSurveySection = quote.includeSurveySection;
    _includeSurveyPhone = quote.includeSurveyPhone;
    _includePreparerPhone = quote.includePreparerPhone;
    _surveyCompletedByMe = quote.surveyCompletedByMe;
    _surveyCompletedByNameController.text = quote.surveyCompletedByName;
    _surveyCompletedByEmailController.text = quote.surveyCompletedByEmail;
    _surveyCompletedByPhoneController.text = quote.surveyCompletedByPhone;
    _fullQuote = quote; // Store the quote
  }

  Future<void> _loadInitialData() async {
    setState(() => _isLoading = true);
    try {
      final authService = Provider.of<AuthService>(context, listen: false);
      final itemService = Provider.of<ItemService>(context, listen: false);
      final quoteService = Provider.of<QuoteService>(context, listen: false);

      _currentUser = await authService.getCurrentUser();

      // CRITICAL: Reload the quote from database to ensure ALL fields are loaded
      // This fixes the issue where quotes from lists might not have all fields
      var reloadedQuote = await quoteService.getQuoteById(widget.quote.id);
      if (!mounted) {
        return; // Check if widget is still mounted before using context
      }

      if (reloadedQuote != null) {
        // CRITICAL FIX: If client contact info is missing, backfill from client model
        // This fixes quotes that were created before client contact fields were saved
        if (reloadedQuote.clientContactFirstName.isEmpty &&
            reloadedQuote.clientContactLastName.isEmpty &&
            reloadedQuote.clientContactPhone.isEmpty &&
            reloadedQuote.clientContactEmail.isEmpty &&
            reloadedQuote.clientVatNumber.isEmpty) {
          try {
            // Try to find the client and backfill the information
            if (!mounted) return; // Check again before using context
            final clientService = Provider.of<ClientService>(
              context,
              listen: false,
            );
            final allClients = await clientService.getAllClients();
            if (!mounted) return; // Check after async call
            final matchingClient = allClients.firstWhere(
              (client) =>
                  client.name.toLowerCase() ==
                  reloadedQuote!.clientName.toLowerCase(),
            );

            // Backfill missing client information from the client model
            reloadedQuote = reloadedQuote.copyWith(
              clientVatNumber: reloadedQuote.clientVatNumber.isEmpty
                  ? matchingClient.vatNumber
                  : reloadedQuote.clientVatNumber,
              clientLocation: reloadedQuote.clientLocation.isEmpty
                  ? matchingClient.location
                  : reloadedQuote.clientLocation,
              clientContactFirstName:
                  reloadedQuote.clientContactFirstName.isEmpty
                  ? matchingClient.contactFirstName
                  : reloadedQuote.clientContactFirstName,
              clientContactLastName: reloadedQuote.clientContactLastName.isEmpty
                  ? matchingClient.contactLastName
                  : reloadedQuote.clientContactLastName,
              clientContactPhone: reloadedQuote.clientContactPhone.isEmpty
                  ? matchingClient.contactPhone
                  : reloadedQuote.clientContactPhone,
              clientContactEmail: reloadedQuote.clientContactEmail.isEmpty
                  ? matchingClient.contactEmail
                  : reloadedQuote.clientContactEmail,
              surveyorName: reloadedQuote.surveyorName.isEmpty
                  ? matchingClient.surveyorName
                  : reloadedQuote.surveyorName,
              surveyorPhone: reloadedQuote.surveyorPhone.isEmpty
                  ? matchingClient.surveyorPhone
                  : reloadedQuote.surveyorPhone,
              surveyorEmail: reloadedQuote.surveyorEmail.isEmpty
                  ? matchingClient.surveyorEmail
                  : reloadedQuote.surveyorEmail,
            );
          } catch (e) {
            // If client not found, continue with the quote as-is
            // This is not critical - the quote will just have empty client fields
          }
        }

        _fullQuote = reloadedQuote;
        // Re-initialize with the fully loaded quote to ensure we have all data
        _initializeFromQuote(reloadedQuote!);
      }

      if (!mounted) return; // Check before next async call

      // Load all items and filter out discontinued items
      final allItems = await itemService.getAllItems();
      _availableItems = allItems.where((item) => !item.isDiscontinued).toList();

      setState(() => _isLoading = false);
    } catch (e) {
      setState(() {
        _errorMessage = 'Error loading data: ${e.toString()}';
        _isLoading = false;
      });
    }
  }

  double get _subtotal {
    return Helpers.roundCurrency(
      _selectedItems.fold(0.0, (sum, item) => sum + item.total),
    );
  }

  double get _discount {
    return Helpers.roundCurrency(
      double.tryParse(_discountController.text) ?? 0.0,
    );
  }

  double get _vat {
    return Helpers.roundCurrency(
      (_subtotal - _discount) * AppConstants.vatRate,
    );
  }

  double get _grandTotal {
    return Helpers.roundCurrency(_subtotal - _discount + _vat);
  }

  void _addItemToQuote(ItemModel item, {double profitMargin = 0.0}) {
    final existingIndex = _selectedItems.indexWhere(
      (i) => i.itemCode == item.supplierCode,
    );

    if (existingIndex != -1) {
      // Item already exists, increment quantity
      final existing = _selectedItems[existingIndex];
      _selectedItems[existingIndex] = existing.copyWith(
        quantity: existing.quantity + 1,
      );
    } else {
      // Add new item
      _selectedItems.add(
        QuoteItemModel(
          itemCode: item.supplierCode,
          description: item.description,
          quantity: 1,
          unitPrice: item.unitPrice,
          profitMarginPercentage: profitMargin,
        ),
      );
    }

    setState(() {});
  }

  void _addCustomItem() {
    if (_customItemDescController.text.isEmpty ||
        _customItemPriceController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please fill in all fields')),
      );
      return;
    }

    _selectedItems.add(
      QuoteItemModel(
        itemCode: 'CUSTOM-${const Uuid().v4().substring(0, 8)}',
        description: _customItemDescController.text.trim(),
        quantity: 1,
        unitPrice: double.parse(_customItemPriceController.text),
      ),
    );

    setState(() {
      _isAddingCustomItem = false;
      _customItemDescController.clear();
      _customItemPriceController.clear();
    });
  }

  void _updateItemQuantity(int index, int quantity) {
    if (quantity <= 0) {
      _removeItemFromQuote(index);
      return;
    }

    final item = _selectedItems[index];
    _selectedItems[index] = item.copyWith(quantity: quantity);
    setState(() {});
  }

  void _updateItemProfitMargin(int index, double percentage) {
    final item = _selectedItems[index];
    _selectedItems[index] = item.copyWith(profitMarginPercentage: percentage);
    setState(() {});
  }

  void _removeItemFromQuote(int index) {
    setState(() => _selectedItems.removeAt(index));
  }

  void _replaceItem(int index, ItemModel newItem) {
    final oldItem = _selectedItems[index];
    _selectedItems[index] = QuoteItemModel(
      itemCode: newItem.supplierCode,
      description: newItem.description,
      quantity: oldItem.quantity, // Keep the same quantity
      unitPrice: newItem.unitPrice,
      profitMarginPercentage:
          oldItem.profitMarginPercentage, // Keep the same profit margin
    );
    setState(() {});
  }

  Future<void> _saveQuote() async {
    if (_selectedItems.isEmpty) {
      setState(() => _errorMessage = 'Please add at least one item');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final quoteService = Provider.of<QuoteService>(context, listen: false);
      final clientService = Provider.of<ClientService>(context, listen: false);

      // CRITICAL FIX: Fetch the latest client information to ensure updated mobile and email are included
      // This ensures that when a client's information is updated, the quote reflects those changes
      ClientModel? latestClient;
      try {
        // Try to find the client by custCode first (most reliable)
        if (widget.quote.custCode.isNotEmpty) {
          final allClients = await clientService.getAllClients();
          latestClient = allClients.firstWhere(
            (client) => client.clientCode == widget.quote.custCode,
            orElse: () => allClients.firstWhere(
              (client) =>
                  client.name.toLowerCase() ==
                  widget.quote.clientName.toLowerCase(),
              orElse: () => throw Exception('Client not found'),
            ),
          );
        } else {
          // Fallback to finding by name
          final allClients = await clientService.getAllClients();
          latestClient = allClients.firstWhere(
            (client) =>
                client.name.toLowerCase() ==
                widget.quote.clientName.toLowerCase(),
            orElse: () => throw Exception('Client not found'),
          );
        }
      } catch (e) {
        // If client not found, continue with existing quote data
        // This is not critical - the quote will just use the existing client fields
        debugPrint('Could not find client to update quote: $e');
      }

      // Determine survey completed by info
      final surveyName = _surveyCompletedByMe
          ? _currentUser!.fullName
          : _surveyCompletedByNameController.text.trim();
      final surveyEmail = _surveyCompletedByMe
          ? _currentUser!.email ?? ''
          : _surveyCompletedByEmailController.text.trim();
      final surveyPhone = _surveyCompletedByMe
          ? _currentUser!.contactNumber ?? ''
          : _surveyCompletedByPhoneController.text.trim();

      // Determine preparer info (always use current user)
      final preparerName = _currentUser!.fullName;
      final preparerEmail = _currentUser!.email ?? '';
      final preparerPhone = _includePreparerPhone
          ? (_currentUser!.contactNumber ?? '')
          : '';

      // Recalculate totals based on updated items with proper rounding
      final newSubTotal = Helpers.roundCurrency(
        _selectedItems.fold(0.0, (sum, item) => sum + item.total),
      );
      final roundedDiscount = Helpers.roundCurrency(_discount);

      // Validate discount doesn't exceed subtotal
      if (roundedDiscount > newSubTotal) {
        setState(() {
          _isLoading = false;
          _errorMessage =
              'Discount cannot exceed the subtotal (${Helpers.formatCurrency(newSubTotal)})';
        });
        return;
      }

      final newVat = Helpers.roundCurrency(
        (newSubTotal - roundedDiscount) * AppConstants.vatRate,
      );
      final newTotal = Helpers.roundCurrency(
        (newSubTotal - roundedDiscount) + newVat,
      );

      // Create updated quote with recalculated totals
      // IMPORTANT: Use _fullQuote (reloaded from DB) to ensure ALL fields are preserved
      // CRITICAL FIX: Update client information with latest data from client model
      final baseQuote = _fullQuote ?? widget.quote;
      final updatedQuote = baseQuote.copyWith(
        items: _selectedItems,
        discount: _discount,
        remarks: _remarksController.text.trim(),
        termsAndConditions: _termsController.text.trim(),
        subTotal: newSubTotal,
        vat: newVat,
        total: newTotal,
        // Update client information with latest data from client model (if found)
        clientVatNumber: latestClient?.vatNumber ?? baseQuote.clientVatNumber,
        clientLocation: latestClient?.location ?? baseQuote.clientLocation,
        clientContactFirstName:
            latestClient?.contactFirstName ?? baseQuote.clientContactFirstName,
        clientContactLastName:
            latestClient?.contactLastName ?? baseQuote.clientContactLastName,
        clientContactPhone:
            latestClient?.contactPhone ?? baseQuote.clientContactPhone,
        clientContactEmail:
            latestClient?.contactEmail ?? baseQuote.clientContactEmail,
        surveyorName: latestClient?.surveyorName ?? baseQuote.surveyorName,
        surveyorPhone: latestClient?.surveyorPhone ?? baseQuote.surveyorPhone,
        surveyorEmail: latestClient?.surveyorEmail ?? baseQuote.surveyorEmail,
        // Survey and terms options
        includeSurveySection: _includeSurveySection,
        includeSurveyPhone: _includeSurveyPhone,
        includePreparerPhone: _includePreparerPhone,
        // Site survey completed by options
        surveyCompletedByMe: _surveyCompletedByMe,
        surveyCompletedByName: surveyName,
        surveyCompletedByEmail: surveyEmail,
        surveyCompletedByPhone: surveyPhone,
        preparerName: preparerName,
        preparerEmail: preparerEmail,
        preparerPhone: preparerPhone,
        // Preserve other fields
        // sameDeliveryAsInvoice, deliveryContactPerson, deliveryContactPhone, templateId
        // are all preserved automatically by copyWith since we're not passing them
      );

      // Update quote with version tracking
      if (!mounted) return;
      final quotesProvider = Provider.of<QuotesProvider>(
        context,
        listen: false,
      );
      await quoteService.updateQuoteWithVersion(
        quote: updatedQuote,
        updatedByUserName: _currentUser!.fullName,
        updatedByUserId: _currentUser!.id,
        changeDescription:
            'Quote edited: Items, discount, remarks, or terms updated',
      );

      // Notify provider to refresh quotes/invoices list
      await quotesProvider.refresh();

      if (!mounted) return;
      // Reload the quote to get the updated version
      final reloadedQuote = await quoteService.getQuoteById(widget.quote.id);
      if (!mounted) return;

      if (reloadedQuote != null) {
        // Return the updated quote to the caller so they can refresh
        Navigator.pop(context, reloadedQuote);
        Helpers.showSuccessSnackbar(context, 'Quote updated successfully');
      } else {
        // Still return the updated quote even if reload failed
        Navigator.pop(context, updatedQuote);
        Helpers.showSuccessSnackbar(context, 'Quote updated successfully');
      }
    } catch (e) {
      setState(() {
        _errorMessage = e.toString();
        _isLoading = false;
      });
      if (mounted) {
        Helpers.showErrorSnackbar(
          context,
          'Error updating quote: ${e.toString()}',
        );
      }
    }
  }

  void _showProductSelectionDialog() {
    showDialog<void>(
      context: context,
      builder: (context) => _ProductSearchDialog(
        items: _availableItems,
        onItemSelected: (item) {
          _addItemToQuote(item);
          Navigator.pop(context);
        },
      ),
    );
  }

  void _showReplaceItemDialog(int index) {
    showDialog<void>(
      context: context,
      builder: (context) => _ProductSearchDialog(
        items: _availableItems,
        onItemSelected: (item) {
          _replaceItem(index, item);
          Navigator.pop(context);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading && _availableItems.isEmpty) {
      return const LoadingIndicator(message: 'Loading data...');
    }

    return BaseScaffold(
      title: 'Edit Quote',
      currentScreen: 'edit_quote',
      showHomeButton: false,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isWideScreen = constraints.maxWidth > 800;
          final padding = isWideScreen ? 24.0 : 16.0;
          final maxContentWidth = isWideScreen ? 900.0 : double.infinity;

          return SingleChildScrollView(
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: maxContentWidth),
                child: Padding(
                  padding: EdgeInsets.all(padding),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Header with Material 3 styling
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: Theme.of(context).colorScheme.primaryContainer,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              'Edit Quote',
                              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                                    color: Theme.of(context)
                                        .colorScheme.onPrimaryContainer,
                                    fontWeight: FontWeight.w600,
                                  ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              widget.quote.docNumber,
                              style: Theme.of(context).textTheme.headlineMedium,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Make changes to your quote. All changes will be saved as a new version.',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: Theme.of(context).colorScheme.onSurfaceVariant,
                            ),
                      ),
                      const SizedBox(height: 24),

                      // Quote Info Card with Material 3 styling
                      Card(
                        elevation: 1,
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    Icons.description,
                                    color: Theme.of(context).colorScheme.primary,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Quote Information',
                                    style: Theme.of(context).textTheme.titleLarge,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              _buildInfoRow('Quote Number', widget.quote.docNumber),
                              const SizedBox(height: 8),
                              _buildInfoRow('Client', widget.quote.clientName),
                              const SizedBox(height: 8),
                              _buildInfoRow(
                                'Date',
                                Helpers.formatDate(widget.quote.date),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Error message with Material 3 styling
                      if (_errorMessage != null) ...[
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Theme.of(context)
                                .colorScheme
                                .errorContainer
                                .withValues(alpha: 0.3),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: Theme.of(context).colorScheme.error,
                              width: 1,
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.error_outline,
                                color: Theme.of(context).colorScheme.error,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  _errorMessage!,
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodyMedium
                                      ?.copyWith(
                                        color: Theme.of(context)
                                            .colorScheme.onErrorContainer,
                                      ),
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.close),
                                onPressed: () {
                                  setState(() => _errorMessage = null);
                                },
                                color: Theme.of(context).colorScheme.error,
                                tooltip: 'Dismiss',
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],

                      // Items Section with Material 3 styling
                      Card(
                        elevation: 1,
                        child: Padding(
                          padding: const EdgeInsets.all(16.0),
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
                                  Text(
                                    'Items',
                                    style: Theme.of(context).textTheme.titleLarge,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),

                              // Selected items
                              if (_selectedItems.isNotEmpty) ...[
                                ..._buildSelectedItemsList(),
                                const SizedBox(height: 16),
                              ],

                              // Add item buttons with Material 3 styling
                              Row(
                                children: [
                                  Expanded(
                                    child: FilledButton.icon(
                                      onPressed: _showProductSelectionDialog,
                                      icon: const Icon(Icons.inventory_2),
                                      label: const Text('Select from Catalog'),
                                      style: FilledButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 16,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      onPressed: () => setState(
                                        () =>
                                            _isAddingCustomItem =
                                                !_isAddingCustomItem,
                                      ),
                                      icon: const Icon(Icons.create),
                                      label: const Text('Add Custom Item'),
                                      style: OutlinedButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 16,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),

                      if (_isAddingCustomItem) ...[
                        const SizedBox(height: 16),
                        Card(
                          elevation: 1,
                          child: Padding(
                            padding: const EdgeInsets.all(16.0),
                            child: _buildCustomItemForm(),
                          ),
                        ),
                      ],

                      const SizedBox(height: 24),

                      // Discount Card with Material 3 styling
                      Card(
                        elevation: 1,
                        child: Padding(
                          padding: const EdgeInsets.all(16.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Discount',
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              const SizedBox(height: 12),
                              TextField(
                                controller: _discountController,
                                keyboardType: const TextInputType.numberWithOptions(
                                  decimal: true,
                                ),
                                decoration: InputDecoration(
                                  labelText: 'Discount Amount',
                                  hintText: '0.00',
                                  prefixText: 'R ',
                                  prefixIcon: const Icon(Icons.percent),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Remarks Card with Material 3 styling
                      Card(
                        elevation: 1,
                        child: Padding(
                          padding: const EdgeInsets.all(16.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Remarks',
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              const SizedBox(height: 12),
                              TextField(
                                controller: _remarksController,
                                maxLines: 4,
                                maxLength: 500,
                                decoration: InputDecoration(
                                  labelText: 'Remarks',
                                  hintText: 'Enter any additional remarks',
                                  helperText:
                                      '${_remarksController.text.length}/500 characters',
                                  prefixIcon: const Icon(Icons.note),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Terms and Conditions Card with Material 3 styling
                      Card(
                        elevation: 1,
                        child: Padding(
                          padding: const EdgeInsets.all(16.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Terms & Conditions',
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Customize the terms and conditions text that will appear on the quote.',
                                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                      color: Theme.of(context)
                                          .colorScheme.onSurfaceVariant,
                                    ),
                              ),
                              const SizedBox(height: 12),
                              TextField(
                                controller: _termsController,
                                maxLines: 3,
                                maxLength: 200,
                                decoration: InputDecoration(
                                  labelText: 'Terms and Conditions',
                                  hintText:
                                      'Enter terms and conditions (e.g., "Quotes valid for 60 days...")',
                                  helperText:
                                      '${_termsController.text.length}/200 characters',
                                  prefixIcon: const Icon(Icons.description),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Site Survey Section with Material 3 ExpansionTile
                      Card(
                        elevation: 1,
                        child: ExpansionTile(
                          leading: Icon(
                            Icons.assignment_ind,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                          title: Text(
                            'Site Survey Information',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          subtitle: Text(
                            _includeSurveySection
                                ? 'Survey section will be included'
                                : 'Survey section will be excluded',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          initiallyExpanded: _includeSurveySection,
                          children: [
                            Padding(
                              padding: const EdgeInsets.all(16.0),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // Toggle for including survey section
                                  SwitchListTile(
                                    contentPadding: EdgeInsets.zero,
                                    title: const Text(
                                      'Include "Site Survey Completed By:" section',
                                    ),
                                    subtitle: const Text(
                                      'Show who completed the site survey on the quote',
                                    ),
                                    value: _includeSurveySection,
                                    onChanged: (value) {
                                      setState(() => _includeSurveySection = value);
                                    },
                                  ),
                                  if (_includeSurveySection) ...[
                                    const Divider(height: 32),
                                    Text(
                                      'Who completed the site survey?',
                                      style: Theme.of(context).textTheme.titleMedium,
                                    ),
                                    const SizedBox(height: 16),
                                    // Segmented Button for survey completed by
                                    SegmentedButton<bool>(
                                      segments: const [
                                        ButtonSegment<bool>(
                                          value: true,
                                          label: Text('I completed it'),
                                          icon: Icon(Icons.person),
                                        ),
                                        ButtonSegment<bool>(
                                          value: false,
                                          label: Text('Someone else'),
                                          icon: Icon(Icons.person_outline),
                                        ),
                                      ],
                                      selected: {_surveyCompletedByMe},
                                      onSelectionChanged: (Set<bool> newSelection) {
                                        setState(() {
                                          _surveyCompletedByMe = newSelection.first;
                                        });
                                      },
                                    ),
                                    const SizedBox(height: 24),
                                    if (_surveyCompletedByMe)
                                      // Show current user info in a chip
                                      Container(
                                        padding: const EdgeInsets.all(16),
                                        decoration: BoxDecoration(
                                          color: Theme.of(context)
                                              .colorScheme
                                              .primaryContainer
                                              .withValues(alpha: 0.3),
                                          borderRadius: BorderRadius.circular(12),
                                          border: Border.all(
                                            color: Theme.of(context)
                                                .colorScheme
                                                .primaryContainer,
                                          ),
                                        ),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                Icon(
                                                  Icons.check_circle,
                                                  color: Theme.of(context)
                                                      .colorScheme
                                                      .primary,
                                                  size: 20,
                                                ),
                                                const SizedBox(width: 8),
                                                Text(
                                                  'Your Information',
                                                  style: Theme.of(context)
                                                      .textTheme
                                                      .labelLarge
                                                      ?.copyWith(
                                                        fontWeight: FontWeight.w600,
                                                      ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 12),
                                            _buildInfoRow(
                                              'Name',
                                              _currentUser?.fullName ?? 'Not available',
                                            ),
                                            const SizedBox(height: 8),
                                            _buildInfoRow(
                                              'Email',
                                              _currentUser?.email ?? 'Not available',
                                            ),
                                            if (_includeSurveyPhone &&
                                                _currentUser?.contactNumber != null &&
                                                _currentUser!.contactNumber!.isNotEmpty) ...[
                                              const SizedBox(height: 8),
                                              _buildInfoRow(
                                                'Mobile',
                                                _currentUser!.contactNumber!,
                                              ),
                                            ],
                                          ],
                                        ),
                                      )
                                    else ...[
                                      // Form for someone else
                                      TextField(
                                        controller: _surveyCompletedByNameController,
                                        decoration: const InputDecoration(
                                          labelText: 'Full Name',
                                          hintText: 'Enter first and last name',
                                          prefixIcon: Icon(Icons.person),
                                        ),
                                      ),
                                      const SizedBox(height: 16),
                                      TextField(
                                        controller:
                                            _surveyCompletedByEmailController,
                                        decoration: const InputDecoration(
                                          labelText: 'Email Address',
                                          hintText: 'Enter email address',
                                          prefixIcon: Icon(Icons.email),
                                        ),
                                        keyboardType: TextInputType.emailAddress,
                                      ),
                                      const SizedBox(height: 16),
                                      TextField(
                                        controller:
                                            _surveyCompletedByPhoneController,
                                        decoration: const InputDecoration(
                                          labelText: 'Mobile Number',
                                          hintText: 'Enter mobile number',
                                          prefixIcon: Icon(Icons.phone),
                                        ),
                                        keyboardType: TextInputType.phone,
                                      ),
                                    ],
                                    const SizedBox(height: 24),
                                    SwitchListTile(
                                      contentPadding: EdgeInsets.zero,
                                      title: const Text(
                                        'Include Mobile Number',
                                      ),
                                      subtitle: const Text(
                                        'Show mobile number of person who completed survey',
                                      ),
                                      value: _includeSurveyPhone,
                                      onChanged: (value) {
                                        setState(() => _includeSurveyPhone = value);
                                      },
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Quote Prepared By Section with Material 3 ExpansionTile
                      Card(
                        elevation: 1,
                        child: ExpansionTile(
                          leading: Icon(
                            Icons.edit_document,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                          title: Text(
                            'Quote Prepared By',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          subtitle: Text(
                            _includePreparerPhone
                                ? 'Your phone number will be shown'
                                : 'Your phone number will be hidden',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          children: [
                            Padding(
                              padding: const EdgeInsets.all(16.0),
                              child: SwitchListTile(
                                contentPadding: EdgeInsets.zero,
                                title: const Text(
                                  'Include your Mobile Number',
                                ),
                                subtitle: const Text(
                                  'Show your contact number on the quote document',
                                ),
                                value: _includePreparerPhone,
                                onChanged: (value) {
                                  setState(() => _includePreparerPhone = value);
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),

                      // Totals Summary Card with Material 3 styling
                      Card(
                        elevation: 3,
                        color: Theme.of(context).colorScheme.primaryContainer,
                        child: Padding(
                          padding: const EdgeInsets.all(20.0),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    Icons.receipt_long,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onPrimaryContainer,
                                  ),
                                  const SizedBox(width: 12),
                                  Text(
                                    'Quote Summary',
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleLarge
                                        ?.copyWith(
                                          color: Theme.of(context)
                                              .colorScheme
                                              .onPrimaryContainer,
                                        ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 20),
                              _buildTotalRow(
                                'Sub Total',
                                Helpers.formatCurrency(_subtotal),
                                isBold: false,
                              ),
                              const SizedBox(height: 8),
                              _buildTotalRow(
                                'Discount',
                                '-${Helpers.formatCurrency(_discount)}',
                                isBold: false,
                                isDiscount: true,
                              ),
                              const Divider(height: 32),
                              _buildTotalRow(
                                'VAT (15%)',
                                Helpers.formatCurrency(_vat),
                                isBold: false,
                              ),
                              const SizedBox(height: 8),
                              _buildTotalRow(
                                'Grand Total',
                                Helpers.formatCurrency(_grandTotal),
                                isBold: true,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 32),

                      // Action Buttons with Material 3 styling
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _isLoading
                                  ? null
                                  : () {
                                      Navigator.pop(context);
                                    },
                              icon: const Icon(Icons.cancel_outlined),
                              label: const Text('Cancel'),
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(vertical: 16),
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            flex: 2,
                            child: FilledButton.icon(
                              onPressed: _isLoading ? null : _saveQuote,
                              icon: _isLoading
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Icon(Icons.save),
                              label: Text(_isLoading ? 'Saving...' : 'Save Changes'),
                              style: FilledButton.styleFrom(
                                padding: const EdgeInsets.symmetric(vertical: 16),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 100,
          child: Text(
            '$label:',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w500,
                ),
          ),
        ),
      ],
    );
  }

  Widget _buildTotalRow(
    String label,
    String value, {
    required bool isBold,
    bool isDiscount = false,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
                color: Theme.of(context).colorScheme.onPrimaryContainer,
              ),
        ),
        Text(
          value,
          style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
                color: isDiscount
                    ? Theme.of(context).colorScheme.error
                    : Theme.of(context).colorScheme.onPrimaryContainer,
                fontSize: isBold ? 20 : null,
              ),
        ),
      ],
    );
  }

  List<Widget> _buildSelectedItemsList() {
    return List.generate(_selectedItems.length, (index) {
      final item = _selectedItems[index];
      return Card(
        margin: const EdgeInsets.only(bottom: 12),
        child: Padding(
          padding: const EdgeInsets.all(12),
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
                          item.description,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        Text('Code: ${item.itemCode}'),
                        Text(
                          'Unit Price: ${Helpers.formatCurrency(item.unitPrice)}',
                        ),
                      ],
                    ),
                  ),
                  Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.swap_horiz, color: Colors.blue),
                        onPressed: () => _showReplaceItemDialog(index),
                        tooltip: 'Replace Item',
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete, color: Colors.red),
                        onPressed: () => _removeItemFromQuote(index),
                        tooltip: 'Remove Item',
                      ),
                    ],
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
                        const Text('Quantity:', style: TextStyle(fontSize: 12)),
                        Row(
                          children: [
                            IconButton(
                              icon: const Icon(Icons.remove),
                              onPressed: item.quantity > 1
                                  ? () => _updateItemQuantity(
                                      index,
                                      item.quantity - 1,
                                    )
                                  : null,
                            ),
                            SizedBox(
                              width: 60,
                              child: TextField(
                                textAlign: TextAlign.center,
                                keyboardType: TextInputType.number,
                                controller: TextEditingController(
                                  text: '${item.quantity}',
                                ),
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                ),
                                decoration: const InputDecoration(
                                  border: OutlineInputBorder(),
                                  contentPadding: EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 8,
                                  ),
                                  isDense: true,
                                ),
                                onSubmitted: (value) {
                                  final quantity = int.tryParse(value);
                                  if (quantity != null && quantity > 0) {
                                    _updateItemQuantity(index, quantity);
                                  }
                                },
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.add),
                              onPressed: () =>
                                  _updateItemQuantity(index, item.quantity + 1),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    'Total: ${Helpers.formatCurrency(item.total)}',
                    style: const TextStyle(fontWeight: FontWeight.bold),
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
                          'Profit Margin %:',
                          style: Theme.of(context).textTheme.labelMedium,
                        ),
                        const SizedBox(height: 8),
                        // Material Design 3 Slider with stop indicators
                        Row(
                          children: [
                            Expanded(
                              child: SliderTheme(
                                data: SliderTheme.of(context).copyWith(
                                  // Stop indicators (tick marks) - show every 5%
                                  tickMarkShape: const RoundSliderTickMarkShape(
                                    tickMarkRadius: 3,
                                  ),
                                  activeTickMarkColor: Theme.of(context)
                                      .colorScheme
                                      .primary
                                      .withValues(alpha: 0.7),
                                  inactiveTickMarkColor: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant
                                      .withValues(alpha: 0.4),
                                  // Track colors - active (left) and inactive (right)
                                  activeTrackColor:
                                      Theme.of(context).colorScheme.primary,
                                  inactiveTrackColor: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant
                                      .withValues(alpha: 0.3),
                                  // Handle/Thumb styling
                                  thumbShape: const RoundSliderThumbShape(
                                    enabledThumbRadius: 12,
                                    pressedElevation: 6,
                                  ),
                                  thumbColor: Colors.white,
                                  overlayShape: const RoundSliderOverlayShape(
                                    overlayRadius: 20,
                                  ),
                                  overlayColor: Theme.of(context)
                                      .colorScheme
                                      .primary
                                      .withValues(alpha: 0.1),
                                  // Value indicator (label)
                                  valueIndicatorColor:
                                      Theme.of(context).colorScheme.primary,
                                  valueIndicatorTextStyle: TextStyle(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onPrimary,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  showValueIndicator: ShowValueIndicator.onDrag,
                                  // Track shape
                                  trackShape: const RoundedRectSliderTrackShape(),
                                ),
                                child: Slider(
                                  value: item.profitMarginPercentage,
                                  min: 0,
                                  max: 100,
                                  // Stop indicators every 5% (0, 5, 10, ..., 100)
                                  divisions: 20,
                                  // Value label displayed on the handle
                                  label:
                                      '${item.profitMarginPercentage.toStringAsFixed(1)}%',
                                  onChanged: (value) =>
                                      _updateItemProfitMargin(index, value),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            SizedBox(
                              width: 80,
                              child: TextField(
                                textAlign: TextAlign.center,
                                keyboardType: const TextInputType.numberWithOptions(
                                  decimal: true,
                                ),
                                controller: TextEditingController(
                                  text: item.profitMarginPercentage.toStringAsFixed(1),
                                )..selection = TextSelection.fromPosition(
                                    TextPosition(
                                      offset: item.profitMarginPercentage
                                          .toStringAsFixed(1)
                                          .length,
                                    ),
                                  ),
                                style: Theme.of(context).textTheme.bodyMedium,
                                decoration: InputDecoration(
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 12,
                                  ),
                                  suffixText: '%',
                                  suffixStyle: Theme.of(context).textTheme.bodySmall,
                                ),
                                onSubmitted: (value) {
                                  final percentage = double.tryParse(value);
                                  if (percentage != null &&
                                      percentage >= 0 &&
                                      percentage <= 100) {
                                    _updateItemProfitMargin(index, percentage);
                                  }
                                },
                              ),
                            ),
                          ],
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
    });
  }

  Widget _buildCustomItemForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Custom Item Details',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _customItemDescController,
          decoration: const InputDecoration(
            labelText: 'Item Description',
            hintText: 'Enter item description',
            prefixIcon: Icon(Icons.description),
            helperText: 'Required',
          ),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _customItemPriceController,
          decoration: const InputDecoration(
            labelText: 'Unit Price',
            hintText: '0.00',
            prefixIcon: Icon(Icons.payments),
            prefixText: 'R ',
            helperText: 'Required',
          ),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
        ),
        const SizedBox(height: 24),
        FilledButton.icon(
          onPressed: _addCustomItem,
          icon: const Icon(Icons.add),
          label: const Text('Add Custom Item'),
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 16),
          ),
        ),
      ],
    );
  }

  @override
  void dispose() {
    _customItemDescController.dispose();
    _customItemPriceController.dispose();
    _remarksController.dispose();
    _discountController.dispose();
    _termsController.dispose();
    _surveyCompletedByNameController.dispose();
    _surveyCompletedByEmailController.dispose();
    _surveyCompletedByPhoneController.dispose();
    super.dispose();
  }
}

// Product search dialog widget
class _ProductSearchDialog extends StatefulWidget {
  final List<ItemModel> items;
  final void Function(ItemModel) onItemSelected;

  const _ProductSearchDialog({
    required this.items,
    required this.onItemSelected,
  });

  @override
  State<_ProductSearchDialog> createState() => _ProductSearchDialogState();
}

class _ProductSearchDialogState extends State<_ProductSearchDialog> {
  final TextEditingController _searchController = TextEditingController();
  List<ItemModel> _filteredItems = [];

  @override
  void initState() {
    super.initState();
    _filteredItems = widget.items;
    _searchController.addListener(_filterItems);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _filterItems() {
    final query = _searchController.text.toLowerCase();
    setState(() {
      if (query.isEmpty) {
        _filteredItems = widget.items;
      } else {
        _filteredItems = widget.items.where((item) {
          return item.description.toLowerCase().contains(query) ||
              item.supplierCode.toLowerCase().contains(query) ||
              (item.modelNumber != null &&
                  item.modelNumber!.toLowerCase().contains(query));
        }).toList();
      }
    });
  }

  void _showItemDetailsModal(BuildContext context, ItemModel item) {
    showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) => Dialog(
        insetPadding: const EdgeInsets.all(16),
        child: Container(
          width: double.infinity,
          constraints: BoxConstraints(
            maxWidth: 900,
            maxHeight: MediaQuery.of(context).size.height * 0.9,
          ),
          child: Column(
            children: [
              // Header with back button
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                decoration: BoxDecoration(
                  color: AppConstants.primaryColor,
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(12),
                    topRight: Radius.circular(12),
                  ),
                ),
                child: Row(
                  children: [
                    Tooltip(
                      message: 'Back to select item',
                      child: IconButton(
                        icon: const Icon(Icons.arrow_back, color: Colors.white),
                        onPressed: () => Navigator.pop(dialogContext),
                      ),
                    ),
                    const Expanded(
                      child: Text(
                        'Item Details',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.white),
                      onPressed: () => Navigator.pop(dialogContext),
                    ),
                  ],
                ),
              ),
              // Item detail content
              Expanded(
                  child: ClipRRect(
                    borderRadius: const BorderRadius.only(
                      bottomLeft: Radius.circular(12),
                      bottomRight: Radius.circular(12),
                    ),
                    child: ItemDetailScreen(
                      item: item,
                      backText: 'Back',
                    ),
                  ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      child: Container(
        width: MediaQuery.of(context).size.width * 0.9,
        height: MediaQuery.of(context).size.height * 0.8,
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // Title and close button
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Search Products',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 16),
            // Search field
            TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Search by description, code, or model number...',
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                filled: true,
                fillColor: Colors.grey.shade100,
              ),
              autofocus: true,
            ),
            const SizedBox(height: 16),
            // Results count
            if (_searchController.text.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  '${_filteredItems.length} product(s) found',
                  style: TextStyle(color: Colors.grey.shade600, fontSize: 14),
                ),
              ),
            // Products list
            Expanded(
              child: _filteredItems.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.search_off,
                            size: 64,
                            color: Colors.grey.shade400,
                          ),
                          const SizedBox(height: 16),
                          Text(
                            _searchController.text.isEmpty
                                ? 'Start typing to search for products'
                                : 'No products found matching "${_searchController.text}"',
                            style: TextStyle(
                              fontSize: 16,
                              color: Colors.grey.shade600,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    )
                  : ListView.separated(
                      itemCount: _filteredItems.length,
                      separatorBuilder: (context, index) =>
                          const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final item = _filteredItems[index];
                        return ListTile(
                          title: Text(
                            item.description,
                            style: const TextStyle(fontWeight: FontWeight.w500),
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Code: ${item.supplierCode}'),
                              if (item.supplierName.isNotEmpty)
                                Text('Supplier: ${item.supplierName}'),
                              if (item.modelNumber != null &&
                                  item.modelNumber!.isNotEmpty &&
                                  !item.noModelNumber)
                                Text('Model: ${item.modelNumber}'),
                              if (item.categoryName != null)
                                Text('Category: ${item.categoryName}'),
                              if (item.manufacturerUrl != null &&
                                  item.manufacturerUrl!.isNotEmpty)
                                Row(
                                  children: [
                                    Icon(
                                      Icons.link,
                                      size: 14,
                                      color: Colors.blue,
                                    ),
                                    const SizedBox(width: 4),
                                    Flexible(
                                      child: Text(
                                        'Manufacturer Info Available',
                                        style: TextStyle(
                                          color: Colors.blue,
                                          fontSize: 12,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                              Text(
                                'Price: ${Helpers.formatCurrency(item.unitPrice)}',
                                style: TextStyle(
                                  color: Colors.green.shade700,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(
                                  Icons.info_outline,
                                  color: Colors.blue,
                                ),
                                onPressed: () =>
                                    _showItemDetailsModal(context, item),
                                tooltip: 'View Item Details',
                              ),
                              const Icon(
                                Icons.add_circle,
                                color: Colors.orange,
                              ),
                            ],
                          ),
                          onTap: () => widget.onItemSelected(item),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

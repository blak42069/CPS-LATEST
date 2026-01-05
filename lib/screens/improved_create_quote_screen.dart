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
import '../services/user_preferences_service.dart';
import '../services/document_number_service.dart';
import '../utils/helpers.dart';
import '../utils/constants.dart';
import '../widgets/loading_indicator.dart';
import '../widgets/base_scaffold.dart';
import '../widgets/navigation_back_button.dart';
import 'quote_detail_screen.dart';
import 'item_detail_screen.dart';
import 'client_detail_screen.dart';
import 'add_item_screen.dart';
import '../services/permission_service.dart';

class ImprovedCreateQuoteScreen extends StatefulWidget {
  final ClientModel? preSelectedClient;

  const ImprovedCreateQuoteScreen({super.key, this.preSelectedClient});

  @override
  State<ImprovedCreateQuoteScreen> createState() =>
      _ImprovedCreateQuoteScreenState();
}

class _ImprovedCreateQuoteScreenState extends State<ImprovedCreateQuoteScreen> {
  // Step tracking
  int _currentStep =
      0; // 0: Select Client, 1: Add Items, 2: Options, 3: Review & Create

  // Client selection
  List<ClientModel> _availableClients = [];
  List<ClientModel> _filteredClients = [];
  ClientModel? _selectedClient;
  bool _isCreatingNewClient = false;
  bool _isSearchingClients = false;
  bool _isGridView = true; // Default to grid view
  String _sortMode = 'name_asc'; // Default sort: name A-Z
  final _clientSearchController = TextEditingController();
  final _companyNameController = TextEditingController();
  final _locationController = TextEditingController();
  final _vatNumberController = TextEditingController();
  final _contactPersonController = TextEditingController();
  final _mobileNoController = TextEditingController();
  final _emailAddressController = TextEditingController();

  // Delivery address options
  bool _sameDeliveryAsInvoice = true; // Default to same as invoice address
  bool _expandDeliveryAddress =
      false; // Track if delivery address section should be expanded
  final _deliveryAddressController = TextEditingController();
  final _deliveryContactPersonController = TextEditingController();
  final _deliveryContactPhoneController = TextEditingController();
  final _deliveryContactEmailController = TextEditingController();

  // Site survey completed by options
  bool _surveyCompletedByMe = true;
  final _surveyCompletedByNameController = TextEditingController();
  final _surveyCompletedByEmailController = TextEditingController();
  final _surveyCompletedByPhoneController = TextEditingController();

  // Items
  List<ItemModel> _availableItems = [];
  final List<QuoteItemModel> _selectedItems = [];
  bool _isAddingCustomItem = false;
  final _customItemDescController = TextEditingController();
  final _customItemPriceController = TextEditingController();

  // Quote details
  final _remarksController = TextEditingController();
  final _discountController = TextEditingController(text: '0.00');

  // Survey and terms options
  bool _includeSurveySection = true;
  bool _includeSurveyPhone = false;
  bool _includePreparerPhone = false;
  final _termsController = TextEditingController(
    text:
        'Quotes valid for 60 days from quotation date. Our standard T\'s & C\'s apply',
  );

  bool _isLoading = false;
  String? _errorMessage;
  UserModel? _currentUser;

  @override
  void initState() {
    super.initState();
    // Pre-select client if provided
    if (widget.preSelectedClient != null) {
      _selectedClient = widget.preSelectedClient;
      // Don't skip to step 1 yet - wait for data to load first
    }
    _loadInitialData();
    _loadDefaultDiscount();
  }

  Future<void> _loadDefaultDiscount() async {
    try {
      final authService = Provider.of<AuthService>(context, listen: false);
      final currentUser = await authService.getCurrentUser();

      if (currentUser != null) {
        final preferencesService = UserPreferencesService();
        final preferences = await preferencesService.getOrCreatePreferences(
          currentUser.id,
        );

        // Set default discount from preferences
        _discountController.text = preferences.defaultDiscount.toStringAsFixed(
          2,
        );
      }
    } catch (e) {
      // If loading preferences fails, keep the default 0.00
      // No need to show error to user as this is not critical
    }
  }

  Future<void> _loadInitialData() async {
    setState(() => _isLoading = true);
    try {
      final authService = Provider.of<AuthService>(context, listen: false);
      final clientService = Provider.of<ClientService>(context, listen: false);
      final itemService = Provider.of<ItemService>(context, listen: false);

      _currentUser = await authService.getCurrentUser();
      final allClients = await clientService.getAllClients();
      _availableClients = _sortClients(allClients);
      _filteredClients = _availableClients;

      // If a client was pre-selected, ensure it's in the available clients list
      // and properly selected (in case the client data was refreshed)
      if (widget.preSelectedClient != null) {
        final preSelectedClientId = widget.preSelectedClient!.id;
        final matchingClient = _availableClients.firstWhere(
          (client) => client.id == preSelectedClientId,
          orElse: () => widget.preSelectedClient!,
        );
        _selectedClient = matchingClient;
        // Skip to step 1 only after items are loaded
        _currentStep = 1;
      }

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

  Future<void> _refreshItems() async {
    try {
      final itemService = Provider.of<ItemService>(context, listen: false);
      final allItems = await itemService.getAllItems();
      if (mounted) {
        setState(() {
          _availableItems = allItems.where((item) => !item.isDiscontinued).toList();
        });
      }
    } catch (e) {
      // Silently handle error - items list will remain as is
      if (mounted) {
        debugPrint('Error refreshing items: $e');
      }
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

  double _calculateDiscountPercentage() {
    if (_subtotal == 0) return 0.0;
    return (_discount / _subtotal) * 100;
  }

  void _selectClient(ClientModel client) {
    setState(() {
      _selectedClient = client;
      _isCreatingNewClient = false;
      _isSearchingClients = false;
      _clientSearchController.clear();
      _currentStep = 1; // Move to items step
    });
  }

  void _filterClients(String query) {
    setState(() {
      List<ClientModel> clientsToFilter = _availableClients;

      if (query.isNotEmpty) {
        clientsToFilter = _availableClients
            .where(
              (client) =>
                  client.name.toLowerCase().contains(query.toLowerCase()) ||
                  client.address.toLowerCase().contains(query.toLowerCase()) ||
                  client.contactPerson.toLowerCase().contains(
                    query.toLowerCase(),
                  ),
            )
            .toList();
      }

      _filteredClients = _sortClients(clientsToFilter);
    });
  }

  List<ClientModel> _sortClients(List<ClientModel> clients) {
    final sorted = List<ClientModel>.from(clients);

    switch (_sortMode) {
      case 'name_asc':
        sorted.sort(
          (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
        );
        break;
      case 'name_desc':
        sorted.sort(
          (a, b) => b.name.toLowerCase().compareTo(a.name.toLowerCase()),
        );
        break;
      case 'cc_asc':
        sorted.sort((a, b) {
          // Extract numeric part from CC number (e.g., CC0001 -> 1)
          final aNum = _extractCCNumber(a.clientCode);
          final bNum = _extractCCNumber(b.clientCode);
          return aNum.compareTo(bNum);
        });
        break;
      case 'cc_desc':
        sorted.sort((a, b) {
          final aNum = _extractCCNumber(a.clientCode);
          final bNum = _extractCCNumber(b.clientCode);
          return bNum.compareTo(aNum);
        });
        break;
    }

    return sorted;
  }

  int _extractCCNumber(String clientCode) {
    // Extract numeric part from CC number (e.g., "CC0001" -> 1, "CC0123" -> 123)
    final match = RegExp(r'\d+').firstMatch(clientCode);
    if (match != null) {
      return int.tryParse(match.group(0) ?? '0') ?? 0;
    }
    return 0;
  }

  Future<void> _createNewClient() async {
    if (_companyNameController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter company name')),
      );
      return;
    }

    if (_locationController.text.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Please enter location')));
      return;
    }

    // Verify user is logged in
    if (_currentUser == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('You must be logged in to create a client'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    final newClient = ClientModel(
      id: const Uuid().v4(),
      name: _companyNameController.text.trim(),
      address: _locationController.text.trim(),
      vatNumber: _vatNumberController.text.trim(),
      contactFirstName: _contactPersonController.text.trim(),
      contactPhone: _mobileNoController.text.trim(),
      contactEmail: _emailAddressController.text.trim(),
    );

    try {
      // Save the new client to the database immediately
      final clientService = Provider.of<ClientService>(context, listen: false);
      final savedClient = await clientService.addClient(newClient);

      // Add to available clients list
      if (mounted) {
        setState(() {
          _availableClients.add(savedClient);
          _filteredClients = _availableClients;
          _selectedClient = savedClient;
          _isCreatingNewClient = false;
          _isSearchingClients = false;
          _clientSearchController.clear();
          // Clear form fields
          _companyNameController.clear();
          _locationController.clear();
          _vatNumberController.clear();
          _contactPersonController.clear();
          _mobileNoController.clear();
          _emailAddressController.clear();
          _currentStep = 1; // Move to items step
          _isLoading = false;
        });

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Client created and saved successfully'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);

        // Extract meaningful error message
        String errorMsg = e.toString();
        if (errorMsg.contains('You do not have permission')) {
          errorMsg =
              'You do not have permission to create clients. Please contact your administrator.';
        }

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error saving client: $errorMsg'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 5),
          ),
        );
      }
    }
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

  String _getAddItemTooltip() {
    return "If you're not seeing the item/product/service you would like to quote the user on, "
        "click this button. If you're not a super admin user, it will take you to register a new item "
        "as you would for a normal item, and then once you're done, it will send a request to add/create "
        "this new item or service to the database. If you have rights to add an item to the database, "
        "it will take you directly to register this new item.";
  }

  Future<void> _handleAddNewItemToDatabase() async {
    try {
      final permissionService = PermissionService();
      final isSuperAdmin = await permissionService.isSuperAdmin();

      // Check if widget is still mounted before using context
      if (!mounted) return;

      // Navigate to AddItemScreen
      // If not super admin, the screen will handle creating a request instead
      final result = await Navigator.push<ItemModel?>(
        context,
        MaterialPageRoute(
          builder: (context) => AddItemScreen(
            isRequestMode: !isSuperAdmin,
            onItemAdded: (item) {
              // Refresh items list when returning
              _refreshItems();
              // Optionally add the item to the quote if it was successfully added
              if (isSuperAdmin) {
                _addItemToQuote(item);
              }
            },
          ),
        ),
      );

      // If item was added successfully and user is super admin, show success message
      if (!mounted) return;
      
      if (isSuperAdmin && result != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Item added successfully to database'),
            backgroundColor: Colors.green,
          ),
        );
      } else if (!isSuperAdmin) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Item request submitted. An admin will review and approve it.'),
            backgroundColor: Colors.blue,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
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

  void _updateItemProfitMargin(int index, double percentage) {
    final item = _selectedItems[index];
    _selectedItems[index] = item.copyWith(profitMarginPercentage: percentage);
    setState(() {});
  }

  void _removeItemFromQuote(int index) {
    setState(() => _selectedItems.removeAt(index));
  }

  Future<void> _createQuote() async {
    if (_selectedClient == null || _selectedItems.isEmpty) {
      setState(() => _errorMessage = 'Please select a client and add items');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a client and add items')),
      );
      return;
    }

    // Validate current user
    if (_currentUser == null) {
      setState(() {
        _errorMessage = 'User not authenticated. Please log in again.';
        _isLoading = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('User not authenticated. Please log in again.'),
        ),
      );
      return;
    }

    // Validate client code
    if (_selectedClient!.clientCode.isEmpty) {
      setState(() {
        _errorMessage =
            'Client code is missing. Please ensure the client has a valid code.';
        _isLoading = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Client code is missing. Please ensure the client has a valid code.',
          ),
        ),
      );
      return;
    }

    // Validate delivery address if different from invoice address
    if (!_sameDeliveryAsInvoice) {
      if (_deliveryAddressController.text.trim().isEmpty) {
        setState(() {
          _errorMessage =
              'Please enter a delivery address or select "Same as Invoice Address"';
          _expandDeliveryAddress =
              true; // Auto-expand the delivery address section
        });
        // Navigate to options step to show the error
        _currentStep = 2;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Please enter a delivery address or select "Same as Invoice Address"',
            ),
          ),
        );
        return;
      }
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final quoteService = Provider.of<QuoteService>(context, listen: false);

      // Note: Client is already saved to database when created in Step 1
      // No need to save again here

      // Generate document number using the new service
      final documentNumberService = DocumentNumberService();
      final clientCode = _selectedClient!.clientCode;
      final docNumber = await documentNumberService.generateQuoteNumber(
        clientCode,
      );

      // Determine delivery address and contact info
      final deliveryAddr = _sameDeliveryAsInvoice
          ? _selectedClient!.address
          : _deliveryAddressController.text.trim();
      final deliveryContactPerson = _sameDeliveryAsInvoice
          ? (_selectedClient!.contactFirstName.isNotEmpty
                ? _selectedClient!.contactFirstName
                : _selectedClient!.contactPerson)
          : _deliveryContactPersonController.text.trim();
      final deliveryContactPhone = _sameDeliveryAsInvoice
          ? _selectedClient!.contactPhone
          : _deliveryContactPhoneController.text.trim();
      final deliveryContactEmail = _sameDeliveryAsInvoice
          ? _selectedClient!.contactEmail
          : _deliveryContactEmailController.text.trim();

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

      // Create quote
      final quote = QuoteModel(
        docNumber: docNumber,
        custCode: clientCode,
        date: DateTime.now(),
        clientName: _selectedClient!.name,
        clientAddress: _selectedClient!.address,
        deliveryAddress: deliveryAddr,
        createdByUserName: _currentUser!.fullName,
        createdByUserId: _currentUser!.id, // Add user ID
        items: _selectedItems,
        discount: _discount,
        remarks: _remarksController.text.trim(),
        documentType: 'quote',
        clientVatNumber: _selectedClient!.vatNumber,
        clientLocation: _selectedClient!.location,
        clientContactFirstName: _selectedClient!.contactFirstName,
        clientContactLastName: _selectedClient!.contactLastName,
        clientContactPhone: _selectedClient!.contactPhone,
        clientContactEmail: _selectedClient!.contactEmail,
        surveyorName: _selectedClient!.surveyorName,
        surveyorEmail: _selectedClient!.surveyorEmail,
        preparerName: preparerName,
        preparerEmail: preparerEmail,
        preparerPhone: preparerPhone,
        // Survey and terms options
        includeSurveySection: _includeSurveySection,
        includeSurveyPhone: _includeSurveyPhone,
        includePreparerPhone: _includePreparerPhone,
        termsAndConditions: _termsController.text.trim(),
        // Delivery address options
        sameDeliveryAsInvoice: _sameDeliveryAsInvoice,
        deliveryContactPerson: deliveryContactPerson,
        deliveryContactPhone: deliveryContactPhone,
        deliveryContactEmail: deliveryContactEmail,
        // Site survey completed by options
        surveyCompletedByMe: _surveyCompletedByMe,
        surveyCompletedByName: surveyName,
        surveyCompletedByEmail: surveyEmail,
        surveyCompletedByPhone: surveyPhone,
      );

      if (!mounted) return;
      final quotesProvider = Provider.of<QuotesProvider>(
        context,
        listen: false,
      );
      final savedQuote = await quoteService.createQuote(quote);

      // Notify provider to refresh quotes/invoices list
      await quotesProvider.refresh();

      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute<void>(
          builder: (context) => QuoteDetailScreen(quote: savedQuote),
        ),
      );
    } catch (e) {
      setState(() {
        _errorMessage = e.toString();
        _isLoading = false;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to create quote: ${e.toString()}'),
            backgroundColor: Theme.of(context).colorScheme.error,
            duration: const Duration(seconds: 5),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Show loading indicator if loading initial data (step 0) or if pre-selected client and still loading
    if (_isLoading &&
        (_currentStep == 0 ||
            (widget.preSelectedClient != null && _availableItems.isEmpty))) {
      return const LoadingIndicator(message: 'Loading data...');
    }

    return BaseScaffold(
      title: 'Create Quote',
      currentScreen: 'create_quote',
      showHomeButton: false,
      body: _buildStepContent(),
    );
  }

  Widget _buildStepContent() {
    switch (_currentStep) {
      case 0:
        return _buildClientSelectionStep();
      case 1:
        return _buildItemsStep();
      case 2:
        return _buildOptionsStep();
      case 3:
        return _buildReviewStep();
      default:
        return const SizedBox();
    }
  }

  Widget _buildClientSelectionStep() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWideScreen = constraints.maxWidth > 800;
        final padding = isWideScreen ? 24.0 : 16.0;
        final maxContentWidth = isWideScreen ? 900.0 : double.infinity;

        return Stack(
          children: [
            SingleChildScrollView(
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: maxContentWidth),
                  child: Padding(
                    padding: EdgeInsets.all(padding),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Step Header with Material 3 styling
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: Theme.of(
                                  context,
                                ).colorScheme.primaryContainer,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                'Step 1 of 4',
                                style: Theme.of(context).textTheme.labelLarge
                                    ?.copyWith(
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.onPrimaryContainer,
                                      fontWeight: FontWeight.w600,
                                    ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'Select or Create Client',
                                style: Theme.of(
                                  context,
                                ).textTheme.headlineMedium,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Choose an existing client or create a new one to continue.',
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                              ),
                        ),
                        const SizedBox(height: 24),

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
                                          color: Theme.of(
                                            context,
                                          ).colorScheme.onErrorContainer,
                                        ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                        ],

                        // Search Section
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
                                      Icons.search,
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.primary,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      'Search Existing Clients',
                                      style: Theme.of(
                                        context,
                                      ).textTheme.titleLarge,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 16),
                                if (!_isSearchingClients)
                                  FilledButton.icon(
                                    onPressed: () => setState(() {
                                      _isSearchingClients = true;
                                      _filteredClients = _availableClients;
                                    }),
                                    icon: const Icon(Icons.search),
                                    label: const Text('Search Clients'),
                                  )
                                else ...[
                                  TextField(
                                    controller: _clientSearchController,
                                    autofocus: true,
                                    decoration: InputDecoration(
                                      hintText:
                                          'Search by name, address, or contact...',
                                      prefixIcon: const Icon(Icons.search),
                                      suffixIcon: IconButton(
                                        icon: const Icon(Icons.close),
                                        onPressed: () => setState(() {
                                          _isSearchingClients = false;
                                          _clientSearchController.clear();
                                          _filteredClients = _availableClients;
                                        }),
                                      ),
                                    ),
                                    onChanged: _filterClients,
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),

                        // View Toggle and Sort Controls
                        if ((_isSearchingClients
                                ? _filteredClients
                                : _availableClients)
                            .isNotEmpty)
                          Card(
                            elevation: 1,
                            child: Padding(
                              padding: const EdgeInsets.all(16.0),
                              child: Row(
                                children: [
                                  // View Toggle
                                  SegmentedButton<bool>(
                                    segments: const [
                                      ButtonSegment<bool>(
                                        value: true,
                                        label: Text('Grid'),
                                        icon: Icon(Icons.grid_view),
                                      ),
                                      ButtonSegment<bool>(
                                        value: false,
                                        label: Text('List'),
                                        icon: Icon(Icons.list),
                                      ),
                                    ],
                                    selected: {_isGridView},
                                    onSelectionChanged:
                                        (Set<bool> newSelection) {
                                          setState(() {
                                            _isGridView = newSelection.first;
                                          });
                                        },
                                  ),
                                  const Spacer(),
                                  // Sort Dropdown
                                  MenuAnchor(
                                    builder: (context, controller, child) {
                                      return FilledButton.icon(
                                        onPressed: () {
                                          if (controller.isOpen) {
                                            controller.close();
                                          } else {
                                            controller.open();
                                          }
                                        },
                                        icon: const Icon(Icons.sort),
                                        label: const Text('Sort'),
                                      );
                                    },
                                    menuChildren: [
                                      MenuItemButton(
                                        onPressed: () {
                                          setState(() {
                                            _sortMode = 'name_asc';
                                            _filterClients(
                                              _clientSearchController.text,
                                            );
                                          });
                                        },
                                        child: Row(
                                          children: [
                                            Icon(
                                              Icons.arrow_upward,
                                              size: 18,
                                              color: _sortMode == 'name_asc'
                                                  ? Theme.of(
                                                      context,
                                                    ).colorScheme.primary
                                                  : null,
                                            ),
                                            const SizedBox(width: 8),
                                            const Text('Name (A-Z)'),
                                          ],
                                        ),
                                      ),
                                      MenuItemButton(
                                        onPressed: () {
                                          setState(() {
                                            _sortMode = 'name_desc';
                                            _filterClients(
                                              _clientSearchController.text,
                                            );
                                          });
                                        },
                                        child: Row(
                                          children: [
                                            Icon(
                                              Icons.arrow_downward,
                                              size: 18,
                                              color: _sortMode == 'name_desc'
                                                  ? Theme.of(
                                                      context,
                                                    ).colorScheme.primary
                                                  : null,
                                            ),
                                            const SizedBox(width: 8),
                                            const Text('Name (Z-A)'),
                                          ],
                                        ),
                                      ),
                                      const Divider(),
                                      MenuItemButton(
                                        onPressed: () {
                                          setState(() {
                                            _sortMode = 'cc_asc';
                                            _filterClients(
                                              _clientSearchController.text,
                                            );
                                          });
                                        },
                                        child: Row(
                                          children: [
                                            Icon(
                                              Icons.arrow_upward,
                                              size: 18,
                                              color: _sortMode == 'cc_asc'
                                                  ? Theme.of(
                                                      context,
                                                    ).colorScheme.primary
                                                  : null,
                                            ),
                                            const SizedBox(width: 8),
                                            const Text(
                                              'CC Number (Low to High)',
                                            ),
                                          ],
                                        ),
                                      ),
                                      MenuItemButton(
                                        onPressed: () {
                                          setState(() {
                                            _sortMode = 'cc_desc';
                                            _filterClients(
                                              _clientSearchController.text,
                                            );
                                          });
                                        },
                                        child: Row(
                                          children: [
                                            Icon(
                                              Icons.arrow_downward,
                                              size: 18,
                                              color: _sortMode == 'cc_desc'
                                                  ? Theme.of(
                                                      context,
                                                    ).colorScheme.primary
                                                  : null,
                                            ),
                                            const SizedBox(width: 8),
                                            const Text(
                                              'CC Number (High to Low)',
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        const SizedBox(height: 16),

                        // Clients List
                        if (_isSearchingClients && _filteredClients.isEmpty)
                          Card(
                            elevation: 1,
                            child: Padding(
                              padding: const EdgeInsets.all(24.0),
                              child: Column(
                                children: [
                                  Icon(
                                    Icons.search_off,
                                    size: 48,
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.onSurfaceVariant,
                                  ),
                                  const SizedBox(height: 16),
                                  Text(
                                    'No clients found',
                                    style: Theme.of(
                                      context,
                                    ).textTheme.titleMedium,
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'Try adjusting your search terms or create a new client.',
                                    style: Theme.of(
                                      context,
                                    ).textTheme.bodyMedium,
                                    textAlign: TextAlign.center,
                                  ),
                                ],
                              ),
                            ),
                          )
                        else if ((_isSearchingClients
                                ? _filteredClients
                                : _availableClients)
                            .isNotEmpty)
                          _isGridView
                              ? _buildClientsGrid(
                                  _isSearchingClients
                                      ? _filteredClients
                                      : _availableClients,
                                )
                              : Column(
                                  children:
                                      (_isSearchingClients
                                              ? _filteredClients
                                              : _availableClients)
                                          .map(
                                            (client) => Padding(
                                              padding: const EdgeInsets.only(
                                                bottom: 12,
                                              ),
                                              child: _buildClientCard(client),
                                            ),
                                          )
                                          .toList(),
                                ),

                        const SizedBox(height: 24),

                        // Create New Client Section
                        Card(
                          elevation: 1,
                          child: ExpansionTile(
                            leading: Icon(
                              Icons.add_business,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                            title: Text(
                              'Create New Client',
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            subtitle: const Text(
                              'Add a new client to your database',
                            ),
                            initiallyExpanded: _isCreatingNewClient,
                            onExpansionChanged: (expanded) {
                              setState(() => _isCreatingNewClient = expanded);
                            },
                            children: [
                              Padding(
                                padding: const EdgeInsets.all(16.0),
                                child: _buildNewClientForm(),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            NavigationBackButton(
              backText: 'Back to Home',
              onPressed: () => Navigator.pop(context),
            ),
          ],
        );
      },
    );
  }

  Widget _buildClientsGrid(List<ClientModel> clients) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final crossAxisCount = constraints.maxWidth > 600 ? 3 : 2;
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 1.2,
          ),
          itemCount: clients.length,
          itemBuilder: (context, index) {
            return _buildClientGridCard(clients[index]);
          },
        );
      },
    );
  }

  Widget _buildClientGridCard(ClientModel client) {
    final isSelected = _selectedClient?.id == client.id;
    return Card(
      elevation: isSelected ? 4 : 1,
      color: isSelected
          ? Theme.of(
              context,
            ).colorScheme.primaryContainer.withValues(alpha: 0.3)
          : null,
      child: InkWell(
        onTap: () => _selectClient(client),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: isSelected
                      ? Theme.of(context).colorScheme.primary
                      : Theme.of(context).colorScheme.surfaceContainerHighest,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.business,
                  color: isSelected
                      ? Theme.of(context).colorScheme.onPrimary
                      : Theme.of(context).colorScheme.onSurfaceVariant,
                  size: 28,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                client.name,
                style: Theme.of(
                  context,
                ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 4),
              if (client.clientCode.isNotEmpty)
                Text(
                  client.clientCode,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                  textAlign: TextAlign.center,
                ),
              if (isSelected) ...[
                const SizedBox(height: 8),
                Icon(
                  Icons.check_circle,
                  color: Theme.of(context).colorScheme.primary,
                  size: 24,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildClientCard(ClientModel client) {
    final isSelected = _selectedClient?.id == client.id;
    return Card(
      elevation: isSelected ? 4 : 1,
      color: isSelected
          ? Theme.of(
              context,
            ).colorScheme.primaryContainer.withValues(alpha: 0.3)
          : null,
      child: InkWell(
        onTap: () => _selectClient(client),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: isSelected
                      ? Theme.of(context).colorScheme.primary
                      : Theme.of(context).colorScheme.surfaceContainerHighest,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.business,
                  color: isSelected
                      ? Theme.of(context).colorScheme.onPrimary
                      : Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      client.name,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      client.address,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (isSelected)
                Icon(
                  Icons.check_circle,
                  color: Theme.of(context).colorScheme.primary,
                  size: 28,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNewClientForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Required Information',
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _companyNameController,
          decoration: const InputDecoration(
            labelText: 'Company Name',
            hintText: "Enter the company's name",
            prefixIcon: Icon(Icons.business),
            helperText: 'Required',
          ),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _locationController,
          decoration: const InputDecoration(
            labelText: 'Location / Address',
            hintText: "Enter the company's location or address",
            prefixIcon: Icon(Icons.location_on),
            helperText: 'Required',
          ),
          maxLines: 2,
        ),
        const SizedBox(height: 24),
        Text(
          'Optional Information',
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _vatNumberController,
          decoration: const InputDecoration(
            labelText: 'VAT Number',
            hintText: "Enter the company's VAT number",
            prefixIcon: Icon(Icons.badge),
          ),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _contactPersonController,
          decoration: const InputDecoration(
            labelText: 'Contact Person',
            hintText: "Enter first and last name",
            prefixIcon: Icon(Icons.person),
          ),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _mobileNoController,
          decoration: const InputDecoration(
            labelText: 'Mobile Number',
            hintText: "Enter mobile number",
            prefixIcon: Icon(Icons.phone),
          ),
          keyboardType: TextInputType.phone,
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _emailAddressController,
          decoration: const InputDecoration(
            labelText: 'Email Address',
            hintText: "Enter email address",
            prefixIcon: Icon(Icons.email),
          ),
          keyboardType: TextInputType.emailAddress,
        ),
        const SizedBox(height: 24),
        FilledButton.icon(
          onPressed: _createNewClient,
          icon: const Icon(Icons.add),
          label: const Text('Create Client'),
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 16),
          ),
        ),
      ],
    );
  }

  Widget _buildItemsStep() {
    return LayoutBuilder(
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
                    // Step Header
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: Theme.of(
                              context,
                            ).colorScheme.primaryContainer,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            'Step 2 of 4',
                            style: Theme.of(context).textTheme.labelLarge
                                ?.copyWith(
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onPrimaryContainer,
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Add Items to Quote',
                            style: Theme.of(context).textTheme.headlineMedium,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    // Client info chip
                    if (_selectedClient != null)
                      Chip(
                        avatar: Icon(
                          Icons.business,
                          size: 18,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        label: Text(
                          _selectedClient!.name,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ),
                    const SizedBox(height: 24),

                    // Selected items summary card
                    if (_selectedItems.isNotEmpty) ...[
                      Card(
                        elevation: 2,
                        child: Padding(
                          padding: const EdgeInsets.all(16.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    Icons.shopping_cart,
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.primary,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Items in Quote (${_selectedItems.length})',
                                    style: Theme.of(
                                      context,
                                    ).textTheme.titleLarge,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              ..._buildSelectedItemsList(),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                    ],

                    // Add item buttons
                    Card(
                      elevation: 1,
                      child: Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'Add Items',
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            const SizedBox(height: 16),
                            Row(
                              children: [
                                Expanded(
                                  child: FilledButton.icon(
                                    onPressed: () =>
                                        _showProductSelectionDialog(),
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
                                  child: Tooltip(
                                    message: _getAddItemTooltip(),
                                    waitDuration: const Duration(seconds: 1),
                                    child: OutlinedButton.icon(
                                      onPressed: _handleAddNewItemToDatabase,
                                      icon: const Icon(Icons.create),
                                      label: const Text('add new item to database'),
                                      style: OutlinedButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 16,
                                        ),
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

                    // Custom item form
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

                    // Empty state
                    if (_selectedItems.isEmpty) ...[
                      const SizedBox(height: 32),
                      Center(
                        child: Column(
                          children: [
                            Icon(
                              Icons.inventory_2_outlined,
                              size: 64,
                              color: Theme.of(
                                context,
                              ).colorScheme.onSurfaceVariant,
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'No items added yet',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Add items from the catalog or create a custom item',
                              style: Theme.of(context).textTheme.bodyMedium,
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                    ],

                    const SizedBox(height: 32),

                    // Navigation buttons
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => setState(() => _currentStep = 0),
                            icon: const Icon(Icons.arrow_back),
                            label: const Text('Back'),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 16),
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          flex: 2,
                          child: FilledButton.icon(
                            onPressed: _selectedItems.isEmpty
                                ? null
                                : () => setState(() => _currentStep = 2),
                            icon: const Icon(Icons.arrow_forward),
                            label: const Text('Continue to Options'),
                            style: FilledButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 16),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  List<Widget> _buildSelectedItemsList() {
    return List.generate(_selectedItems.length, (index) {
      final item = _selectedItems[index];
      // Find the original item to get its image
      ItemModel? originalItem;
      try {
        originalItem = _availableItems.firstWhere(
          (availableItem) => availableItem.supplierCode == item.itemCode,
        );
      } catch (e) {
        try {
          originalItem = _availableItems.firstWhere(
            (availableItem) => availableItem.description == item.description,
          );
        } catch (e) {
          originalItem = null;
        }
      }
      final hasImage =
          originalItem != null &&
          originalItem.images != null &&
          originalItem.images!.isNotEmpty;

      return Card(
        elevation: 1,
        margin: const EdgeInsets.only(bottom: 12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (hasImage)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.network(
                        originalItem.images!.first,
                        width: 40,
                        height: 40,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) {
                          return Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: Theme.of(
                                context,
                              ).colorScheme.primaryContainer,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Center(
                              child: Text(
                                '${index + 1}',
                                style: Theme.of(context).textTheme.labelLarge
                                    ?.copyWith(
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.onPrimaryContainer,
                                      fontWeight: FontWeight.bold,
                                    ),
                              ),
                            ),
                          );
                        },
                        loadingBuilder: (context, child, loadingProgress) {
                          if (loadingProgress == null) return child;
                          return Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: Theme.of(
                                context,
                              ).colorScheme.primaryContainer,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Center(
                              child: CircularProgressIndicator(
                                value:
                                    loadingProgress.expectedTotalBytes != null
                                    ? loadingProgress.cumulativeBytesLoaded /
                                          loadingProgress.expectedTotalBytes!
                                    : null,
                                strokeWidth: 2,
                              ),
                            ),
                          );
                        },
                      ),
                    )
                  else
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.primaryContainer,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Center(
                        child: Text(
                          '${index + 1}',
                          style: Theme.of(context).textTheme.labelLarge
                              ?.copyWith(
                                color: Theme.of(
                                  context,
                                ).colorScheme.onPrimaryContainer,
                                fontWeight: FontWeight.bold,
                              ),
                        ),
                      ),
                    ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.description,
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Unit Price: ${Helpers.formatCurrency(item.unitPrice)}',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                              ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(
                      Icons.delete_outline,
                      color: Theme.of(context).colorScheme.error,
                    ),
                    onPressed: () => _removeItemFromQuote(index),
                    tooltip: 'Remove item',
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
                                  ? () {
                                      final updated = item.copyWith(
                                        quantity: item.quantity - 1,
                                      );
                                      setState(
                                        () => _selectedItems[index] = updated,
                                      );
                                    }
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
                                    final updated = item.copyWith(
                                      quantity: quantity,
                                    );
                                    setState(
                                      () => _selectedItems[index] = updated,
                                    );
                                  }
                                },
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.add),
                              onPressed: () {
                                final updated = item.copyWith(
                                  quantity: item.quantity + 1,
                                );
                                setState(() => _selectedItems[index] = updated);
                              },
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
                                  activeTickMarkColor: Theme.of(
                                    context,
                                  ).colorScheme.primary.withValues(alpha: 0.7),
                                  inactiveTickMarkColor: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant
                                      .withValues(alpha: 0.4),
                                  // Track colors - active (left) and inactive (right)
                                  activeTrackColor: Theme.of(
                                    context,
                                  ).colorScheme.primary,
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
                                  overlayColor: Theme.of(
                                    context,
                                  ).colorScheme.primary.withValues(alpha: 0.1),
                                  // Value indicator (label)
                                  valueIndicatorColor: Theme.of(
                                    context,
                                  ).colorScheme.primary,
                                  valueIndicatorTextStyle: TextStyle(
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.onPrimary,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  showValueIndicator: ShowValueIndicator.onDrag,
                                  // Track shape
                                  trackShape:
                                      const RoundedRectSliderTrackShape(),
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
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                controller:
                                    TextEditingController(
                                        text: item.profitMarginPercentage
                                            .toStringAsFixed(1),
                                      )
                                      ..selection = TextSelection.fromPosition(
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
                                  suffixStyle: Theme.of(
                                    context,
                                  ).textTheme.bodySmall,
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

  void _showProductSelectionDialog() {
    // Ensure items are loaded before showing dialog
    if (_availableItems.isEmpty && _isLoading) {
      Helpers.showErrorSnackbar(
        context,
        'Please wait while products are loading...',
      );
      return;
    }

    if (_availableItems.isEmpty) {
      Helpers.showErrorSnackbar(
        context,
        'No products available. Please try again.',
      );
      return;
    }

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

  Widget _buildOptionsStep() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWideScreen = constraints.maxWidth > 800;
        final padding = isWideScreen ? 24.0 : 16.0;
        final maxContentWidth = isWideScreen ? 900.0 : double.infinity;

        return Stack(
          children: [
            SingleChildScrollView(
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: maxContentWidth),
                  child: Padding(
                    padding: EdgeInsets.all(padding),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Step Header with Material 3 styling
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: Theme.of(
                                  context,
                                ).colorScheme.primaryContainer,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                'Step 3 of 4',
                                style: Theme.of(context).textTheme.labelLarge
                                    ?.copyWith(
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.onPrimaryContainer,
                                      fontWeight: FontWeight.w600,
                                    ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'Quote Options',
                                style: Theme.of(
                                  context,
                                ).textTheme.headlineMedium,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Customize your quote settings. Expand sections as needed.',
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                              ),
                        ),
                        const SizedBox(height: 24),

                        // Error message display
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
                                          color: Theme.of(
                                            context,
                                          ).colorScheme.onErrorContainer,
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

                        // Expandable Sections using Material 3 ExpansionTiles
                        // Site Survey Section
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
                                        setState(
                                          () => _includeSurveySection = value,
                                        );
                                      },
                                    ),
                                    if (_includeSurveySection) ...[
                                      const Divider(height: 32),
                                      Text(
                                        'Who completed the site survey?',
                                        style: Theme.of(
                                          context,
                                        ).textTheme.titleMedium,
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
                                        onSelectionChanged:
                                            (Set<bool> newSelection) {
                                              setState(() {
                                                _surveyCompletedByMe =
                                                    newSelection.first;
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
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                            border: Border.all(
                                              color: Theme.of(
                                                context,
                                              ).colorScheme.primaryContainer,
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
                                                    color: Theme.of(
                                                      context,
                                                    ).colorScheme.primary,
                                                    size: 20,
                                                  ),
                                                  const SizedBox(width: 8),
                                                  Text(
                                                    'Your Information',
                                                    style: Theme.of(context)
                                                        .textTheme
                                                        .labelLarge
                                                        ?.copyWith(
                                                          fontWeight:
                                                              FontWeight.w600,
                                                        ),
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 12),
                                              _buildInfoRow(
                                                'Name',
                                                _currentUser?.fullName ??
                                                    'Not available',
                                              ),
                                              const SizedBox(height: 8),
                                              _buildInfoRow(
                                                'Email',
                                                _currentUser?.email ??
                                                    'Not available',
                                              ),
                                              if (_includeSurveyPhone &&
                                                  _currentUser?.contactNumber !=
                                                      null &&
                                                  _currentUser!
                                                      .contactNumber!
                                                      .isNotEmpty) ...[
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
                                          controller:
                                              _surveyCompletedByNameController,
                                          decoration: const InputDecoration(
                                            labelText: 'Full Name',
                                            hintText:
                                                'Enter first and last name',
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
                                          keyboardType:
                                              TextInputType.emailAddress,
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
                                          setState(
                                            () => _includeSurveyPhone = value,
                                          );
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

                        // Quote Prepared By Section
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
                                    setState(
                                      () => _includePreparerPhone = value,
                                    );
                                  },
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Delivery Address Section
                        Card(
                          elevation: 1,
                          child: ExpansionTile(
                            leading: Icon(
                              Icons.local_shipping,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                            title: Text(
                              'Delivery Address',
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            subtitle: Text(
                              _sameDeliveryAsInvoice
                                  ? 'Same as invoice address'
                                  : 'Different delivery address',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            initiallyExpanded:
                                !_sameDeliveryAsInvoice ||
                                _expandDeliveryAddress,
                            onExpansionChanged: (expanded) {
                              if (expanded) {
                                setState(() => _expandDeliveryAddress = true);
                              }
                            },
                            children: [
                              Padding(
                                padding: const EdgeInsets.all(16.0),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Specify where the items should be delivered. This can be different from the invoice address.',
                                      style: Theme.of(
                                        context,
                                      ).textTheme.bodyMedium,
                                    ),
                                    const SizedBox(height: 16),
                                    SwitchListTile(
                                      contentPadding: EdgeInsets.zero,
                                      title: const Text(
                                        'Same as Invoice Address',
                                      ),
                                      subtitle: const Text(
                                        'Use the client\'s invoice address for delivery',
                                      ),
                                      value: _sameDeliveryAsInvoice,
                                      onChanged: (value) {
                                        setState(() {
                                          _sameDeliveryAsInvoice = value;
                                          // Clear error message and expansion flag when switching to same address
                                          if (value) {
                                            _errorMessage = null;
                                            _expandDeliveryAddress = false;
                                          }
                                        });
                                      },
                                    ),
                                    if (!_sameDeliveryAsInvoice) ...[
                                      const Divider(height: 32),
                                      Text(
                                        'Custom Delivery Address',
                                        style: Theme.of(
                                          context,
                                        ).textTheme.titleMedium,
                                      ),
                                      const SizedBox(height: 16),
                                      TextField(
                                        controller: _deliveryAddressController,
                                        decoration: InputDecoration(
                                          labelText: 'Delivery Address',
                                          hintText: 'Enter delivery address',
                                          prefixIcon: const Icon(
                                            Icons.location_on,
                                          ),
                                          helperText:
                                              'Required if different from invoice address',
                                          errorText:
                                              _errorMessage != null &&
                                                  _errorMessage!.contains(
                                                    'delivery address',
                                                  )
                                              ? 'Delivery address is required'
                                              : null,
                                        ),
                                        maxLines: 3,
                                        onChanged: (value) {
                                          // Clear error when user starts typing
                                          if (value.trim().isNotEmpty &&
                                              _errorMessage != null &&
                                              _errorMessage!.contains(
                                                'delivery address',
                                              )) {
                                            setState(() {
                                              _errorMessage = null;
                                            });
                                          }
                                        },
                                      ),
                                      const SizedBox(height: 16),
                                      TextField(
                                        controller:
                                            _deliveryContactPersonController,
                                        decoration: const InputDecoration(
                                          labelText: 'Contact Person',
                                          hintText: 'Enter contact person name',
                                          prefixIcon: Icon(Icons.person),
                                        ),
                                      ),
                                      const SizedBox(height: 16),
                                      TextField(
                                        controller:
                                            _deliveryContactPhoneController,
                                        decoration: const InputDecoration(
                                          labelText: 'Contact Phone',
                                          hintText:
                                              'Enter contact phone number',
                                          prefixIcon: Icon(Icons.phone),
                                        ),
                                        keyboardType: TextInputType.phone,
                                      ),
                                      const SizedBox(height: 16),
                                      TextField(
                                        controller:
                                            _deliveryContactEmailController,
                                        decoration: const InputDecoration(
                                          labelText: 'Contact Email',
                                          hintText:
                                              'Enter contact email address',
                                          prefixIcon: Icon(Icons.email),
                                        ),
                                        keyboardType:
                                            TextInputType.emailAddress,
                                      ),
                                    ] else ...[
                                      const SizedBox(height: 16),
                                      Container(
                                        padding: const EdgeInsets.all(16),
                                        decoration: BoxDecoration(
                                          color: Theme.of(context)
                                              .colorScheme
                                              .primaryContainer
                                              .withValues(alpha: 0.3),
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                          border: Border.all(
                                            color: Theme.of(
                                              context,
                                            ).colorScheme.primaryContainer,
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
                                                  color: Theme.of(
                                                    context,
                                                  ).colorScheme.primary,
                                                  size: 20,
                                                ),
                                                const SizedBox(width: 8),
                                                Text(
                                                  'Using Invoice Address',
                                                  style: Theme.of(context)
                                                      .textTheme
                                                      .labelLarge
                                                      ?.copyWith(
                                                        fontWeight:
                                                            FontWeight.w600,
                                                      ),
                                                ),
                                              ],
                                            ),
                                            if (_selectedClient != null) ...[
                                              const SizedBox(height: 12),
                                              _buildInfoRow(
                                                'Address',
                                                _selectedClient!.address,
                                              ),
                                              if (_selectedClient!
                                                      .contactFirstName
                                                      .isNotEmpty ||
                                                  _selectedClient!
                                                      .contactPerson
                                                      .isNotEmpty) ...[
                                                const SizedBox(height: 8),
                                                _buildInfoRow(
                                                  'Contact',
                                                  _selectedClient!
                                                          .contactFirstName
                                                          .isNotEmpty
                                                      ? (_selectedClient!
                                                                .contactLastName
                                                                .isNotEmpty
                                                            ? '${_selectedClient!.contactFirstName} ${_selectedClient!.contactLastName}'
                                                            : _selectedClient!
                                                                  .contactFirstName)
                                                      : _selectedClient!
                                                            .contactPerson,
                                                ),
                                              ],
                                              if (_selectedClient!
                                                  .contactPhone
                                                  .isNotEmpty) ...[
                                                const SizedBox(height: 8),
                                                _buildInfoRow(
                                                  'Phone',
                                                  _selectedClient!.contactPhone,
                                                ),
                                              ],
                                            ],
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
                        const SizedBox(height: 16),

                        // Terms & Conditions
                        Card(
                          elevation: 1,
                          child: ExpansionTile(
                            leading: Icon(
                              Icons.description,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                            title: Text(
                              'Terms & Conditions',
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            subtitle: Text(
                              '${_termsController.text.length}/200 characters',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            initiallyExpanded: false,
                            children: [
                              Padding(
                                padding: const EdgeInsets.all(16.0),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Customize the terms and conditions text that will appear on the quote.',
                                      style: Theme.of(
                                        context,
                                      ).textTheme.bodyMedium,
                                    ),
                                    const SizedBox(height: 16),
                                    TextField(
                                      controller: _termsController,
                                      maxLines: 4,
                                      maxLength: 200,
                                      decoration: InputDecoration(
                                        hintText:
                                            'Enter terms and conditions (e.g., "Quotes valid for 60 days...")',
                                        helperText:
                                            '${_termsController.text.length}/200 characters',
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Discount Section
                        Card(
                          elevation: 1,
                          child: ExpansionTile(
                            leading: Icon(
                              Icons.discount,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                            title: Text(
                              'Discount',
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            subtitle: Text(
                              _discount > 0
                                  ? '${Helpers.formatCurrency(_discount)} (${_calculateDiscountPercentage().toStringAsFixed(1)}%)'
                                  : 'No discount applied',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            initiallyExpanded: _discount > 0,
                            children: [
                              Padding(
                                padding: const EdgeInsets.all(16.0),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Enter a discount amount (optional). This will be deducted from the subtotal before VAT calculation.',
                                      style: Theme.of(
                                        context,
                                      ).textTheme.bodyMedium,
                                    ),
                                    const SizedBox(height: 16),
                                    TextField(
                                      controller: _discountController,
                                      keyboardType:
                                          const TextInputType.numberWithOptions(
                                            decimal: true,
                                          ),
                                      decoration: const InputDecoration(
                                        labelText: 'Discount Amount',
                                        hintText: '0.00',
                                        prefixText: 'R ',
                                      ),
                                    ),
                                    if (_subtotal > 0 && _discount > 0) ...[
                                      const SizedBox(height: 16),
                                      Container(
                                        padding: const EdgeInsets.all(12),
                                        decoration: BoxDecoration(
                                          color: Theme.of(context)
                                              .colorScheme
                                              .primaryContainer
                                              .withValues(alpha: 0.3),
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceBetween,
                                          children: [
                                            Text(
                                              'Discount Percentage:',
                                              style: Theme.of(
                                                context,
                                              ).textTheme.bodyMedium,
                                            ),
                                            Text(
                                              '${_calculateDiscountPercentage().toStringAsFixed(2)}% of subtotal',
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .bodyLarge
                                                  ?.copyWith(
                                                    fontWeight: FontWeight.bold,
                                                    color: Theme.of(
                                                      context,
                                                    ).colorScheme.primary,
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
                        const SizedBox(height: 16),

                        // Remarks Section
                        Card(
                          elevation: 1,
                          child: ExpansionTile(
                            leading: Icon(
                              Icons.note,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                            title: Text(
                              'Remarks',
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            subtitle: Text(
                              _remarksController.text.isEmpty
                                  ? 'No remarks added'
                                  : '${_remarksController.text.length}/500 characters',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            initiallyExpanded: false,
                            children: [
                              Padding(
                                padding: const EdgeInsets.all(16.0),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Add any additional remarks or notes that should appear on the quote.',
                                      style: Theme.of(
                                        context,
                                      ).textTheme.bodyMedium,
                                    ),
                                    const SizedBox(height: 16),
                                    TextField(
                                      controller: _remarksController,
                                      maxLines: 5,
                                      maxLength: 500,
                                      decoration: InputDecoration(
                                        hintText:
                                            'Enter remarks or notes (e.g., delivery instructions, special requirements...)',
                                        helperText:
                                            '${_remarksController.text.length}/500 characters',
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 32),

                        // Navigation buttons with Material 3 styling
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () =>
                                    setState(() => _currentStep = 1),
                                icon: const Icon(Icons.arrow_back),
                                label: const Text('Back'),
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 16,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              flex: 2,
                              child: FilledButton.icon(
                                onPressed: () =>
                                    setState(() => _currentStep = 3),
                                icon: const Icon(Icons.arrow_forward),
                                label: const Text('Continue to Review'),
                                style: FilledButton.styleFrom(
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
              ),
            ),
            NavigationBackButton(
              backText: widget.preSelectedClient != null
                  ? 'Back to ${widget.preSelectedClient!.name}'
                  : 'Back to Home',
              onPressed: () {
                if (widget.preSelectedClient != null) {
                  Navigator.pushReplacement<void, void>(
                    context,
                    MaterialPageRoute<void>(
                      builder: (context) =>
                          ClientDetailScreen(client: widget.preSelectedClient!),
                    ),
                  );
                } else {
                  Navigator.pop(context);
                }
              },
            ),
          ],
        );
      },
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 80,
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
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500),
          ),
        ),
      ],
    );
  }

  Widget _buildReviewStep() {
    return LayoutBuilder(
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
                    // Step Header
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: Theme.of(
                              context,
                            ).colorScheme.primaryContainer,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            'Step 4 of 4',
                            style: Theme.of(context).textTheme.labelLarge
                                ?.copyWith(
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onPrimaryContainer,
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Review & Create Quote',
                            style: Theme.of(context).textTheme.headlineMedium,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Review all details before creating your quote.',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 32),

                    // Client Information Card
                    Card(
                      elevation: 2,
                      child: Padding(
                        padding: const EdgeInsets.all(20.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.business,
                                  color: Theme.of(context).colorScheme.primary,
                                ),
                                const SizedBox(width: 12),
                                Text(
                                  'Client Information',
                                  style: Theme.of(context).textTheme.titleLarge,
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            if (_selectedClient != null) ...[
                              _buildReviewInfoRow(
                                'Company Name',
                                _selectedClient!.name,
                              ),
                              const SizedBox(height: 12),
                              _buildReviewInfoRow(
                                'Address',
                                _selectedClient!.address,
                              ),
                              if (_selectedClient!.vatNumber.isNotEmpty) ...[
                                const SizedBox(height: 12),
                                _buildReviewInfoRow(
                                  'VAT Number',
                                  _selectedClient!.vatNumber,
                                ),
                              ],
                            ] else
                              Text(
                                'No client selected',
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Items Summary Card
                    Card(
                      elevation: 2,
                      child: Padding(
                        padding: const EdgeInsets.all(20.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.shopping_cart,
                                  color: Theme.of(context).colorScheme.primary,
                                ),
                                const SizedBox(width: 12),
                                Text(
                                  'Items (${_selectedItems.length})',
                                  style: Theme.of(context).textTheme.titleLarge,
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            ..._selectedItems.asMap().entries.map((entry) {
                              final index = entry.key;
                              final item = entry.value;
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .surfaceContainerHighest
                                        .withValues(alpha: 0.3),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 32,
                                        height: 32,
                                        decoration: BoxDecoration(
                                          color: Theme.of(
                                            context,
                                          ).colorScheme.primaryContainer,
                                          borderRadius: BorderRadius.circular(
                                            6,
                                          ),
                                        ),
                                        child: Center(
                                          child: Text(
                                            '${index + 1}',
                                            style: Theme.of(context)
                                                .textTheme
                                                .labelSmall
                                                ?.copyWith(
                                                  color: Theme.of(context)
                                                      .colorScheme
                                                      .onPrimaryContainer,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              item.description,
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .bodyLarge
                                                  ?.copyWith(
                                                    fontWeight: FontWeight.w500,
                                                  ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              'Qty: ${item.quantity} × ${Helpers.formatCurrency(item.unitPrice)}',
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .bodySmall
                                                  ?.copyWith(
                                                    color: Theme.of(context)
                                                        .colorScheme
                                                        .onSurfaceVariant,
                                                  ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Text(
                                        Helpers.formatCurrency(item.total),
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleMedium
                                            ?.copyWith(
                                              fontWeight: FontWeight.bold,
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Totals Card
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
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onPrimaryContainer,
                                ),
                                const SizedBox(width: 12),
                                Text(
                                  'Quote Summary',
                                  style: Theme.of(context).textTheme.titleLarge
                                      ?.copyWith(
                                        color: Theme.of(
                                          context,
                                        ).colorScheme.onPrimaryContainer,
                                      ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 20),
                            _buildTotalRow(
                              'Subtotal',
                              Helpers.formatCurrency(_subtotal),
                              isBold: false,
                            ),
                            if (_discount > 0) ...[
                              const SizedBox(height: 12),
                              _buildTotalRow(
                                'Discount',
                                '-${Helpers.formatCurrency(_discount)}',
                                isBold: false,
                                isDiscount: true,
                              ),
                            ],
                            const Divider(height: 32),
                            _buildTotalRow(
                              'VAT (15%)',
                              Helpers.formatCurrency(_vat),
                              isBold: false,
                            ),
                            const SizedBox(height: 16),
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

                    // Error message display
                    if (_errorMessage != null) ...[
                      Card(
                        elevation: 2,
                        color: Theme.of(context).colorScheme.errorContainer,
                        child: Padding(
                          padding: const EdgeInsets.all(16.0),
                          child: Row(
                            children: [
                              Icon(
                                Icons.error_outline,
                                color: Theme.of(
                                  context,
                                ).colorScheme.onErrorContainer,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  _errorMessage!,
                                  style: Theme.of(context).textTheme.bodyMedium
                                      ?.copyWith(
                                        color: Theme.of(
                                          context,
                                        ).colorScheme.onErrorContainer,
                                      ),
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.close),
                                onPressed: () =>
                                    setState(() => _errorMessage = null),
                                color: Theme.of(
                                  context,
                                ).colorScheme.onErrorContainer,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],

                    // Navigation buttons
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => setState(() => _currentStep = 2),
                            icon: const Icon(Icons.arrow_back),
                            label: const Text('Back'),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 16),
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          flex: 2,
                          child: FilledButton.icon(
                            onPressed: _isLoading ? null : _createQuote,
                            icon: _isLoading
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.check_circle),
                            label: Text(
                              _isLoading ? 'Creating...' : 'Create Quote',
                            ),
                            style: FilledButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 16),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildReviewInfoRow(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 120,
          child: Text(
            '$label:',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        Expanded(
          child: Text(value, style: Theme.of(context).textTheme.bodyLarge),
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

  @override
  void dispose() {
    // Client selection controllers
    _companyNameController.dispose();
    _locationController.dispose();
    _vatNumberController.dispose();
    _contactPersonController.dispose();
    _mobileNoController.dispose();
    _emailAddressController.dispose();
    _clientSearchController.dispose();

    // Delivery address controllers
    _deliveryAddressController.dispose();
    _deliveryContactPersonController.dispose();
    _deliveryContactPhoneController.dispose();
    _deliveryContactEmailController.dispose();

    // Survey completed by controllers
    _surveyCompletedByNameController.dispose();
    _surveyCompletedByEmailController.dispose();
    _surveyCompletedByPhoneController.dispose();

    // Item and quote controllers
    _customItemDescController.dispose();
    _customItemPriceController.dispose();
    _remarksController.dispose();
    _discountController.dispose();
    _termsController.dispose();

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
  bool _hasSearchText = false;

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
      _hasSearchText = _searchController.text.isNotEmpty;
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
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: ItemDetailScreen(
              item: item,
              backText: 'Back',
            ),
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
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            // Title and close button with Material 3 styling
            Row(
              children: [
                Icon(
                  Icons.inventory_2,
                  color: Theme.of(context).colorScheme.primary,
                  size: 28,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Search Products',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                  tooltip: 'Close',
                ),
              ],
            ),
            const SizedBox(height: 24),
            // Search field with Material 3 styling
            TextField(
              controller: _searchController,
              autofocus: true,
              decoration: InputDecoration(
                hintText: 'Search by description, code, or model number...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _hasSearchText
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchController.clear();
                        },
                        tooltip: 'Clear search',
                      )
                    : null,
              ),
            ),
            const SizedBox(height: 16),
            // Results count with Material 3 chip
            if (_hasSearchText)
              Align(
                alignment: Alignment.centerLeft,
                child: Chip(
                  avatar: Icon(
                    Icons.check_circle_outline,
                    size: 18,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  label: Text(
                    '${_filteredItems.length} product${_filteredItems.length != 1 ? 's' : ''} found',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ),
            // Products list with Material 3 styling
            Expanded(
              child: _filteredItems.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.search_off,
                            size: 64,
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(height: 16),
                          Text(
                            _searchController.text.isEmpty
                                ? 'Start typing to search for products'
                                : 'No products found matching "${_searchController.text}"',
                            style: Theme.of(context).textTheme.bodyLarge,
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    )
                  : ListView.separated(
                      itemCount: _filteredItems.length,
                      separatorBuilder: (context, index) =>
                          const Divider(height: 1, indent: 16, endIndent: 16),
                      itemBuilder: (context, index) {
                        final item = _filteredItems[index];
                        return Card(
                          elevation: 0,
                          margin: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          child: ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
                            leading:
                                item.images != null && item.images!.isNotEmpty
                                ? ClipRRect(
                                    borderRadius: BorderRadius.circular(8),
                                    child: Image.network(
                                      item.images!.first,
                                      width: 48,
                                      height: 48,
                                      fit: BoxFit.cover,
                                      errorBuilder:
                                          (context, error, stackTrace) {
                                            return Container(
                                              width: 48,
                                              height: 48,
                                              decoration: BoxDecoration(
                                                color: Theme.of(
                                                  context,
                                                ).colorScheme.primaryContainer,
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                              ),
                                              child: Icon(
                                                Icons.inventory_2,
                                                color: Theme.of(context)
                                                    .colorScheme
                                                    .onPrimaryContainer,
                                              ),
                                            );
                                          },
                                      loadingBuilder: (context, child, loadingProgress) {
                                        if (loadingProgress == null) {
                                          return child;
                                        }
                                        return Container(
                                          width: 48,
                                          height: 48,
                                          decoration: BoxDecoration(
                                            color: Theme.of(
                                              context,
                                            ).colorScheme.primaryContainer,
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                          ),
                                          child: Center(
                                            child: CircularProgressIndicator(
                                              value:
                                                  loadingProgress
                                                          .expectedTotalBytes !=
                                                      null
                                                  ? loadingProgress
                                                            .cumulativeBytesLoaded /
                                                        loadingProgress
                                                            .expectedTotalBytes!
                                                  : null,
                                              strokeWidth: 2,
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                  )
                                : Container(
                                    width: 48,
                                    height: 48,
                                    decoration: BoxDecoration(
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.primaryContainer,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Icon(
                                      Icons.inventory_2,
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.onPrimaryContainer,
                                    ),
                                  ),
                            title: Text(
                              item.description,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            subtitle: Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 4,
                                    children: [
                                      Chip(
                                        label: Text(
                                          'Code: ${item.supplierCode}',
                                          style: Theme.of(
                                            context,
                                          ).textTheme.labelSmall,
                                        ),
                                        visualDensity: VisualDensity.compact,
                                      ),
                                      if (item.supplierName.isNotEmpty)
                                        Chip(
                                          label: Text(
                                            item.supplierName,
                                            style: Theme.of(
                                              context,
                                            ).textTheme.labelSmall,
                                          ),
                                          visualDensity: VisualDensity.compact,
                                        ),
                                      if (item.modelNumber != null &&
                                          item.modelNumber!.isNotEmpty &&
                                          !item.noModelNumber)
                                        Chip(
                                          label: Text(
                                            'Model: ${item.modelNumber}',
                                            style: Theme.of(
                                              context,
                                            ).textTheme.labelSmall,
                                          ),
                                          visualDensity: VisualDensity.compact,
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .primaryContainer
                                          .withValues(alpha: 0.3),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      Helpers.formatCurrency(item.unitPrice),
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium
                                          ?.copyWith(
                                            fontWeight: FontWeight.bold,
                                            color: Theme.of(
                                              context,
                                            ).colorScheme.primary,
                                          ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  icon: Icon(
                                    Icons.info_outline,
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.primary,
                                  ),
                                  onPressed: () =>
                                      _showItemDetailsModal(context, item),
                                  tooltip: 'View Item Details',
                                ),
                                FilledButton.icon(
                                  onPressed: () => widget.onItemSelected(item),
                                  icon: const Icon(Icons.add, size: 18),
                                  label: const Text('Add'),
                                  style: FilledButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 8,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            onTap: () => widget.onItemSelected(item),
                          ),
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

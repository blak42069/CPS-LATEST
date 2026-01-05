import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../services/advanced_search_service.dart';
import '../models/item_model.dart';
import '../models/quote_model.dart';
import '../models/client_model.dart';
import '../utils/constants.dart';
import '../utils/helpers.dart';
import '../widgets/loading_indicator.dart';
import 'quote_detail_screen.dart';

/// Global search screen that searches across all entities
class GlobalSearchScreen extends StatefulWidget {
  const GlobalSearchScreen({super.key});

  @override
  State<GlobalSearchScreen> createState() => _GlobalSearchScreenState();
}

class _GlobalSearchScreenState extends State<GlobalSearchScreen> {
  final AdvancedSearchService _searchService = AdvancedSearchService();
  final TextEditingController _searchController = TextEditingController();

  bool _isSearching = false;
  String _searchQuery = '';

  List<ItemModel> _items = [];
  List<QuoteModel> _quotes = [];
  List<ClientModel> _clients = [];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _performSearch(String query) async {
    if (query.trim().isEmpty) {
      setState(() {
        _searchQuery = '';
        _items = [];
        _quotes = [];
        _clients = [];
      });
      return;
    }

    setState(() {
      _isSearching = true;
      _searchQuery = query;
    });

    try {
      final results = await _searchService.globalSearch(query);

      if (!mounted) return;

      setState(() {
        _items = results['items'] as List<ItemModel>;
        _quotes = results['quotes'] as List<QuoteModel>;
        _clients = results['clients'] as List<ClientModel>;
        _isSearching = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isSearching = false;
      });

      Helpers.showErrorSnackbar(context, 'Search failed: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final totalResults = _items.length + _quotes.length + _clients.length;

    return Scaffold(
      backgroundColor: AppConstants.backgroundColor,
      appBar: AppBar(
        title: const Text('Global Search'),
        backgroundColor: AppConstants.primaryColor,
      ),
      body: Column(
        children: [
          // Search bar
          Container(
            padding: const EdgeInsets.all(16),
            color: Colors.grey[900],
            child: TextField(
              controller: _searchController,
              autofocus: true,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: 'Search items, quotes, clients...',
                hintStyle: TextStyle(color: Colors.grey[400]),
                prefixIcon: const Icon(
                  Icons.search,
                  color: AppConstants.primaryColor,
                ),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, color: Colors.grey),
                        onPressed: () {
                          _searchController.clear();
                          _performSearch('');
                        },
                      )
                    : null,
                filled: true,
                fillColor: Colors.grey[850],
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
              ),
              onChanged: (value) {
                // Debounce search
                Future.delayed(const Duration(milliseconds: 500), () {
                  if (_searchController.text == value) {
                    _performSearch(value);
                  }
                });
              },
              onSubmitted: _performSearch,
            ),
          ),

          // Results summary
          if (_searchQuery.isNotEmpty && !_isSearching)
            Container(
              padding: const EdgeInsets.all(16),
              color: Colors.grey[850],
              child: Row(
                children: [
                  Icon(
                    Icons.info_outline,
                    color: AppConstants.primaryColor,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Found $totalResults result${totalResults != 1 ? 's' : ''} for "$_searchQuery"',
                    style: const TextStyle(color: Colors.white, fontSize: 14),
                  ),
                ],
              ),
            ),

          // Results
          Expanded(
            child: _isSearching
                ? const LoadingIndicator(message: 'Searching...')
                : _searchQuery.isEmpty
                ? _buildEmptyState()
                : totalResults == 0
                ? _buildNoResults()
                : _buildResults(),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.search, size: 80, color: Colors.grey[700]),
          const SizedBox(height: 16),
          Text(
            'Search across all data',
            style: TextStyle(
              color: Colors.grey[400],
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Enter a search term to find items, quotes, and clients',
            style: TextStyle(color: Colors.grey[500], fontSize: 14),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildNoResults() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.search_off, size: 80, color: Colors.grey[700]),
          const SizedBox(height: 16),
          Text(
            'No results found',
            style: TextStyle(
              color: Colors.grey[400],
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Try a different search term',
            style: TextStyle(color: Colors.grey[500], fontSize: 14),
          ),
        ],
      ),
    );
  }

  Widget _buildResults() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Items section
        if (_items.isNotEmpty) ...[
          _buildSectionHeader('Items', _items.length, Icons.inventory_2),
          const SizedBox(height: 8),
          ..._items.map((item) => _buildItemCard(item)),
          const SizedBox(height: 24),
        ],

        // Quotes section
        if (_quotes.isNotEmpty) ...[
          _buildSectionHeader(
            'Quotes & Invoices',
            _quotes.length,
            Icons.description,
          ),
          const SizedBox(height: 8),
          ..._quotes.map((quote) => _buildQuoteCard(quote)),
          const SizedBox(height: 24),
        ],

        // Clients section
        if (_clients.isNotEmpty) ...[
          _buildSectionHeader('Clients', _clients.length, Icons.business),
          const SizedBox(height: 8),
          ..._clients.map((client) => _buildClientCard(client)),
        ],
      ],
    );
  }

  Widget _buildSectionHeader(String title, int count, IconData icon) {
    return Row(
      children: [
        Icon(icon, color: AppConstants.primaryColor, size: 24),
        const SizedBox(width: 8),
        Text(
          title,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
            color: AppConstants.primaryColor,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            count.toString(),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildItemCard(ItemModel item) {
    return Card(
      color: Colors.grey[900],
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: AppConstants.primaryColor,
          child: const Icon(Icons.inventory_2, color: Colors.white, size: 20),
        ),
        title: Text(
          item.description,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        subtitle: Text(
          '${item.supplierCode}${item.modelNumber != null && item.modelNumber!.isNotEmpty && !item.noModelNumber ? ' • Model: ${item.modelNumber}' : ''} • R ${item.unitPrice.toStringAsFixed(2)}',
          style: TextStyle(color: Colors.grey[400], fontSize: 12),
        ),
        trailing: Icon(Icons.chevron_right, color: Colors.grey[600]),
        onTap: () {
          // Navigate to item details or show dialog
          Helpers.showSuccessSnackbar(context, 'Item: ${item.description}');
        },
      ),
    );
  }

  Widget _buildQuoteCard(QuoteModel quote) {
    final formatter = DateFormat('MMM dd, yyyy');

    return Card(
      color: Colors.grey[900],
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: quote.documentType == 'Invoice'
              ? AppConstants.successColor
              : AppConstants.orangeColor,
          child: Icon(
            quote.documentType == 'Invoice' ? Icons.receipt : Icons.description,
            color: Colors.white,
            size: 20,
          ),
        ),
        title: Text(
          quote.docNumber,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        subtitle: Text(
          '${quote.clientName} • ${formatter.format(quote.date)} • R ${quote.total.toStringAsFixed(2)}',
          style: TextStyle(color: Colors.grey[400], fontSize: 12),
        ),
        trailing: Icon(Icons.chevron_right, color: Colors.grey[600]),
        onTap: () {
          Navigator.push<void>(
            context,
            MaterialPageRoute<void>(
              builder: (context) => QuoteDetailScreen(quote: quote),
            ),
          );
        },
      ),
    );
  }

  Widget _buildClientCard(ClientModel client) {
    return Card(
      color: Colors.grey[900],
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: AppConstants.redBrownColor,
          child: Text(
            client.name.isNotEmpty ? client.name[0].toUpperCase() : '?',
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        title: Text(
          client.name,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Text(
          [
            if (client.email.isNotEmpty) client.email,
            if (client.phone.isNotEmpty) client.phone,
          ].join(' • '),
          style: TextStyle(color: Colors.grey[400], fontSize: 12),
        ),
        trailing: Icon(Icons.chevron_right, color: Colors.grey[600]),
        onTap: () {
          // Navigate to client details or show dialog
          Helpers.showSuccessSnackbar(context, 'Client: ${client.name}');
        },
      ),
    );
  }
}

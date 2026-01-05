import 'package:flutter/material.dart';
import '../models/client_model.dart';
import '../utils/constants.dart';

/// A widget for selecting and managing client information
class ClientSelector extends StatefulWidget {
  final ClientModel? initialClient;
  final List<ClientModel> availableClients;
  final void Function(ClientModel?) onClientSelected;
  final VoidCallback onAddNewClient;
  final bool isLoading;

  const ClientSelector({
    super.key,
    this.initialClient,
    required this.availableClients,
    required this.onClientSelected,
    required this.onAddNewClient,
    this.isLoading = false,
  });

  @override
  State<ClientSelector> createState() => _ClientSelectorState();
}

class _ClientSelectorState extends State<ClientSelector> {
  ClientModel? _selectedClient;
  final TextEditingController _searchController = TextEditingController();
  List<ClientModel> _filteredClients = [];
  bool _isSearching = false;

  @override
  void initState() {
    super.initState();
    _selectedClient = widget.initialClient;
    _filteredClients = List.from(widget.availableClients);
  }

  @override
  void didUpdateWidget(ClientSelector oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.availableClients != widget.availableClients) {
      _filterClients(_searchController.text);
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _filterClients(String query) {
    setState(() {
      if (query.isEmpty) {
        _filteredClients = List.from(widget.availableClients);
      } else {
        _filteredClients = widget.availableClients
            .where(
              (client) =>
                  client.name.toLowerCase().contains(query.toLowerCase()) ||
                  client.contactPerson.toLowerCase().contains(
                    query.toLowerCase(),
                  ),
            )
            .toList();
      }
    });
  }

  void _selectClient(ClientModel client) {
    setState(() {
      _selectedClient = client;
      _isSearching = false;
    });
    widget.onClientSelected(client);
  }

  void _clearSelection() {
    setState(() {
      _selectedClient = null;
    });
    widget.onClientSelected(null);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Client selection header
        Row(
          children: [
            const Text(
              'Client Information',
              style: TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const Spacer(),
            if (_selectedClient != null)
              TextButton.icon(
                onPressed: _clearSelection,
                icon: const Icon(Icons.clear),
                label: const Text('Clear'),
                style: TextButton.styleFrom(
                  foregroundColor: Colors.white.withValues(
                    alpha: 179,
                  ), // 0.7 opacity
                ),
              ),
            IconButton(
              icon: Icon(
                _isSearching ? Icons.close : Icons.search,
                color: Colors.white,
              ),
              onPressed: () {
                setState(() {
                  _isSearching = !_isSearching;
                  if (!_isSearching) {
                    _searchController.clear();
                    _filterClients('');
                  }
                });
              },
              tooltip: _isSearching ? 'Cancel Search' : 'Search Clients',
            ),
          ],
        ),
        const SizedBox(height: 8),

        // Search bar
        if (_isSearching) ...[
          TextField(
            controller: _searchController,
            decoration: const InputDecoration(
              hintText: 'Search clients...',
              prefixIcon: Icon(Icons.search),
              contentPadding: EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 12,
              ),
            ),
            style: const TextStyle(color: Colors.white),
            onChanged: _filterClients,
            autofocus: true,
          ),
          const SizedBox(height: 16),
        ],

        // Selected client display or client list
        if (_isSearching) ...[
          // Client list
          Container(
            height: 200,
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 77), // ~0.3 opacity
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: Colors.white.withValues(alpha: 51), // ~0.2 opacity
                width: 1,
              ),
            ),
            child: widget.isLoading
                ? const Center(child: CircularProgressIndicator())
                : _filteredClients.isEmpty
                ? Center(
                    child: Text(
                      'No clients found',
                      style: TextStyle(
                        color: Colors.white.withValues(
                          alpha: 179,
                        ), // 0.7 opacity
                      ),
                    ),
                  )
                : ListView.builder(
                    itemCount: _filteredClients.length,
                    itemBuilder: (context, index) {
                      final client = _filteredClients[index];
                      return ListTile(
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
                          client.contactPerson,
                          style: TextStyle(
                            color: Colors.white.withValues(
                              alpha: 179,
                            ), // 0.7 opacity
                          ),
                        ),
                        onTap: () => _selectClient(client),
                      );
                    },
                  ),
          ),
          const SizedBox(height: 16),
          // Add new client button
          Center(
            child: ElevatedButton.icon(
              onPressed: widget.onAddNewClient,
              icon: const Icon(Icons.add),
              label: const Text('Add New Client'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppConstants.accentColor,
              ),
            ),
          ),
        ] else if (_selectedClient != null) ...[
          // Selected client display
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 77), // ~0.3 opacity
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: Colors.white.withValues(alpha: 51), // ~0.2 opacity
                width: 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _selectedClient!.name,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                // Address
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.location_on,
                      color: Colors.white,
                      size: 16,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _selectedClient!.address,
                        style: TextStyle(
                          color: Colors.white.withValues(
                            alpha: 204,
                          ), // 0.8 opacity
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),

                // Contact Person
                Row(
                  children: [
                    const Icon(Icons.person, color: Colors.white, size: 16),
                    const SizedBox(width: 8),
                    Text(
                      _selectedClient!.contactPerson,
                      style: TextStyle(
                        color: Colors.white.withValues(
                          alpha: 204,
                        ), // 0.8 opacity
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),

                // Phone
                Row(
                  children: [
                    const Icon(Icons.phone, color: Colors.white, size: 16),
                    const SizedBox(width: 8),
                    Text(
                      _selectedClient!.phone,
                      style: TextStyle(
                        color: Colors.white.withValues(
                          alpha: 204,
                        ), // 0.8 opacity
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),

                // Email
                Row(
                  children: [
                    const Icon(Icons.email, color: Colors.white, size: 16),
                    const SizedBox(width: 8),
                    Text(
                      _selectedClient!.email,
                      style: TextStyle(
                        color: Colors.white.withValues(
                          alpha: 204,
                        ), // 0.8 opacity
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ] else ...[
          // No client selected
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 77), // ~0.3 opacity
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: Colors.white.withValues(alpha: 51), // ~0.2 opacity
                width: 1,
              ),
            ),
            child: Row(
              children: [
                const Icon(Icons.business, color: Colors.white, size: 24),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(
                    'No client selected',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 179), // 0.7 opacity
                      fontSize: 16,
                    ),
                  ),
                ),
                ElevatedButton(
                  onPressed: () {
                    setState(() {
                      _isSearching = true;
                    });
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppConstants.accentColor,
                  ),
                  child: const Text('Select Client'),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

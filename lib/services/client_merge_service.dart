import '../models/client_model.dart';
import '../services/client_service.dart';
import '../utils/error_handler.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Service for merging duplicate clients
class ClientMergeService {
  final ClientService _clientService = ClientService();

  late final SupabaseClient _supabase;

  void _initializeClient() {
    _supabase = Supabase.instance.client;
  }

  /// Find potential duplicate clients
  Future<List<Map<String, dynamic>>> findDuplicateCandidates() async {
    return await ErrorHandler.handleAsync(() async {
      final clients = await _clientService.getAllClients();
      final List<Map<String, dynamic>> duplicates = [];

      // Group by similar names
      final Map<String, List<ClientModel>> nameGroups = {};

      for (var client in clients) {
        final normalizedName = _normalizeName(client.name);
        nameGroups.putIfAbsent(normalizedName, () => []).add(client);
      }

      // Find groups with multiple clients
      for (var entry in nameGroups.entries) {
        if (entry.value.length > 1) {
          duplicates.add({
            'normalized_name': entry.key,
            'clients': entry.value,
            'count': entry.value.length,
          });
        }
      }

      // Also check for similar emails/phones
      final Map<String, List<ClientModel>> emailGroups = {};
      final Map<String, List<ClientModel>> phoneGroups = {};

      for (var client in clients) {
        if (client.email.isNotEmpty) {
          final normalizedEmail = client.email.toLowerCase().trim();
          emailGroups.putIfAbsent(normalizedEmail, () => []).add(client);
        }

        if (client.phone.isNotEmpty) {
          final normalizedPhone = _normalizePhone(client.phone);
          phoneGroups.putIfAbsent(normalizedPhone, () => []).add(client);
        }
      }

      for (var entry in emailGroups.entries) {
        if (entry.value.length > 1) {
          duplicates.add({
            'match_type': 'email',
            'match_value': entry.key,
            'clients': entry.value,
            'count': entry.value.length,
          });
        }
      }

      for (var entry in phoneGroups.entries) {
        if (entry.value.length > 1) {
          duplicates.add({
            'match_type': 'phone',
            'match_value': entry.key,
            'clients': entry.value,
            'count': entry.value.length,
          });
        }
      }

      return duplicates;
    }, context: 'ClientMergeService.findDuplicateCandidates');
  }

  /// Preview merge operation
  Future<Map<String, dynamic>> previewMerge({
    required String primaryClientId,
    required String secondaryClientId,
  }) async {
    return await ErrorHandler.handleAsync(() async {
      final primary = await _clientService.getClientById(primaryClientId);
      final secondary = await _clientService.getClientById(secondaryClientId);

      if (primary == null || secondary == null) {
        throw Exception('One or both clients not found');
      }

      // Get quotes for both clients
      final primaryQuotes = await _getClientQuotes(primaryClientId);
      final secondaryQuotes = await _getClientQuotes(secondaryClientId);

      return {
        'primary_client': primary,
        'secondary_client': secondary,
        'primary_quote_count': primaryQuotes.length,
        'secondary_quote_count': secondaryQuotes.length,
        'total_quotes': primaryQuotes.length + secondaryQuotes.length,
        'will_transfer': secondaryQuotes.length,
        'will_delete': 1, // The secondary client
      };
    }, context: 'ClientMergeService.previewMerge');
  }

  /// Merge two clients
  Future<ClientModel> mergeClients({
    required String primaryClientId,
    required String secondaryClientId,
    Map<String, dynamic>?
    fieldPreferences, // Which fields to keep from secondary
  }) async {
    return await ErrorHandler.handleAsync(() async {
      _initializeClient();

      final primary = await _clientService.getClientById(primaryClientId);
      final secondary = await _clientService.getClientById(secondaryClientId);

      if (primary == null || secondary == null) {
        throw Exception('One or both clients not found');
      }

      // Build merged client data
      final mergedClient = primary.copyWith(
        contactPerson: fieldPreferences?['contact_person'] == 'secondary'
            ? secondary.contactPerson
            : primary.contactPerson,
        email: fieldPreferences?['email'] == 'secondary'
            ? secondary.email
            : primary.email,
        phone: fieldPreferences?['phone'] == 'secondary'
            ? secondary.phone
            : primary.phone,
        address: fieldPreferences?['address'] == 'secondary'
            ? secondary.address
            : primary.address,
        location: fieldPreferences?['city'] == 'secondary'
            ? secondary.location
            : primary.location,
      );

      // Transfer all quotes from secondary to primary
      await _transferQuotes(secondaryClientId, primaryClientId);

      // Update the primary client with merged data
      await _clientService.updateClient(mergedClient);

      // Delete the secondary client
      await _clientService.deleteClient(secondaryClientId);

      return mergedClient;
    }, context: 'ClientMergeService.mergeClients');
  }

  /// Transfer quotes from one client to another
  Future<void> _transferQuotes(String fromClientId, String toClientId) async {
    _initializeClient();

    // Get client details
    final fromClient = await _clientService.getClientById(fromClientId);
    final toClient = await _clientService.getClientById(toClientId);

    if (fromClient == null || toClient == null) {
      throw Exception('One or both clients not found');
    }

    // Update quotes that reference the old client by client code or name
    await _supabase
        .from('quotes')
        .update({
          'cust_code': toClient.clientCode,
          'client_name': toClient.name,
          'client_address': toClient.address,
          'delivery_address': toClient.deliveryAddress.isNotEmpty
              ? toClient.deliveryAddress
              : toClient.address,
          'client_vat_number': toClient.vatNumber,
          'client_location': toClient.location,
          'client_contact_first_name': toClient.contactFirstName,
          'client_contact_last_name': toClient.contactLastName,
          'client_contact_phone': toClient.contactPhone,
          'client_contact_email': toClient.contactEmail,
          'updated_at': DateTime.now().toIso8601String(),
        })
        .or('cust_code.eq.${fromClient.clientCode},client_name.eq.${fromClient.name}');
  }

  /// Get quotes for a client
  Future<List<dynamic>> _getClientQuotes(String clientId) async {
    _initializeClient();

    final client = await _clientService.getClientById(clientId);
    if (client == null) {
      return [];
    }

    final response = await _supabase
        .from('quotes')
        .select('id')
        .or('cust_code.eq.${client.clientCode},client_name.eq.${client.name}');

    return response as List;
  }

  /// Normalize name for comparison
  String _normalizeName(String name) {
    return name
        .toLowerCase()
        .trim()
        .replaceAll(RegExp(r'[^\w\s]'), '') // Remove punctuation
        .replaceAll(RegExp(r'\s+'), ' '); // Normalize spaces
  }

  /// Normalize phone for comparison
  String _normalizePhone(String phone) {
    return phone.replaceAll(RegExp(r'[\s\-\(\)]'), '');
  }

  /// Calculate similarity score between two clients
  double calculateSimilarity(ClientModel client1, ClientModel client2) {
    double score = 0.0;
    int checks = 0;

    // Name similarity (most important)
    if (_normalizeName(client1.name) == _normalizeName(client2.name)) {
      score += 5.0;
    } else if (_normalizeName(
          client1.name,
        ).contains(_normalizeName(client2.name)) ||
        _normalizeName(client2.name).contains(_normalizeName(client1.name))) {
      score += 3.0;
    }
    checks++;

    // Email match
    if (client1.email.isNotEmpty && client2.email.isNotEmpty) {
      if (client1.email.toLowerCase() == client2.email.toLowerCase()) {
        score += 3.0;
      }
      checks++;
    }

    // Phone match
    if (client1.phone.isNotEmpty && client2.phone.isNotEmpty) {
      if (_normalizePhone(client1.phone) == _normalizePhone(client2.phone)) {
        score += 3.0;
      }
      checks++;
    }

    // Address similarity
    if (client1.address.isNotEmpty && client2.address.isNotEmpty) {
      if (_normalizeName(client1.address) == _normalizeName(client2.address)) {
        score += 2.0;
      }
      checks++;
    }

    // Location match
    if (client1.location.isNotEmpty && client2.location.isNotEmpty) {
      if (client1.location.toLowerCase() == client2.location.toLowerCase()) {
        score += 1.0;
      }
      checks++;
    }

    return checks > 0
        ? (score / (checks * 3)) * 100
        : 0.0; // Normalize to 0-100
  }

  /// Get merge suggestions with similarity scores
  Future<List<Map<String, dynamic>>> getMergeSuggestions({
    double minSimilarity = 60.0,
  }) async {
    return await ErrorHandler.handleAsync(() async {
      final clients = await _clientService.getAllClients();
      final List<Map<String, dynamic>> suggestions = [];

      for (int i = 0; i < clients.length; i++) {
        for (int j = i + 1; j < clients.length; j++) {
          final similarity = calculateSimilarity(clients[i], clients[j]);

          if (similarity >= minSimilarity) {
            suggestions.add({
              'client1': clients[i],
              'client2': clients[j],
              'similarity': similarity,
            });
          }
        }
      }

      // Sort by similarity (highest first)
      suggestions.sort(
        (a, b) =>
            (b['similarity'] as double).compareTo(a['similarity'] as double),
      );

      return suggestions;
    }, context: 'ClientMergeService.getMergeSuggestions');
  }
}

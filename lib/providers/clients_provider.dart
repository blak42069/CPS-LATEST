import 'dart:async';
import 'package:flutter/foundation.dart';
import '../models/client_model.dart';
import '../services/client_service.dart';
import '../services/realtime_manager.dart';
import '../services/realtime_service.dart';
import '../utils/supabase_config.dart';

/// Provider for managing clients with real-time updates
class ClientsProvider extends ChangeNotifier {
  final ClientService _clientService = ClientService();
  final RealtimeManager _realtimeManager = RealtimeManager();

  List<ClientModel> _clients = [];
  bool _isLoading = false;
  String? _error;
  StreamSubscription<RealtimeEvent>? _realtimeSubscription;

  List<ClientModel> get clients => _clients;
  bool get isLoading => _isLoading;
  String? get error => _error;

  ClientsProvider() {
    _initializeRealtime();
    loadClients();
  }

  /// Initialize real-time subscriptions
  Future<void> _initializeRealtime() async {
    if (!_realtimeManager.isInitialized) {
      try {
        await _realtimeManager.initialize();
        _subscribeToRealtime();
      } catch (e) {
        if (kDebugMode) {
          print('ClientsProvider: Error initializing realtime: $e');
        }
      }
    } else {
      _subscribeToRealtime();
    }
  }

  /// Subscribe to real-time updates for clients table
  void _subscribeToRealtime() {
    _realtimeSubscription?.cancel();

    _realtimeSubscription = _realtimeManager
        .getTableStream(SupabaseConfig.clientsTable)
        .listen(
          (event) {
            if (kDebugMode) {
              print(
                'ClientsProvider: Received real-time event: ${event.eventType} for ${event.newRecord['id']}',
              );
            }

            // Reload clients when any change occurs
            loadClients();
          },
          onError: (Object error) {
            if (kDebugMode) {
              print('ClientsProvider: Real-time error: $error');
            }
          },
        );
  }

  /// Load all clients from the database
  Future<void> loadClients() async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final clients = await _clientService.getAllClients();
      _clients = clients;
      _error = null;
    } catch (e) {
      _error = e.toString();
      if (kDebugMode) {
        print('ClientsProvider: Error loading clients: $e');
      }
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Get a client by ID
  ClientModel? getClientById(String id) {
    try {
      return _clients.firstWhere((client) => client.id == id);
    } catch (e) {
      return null;
    }
  }

  /// Get a client by name
  ClientModel? getClientByName(String name) {
    try {
      return _clients.firstWhere(
        (client) => client.name.toLowerCase() == name.toLowerCase(),
      );
    } catch (e) {
      return null;
    }
  }

  /// Refresh clients (force reload)
  Future<void> refresh() async {
    await loadClients();
  }

  @override
  void dispose() {
    _realtimeSubscription?.cancel();
    super.dispose();
  }
}

import 'dart:async';
import 'package:flutter/foundation.dart' show kDebugMode;
import '../utils/supabase_config.dart';
import 'realtime_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Manages real-time data synchronization across the app
class RealtimeManager {
  static final RealtimeManager _instance = RealtimeManager._internal();

  factory RealtimeManager() {
    return _instance;
  }

  RealtimeManager._internal();

  late RealtimeService _realtimeService;
  final Map<String, StreamController<RealtimeEvent>> _tableControllers = {};
  StreamSubscription<RealtimeEvent>? _globalSubscription;
  bool _initialized = false;

  /// Initialize the realtime manager
  Future<void> initialize() async {
    if (_initialized) return;

    try {
      _realtimeService = RealtimeService();
      await _realtimeService.initialize();

      // Subscribe to all tables
      _subscribeToAllTables();

      // Listen for auth state changes to rehydrate subscriptions
      try {
        Supabase.instance.client.auth.onAuthStateChange.listen((data) {
          _rehydrate();
        });
      } catch (e) {
        if (kDebugMode) {
          print('Warning: Could not set up auth state listener: $e');
        }
        // Continue initialization even if auth listener fails
      }

      _initialized = true;

      if (kDebugMode) {
        print('RealtimeManager initialized');
      }
    } catch (e) {
      if (kDebugMode) {
        print('Error initializing RealtimeManager: $e');
      }
      // Don't set _initialized to true if initialization failed
      rethrow;
    }
  }

  /// Subscribe to all tables
  void _subscribeToAllTables() {
    final tables = [
      SupabaseConfig.usersTable,
      SupabaseConfig.itemsTable,
      SupabaseConfig.quotesTable,
      SupabaseConfig.quoteItemsTable,
      SupabaseConfig.clientsTable,
      SupabaseConfig.userRequestsTable,
      SupabaseConfig.notificationsTable,
    ];

    _globalSubscription = _realtimeService
        .subscribeToTables(tables)
        .listen(
          (event) {
            _handleRealtimeEvent(event);
          },
          onError: (Object error) {
            if (kDebugMode) {
              print('Realtime error: $error');
            }
          },
        );
  }

  void _rehydrate() {
    _globalSubscription?.cancel();
    _subscribeToAllTables();
  }

  /// Handle real-time events
  void _handleRealtimeEvent(RealtimeEvent event) {
    // Get or create controller for this table
    if (!_tableControllers.containsKey(event.table)) {
      _tableControllers[event.table] =
          StreamController<RealtimeEvent>.broadcast();
    }

    // Emit event to table-specific stream
    _tableControllers[event.table]!.add(event);

    if (kDebugMode) {
      print(
        'RealtimeManager: ${event.table} ${event.eventType} - ${event.newRecord['id']}',
      );
    }
  }

  /// Get stream for a specific table
  Stream<RealtimeEvent> getTableStream(String tableName) {
    if (!_tableControllers.containsKey(tableName)) {
      _tableControllers[tableName] =
          StreamController<RealtimeEvent>.broadcast();
    }
    final controller = _tableControllers[tableName];
    if (controller != null) {
      // Return the controller's stream even if closed, so completion events propagate
      return controller.stream;
    }
    // Return empty stream only if controller doesn't exist
    return const Stream<RealtimeEvent>.empty();
  }

  /// Get stream for multiple tables
  Stream<RealtimeEvent> getTablesStream(List<String> tableNames) {
    final controller = StreamController<RealtimeEvent>.broadcast();
    final subscriptions = <StreamSubscription<RealtimeEvent>>[];

    for (final tableName in tableNames) {
      final subscription = getTableStream(tableName).listen(
        (event) {
          if (!controller.isClosed) {
            controller.add(event);
          }
        },
        onError: (Object error) {
          if (!controller.isClosed) {
            controller.addError(error);
          }
        },
      );
      subscriptions.add(subscription);
    }

    // Clean up subscriptions when the stream is cancelled
    controller.onCancel = () {
      for (final subscription in subscriptions) {
        subscription.cancel();
      }
    };

    return controller.stream;
  }

  /// Get stream for INSERT events on a table
  Stream<RealtimeEvent> getInsertStream(String tableName) {
    return getTableStream(
      tableName,
    ).where((event) => event.eventType == 'INSERT');
  }

  /// Get stream for UPDATE events on a table
  Stream<RealtimeEvent> getUpdateStream(String tableName) {
    return getTableStream(
      tableName,
    ).where((event) => event.eventType == 'UPDATE');
  }

  /// Get stream for DELETE events on a table
  Stream<RealtimeEvent> getDeleteStream(String tableName) {
    return getTableStream(
      tableName,
    ).where((event) => event.eventType == 'DELETE');
  }

  /// Get stream for a specific record
  Stream<RealtimeEvent> getRecordStream(String tableName, String recordId) {
    return getTableStream(tableName).where(
      (event) =>
          event.newRecord['id'] == recordId ||
          event.oldRecord?['id'] == recordId,
    );
  }

  /// Check if initialized
  bool get isInitialized => _initialized;

  /// Get subscribed tables
  List<String> getSubscribedTables() => _realtimeService.getSubscribedTables();

  /// Dispose the manager
  Future<void> dispose() async {
    await _globalSubscription?.cancel();
    for (final controller in _tableControllers.values) {
      if (!controller.isClosed) {
        await controller.close();
      }
    }
    _tableControllers.clear();
    await _realtimeService.dispose();
    _initialized = false;
  }
}

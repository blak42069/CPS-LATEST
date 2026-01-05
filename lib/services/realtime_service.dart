import 'dart:async';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter/foundation.dart';
import 'realtime_channel_manager.dart';
import '../utils/supabase_config.dart';

/// Represents a real-time database event
class RealtimeEvent {
  final String table;
  final String eventType; // 'INSERT', 'UPDATE', 'DELETE'
  final Map<String, dynamic> newRecord;
  final Map<String, dynamic>? oldRecord;
  final DateTime timestamp;

  RealtimeEvent({
    required this.table,
    required this.eventType,
    required this.newRecord,
    this.oldRecord,
    required this.timestamp,
  });

  @override
  String toString() => 'RealtimeEvent($table, $eventType, ${newRecord['id']})';
}

/// Manages real-time subscriptions for all tables
class RealtimeService {
  static final RealtimeService _instance = RealtimeService._internal();

  factory RealtimeService() {
    return _instance;
  }

  RealtimeService._internal();

  late SupabaseClient _supabase;
  final Map<String, RealtimeChannel> _subscriptions = {};
  final Map<String, StreamController<RealtimeEvent>> _eventControllers = {};
  bool _initialized = false;

  /// Initialize the realtime service
  Future<void> initialize() async {
    if (_initialized) return;

    try {
      _supabase = Supabase.instance.client;
      _initialized = true;

      if (kDebugMode) {
        print('RealtimeService initialized');
      }
    } catch (e) {
      if (kDebugMode) {
        print(
          'Warning: Supabase not initialized yet. RealtimeService will initialize when Supabase is ready.',
        );
      }
      // Don't throw - allow graceful degradation
      _initialized = false;
    }
  }

  /// Subscribe to a table for real-time updates
  Stream<RealtimeEvent> subscribeToTable(String tableName) {
    // Return existing stream if already subscribed
    if (_eventControllers.containsKey(tableName)) {
      return _eventControllers[tableName]!.stream;
    }

    // Create new stream controller
    final controller = StreamController<RealtimeEvent>.broadcast();
    _eventControllers[tableName] = controller;

    // If not initialized, return empty stream
    if (!_initialized) {
      if (kDebugMode) {
        print('RealtimeService not initialized for table: $tableName');
      }
      return controller.stream;
    }

    try {
      // Subscribe to the table
      final channel = _supabase.realtime.channel('public:$tableName');

      channel
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: tableName,
            callback: (payload) {
              final event = _parsePostgresChange(tableName, payload);
              if (event != null) {
                controller.add(event);
                if (kDebugMode) {
                  print('RealtimeEvent: $event');
                }
              }
            },
          )
          .subscribe();

      _subscriptions[tableName] = channel;
    } catch (e) {
      if (kDebugMode) {
        print('Error subscribing to table $tableName: $e');
      }
    }

    // Handle controller closure
    controller.onCancel = () {
      _unsubscribeFromTable(tableName);
    };

    return controller.stream;
  }

  /// Subscribe to multiple tables
  Stream<RealtimeEvent> subscribeToTables(List<String> tableNames) {
    final controller = StreamController<RealtimeEvent>.broadcast();
    final subscriptions = <StreamSubscription<RealtimeEvent>>[];

    for (final tableName in tableNames) {
      final subscription = subscribeToTable(tableName).listen(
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

  /// Unsubscribe from a table
  Future<void> _unsubscribeFromTable(String tableName) async {
    final channel = _subscriptions[tableName];
    if (channel != null) {
      await channel.unsubscribe();
      _subscriptions.remove(tableName);
    }

    final controller = _eventControllers[tableName];
    if (controller != null && !controller.isClosed) {
      await controller.close();
      _eventControllers.remove(tableName);
    }
  }

  /// Unsubscribe from all tables
  Future<void> unsubscribeAll() async {
    for (final tableName in _subscriptions.keys.toList()) {
      await _unsubscribeFromTable(tableName);
    }
  }

  /// Parse PostgreSQL change event
  RealtimeEvent? _parsePostgresChange(
    String tableName,
    PostgresChangePayload payload,
  ) {
    try {
      final eventType = payload.eventType
          .toString()
          .split('.')
          .last
          .toUpperCase();
      final newRecord = payload.newRecord;
      final oldRecord = payload.oldRecord;

      return RealtimeEvent(
        table: tableName,
        eventType: eventType,
        newRecord: newRecord,
        oldRecord: oldRecord,
        timestamp: DateTime.now(),
      );
    } catch (e) {
      if (kDebugMode) {
        print('Error parsing PostgreSQL change: $e');
      }
      return null;
    }
  }

  /// Get all subscribed tables
  List<String> getSubscribedTables() => _subscriptions.keys.toList();

  /// Check if subscribed to a table
  bool isSubscribedTo(String tableName) =>
      _subscriptions.containsKey(tableName);

  /// Dispose the service
  Future<void> dispose() async {
    await unsubscribeAll();
    _initialized = false;
  }

  Stream<List<Map<String, dynamic>>> usersStream() {
    final client = Supabase.instance.client;
    return client
        .from(SupabaseConfig.usersTable)
        .stream(primaryKey: ['id'])
        .order('updated_at');
  }

  Stream<List<Map<String, dynamic>>> notificationsStream(String userId) {
    final client = Supabase.instance.client;
    return client
        .from(SupabaseConfig.notificationsTable)
        .stream(primaryKey: ['id'])
        .order('created_at', ascending: false);
  }
  Stream<RealtimeEvent> notificationsEventStream(String userId) {
    final controller = StreamController<RealtimeEvent>.broadcast();
    final tableStream = subscribeToTable(SupabaseConfig.notificationsTable);
    final sub = tableStream.listen((e) {
      if (!controller.isClosed) controller.add(e);
    });
    () async {
      try {
        final manager = await _getChannelManager();
        await manager.subscribeToUserNotifications(userId, (payload) {
          final eventType =
              (payload['event_type'] as String?)?.toUpperCase() ?? 'UNKNOWN';
          final newRecord =
              (payload['new'] as Map<String, dynamic>?) ?? <String, dynamic>{};
          final oldRecord =
              (payload['old'] as Map<String, dynamic>?) ?? <String, dynamic>{};
          final event = RealtimeEvent(
            table:
                (payload['table'] as String?) ?? SupabaseConfig.notificationsTable,
            eventType: eventType,
            newRecord: newRecord,
            oldRecord: oldRecord,
            timestamp: DateTime.now(),
          );
          if (!controller.isClosed) controller.add(event);
        });
      } catch (_) {}
    }();
    controller.onCancel = () async {
      await sub.cancel();
    };
    return controller.stream;
  }

  Future<RealtimeChannelManager> _getChannelManager() async {
    return RealtimeChannelManager();
  }

  Stream<List<Map<String, dynamic>>> itemsStream() {
    final client = Supabase.instance.client;
    return client
        .from(SupabaseConfig.itemsTable)
        .stream(primaryKey: ['id'])
        .order('updated_at', ascending: false);
  }

  Stream<List<Map<String, dynamic>>> userRequestsStream({String? status}) {
    final client = Supabase.instance.client;
    return client
        .from(SupabaseConfig.userRequestsTable)
        .stream(primaryKey: ['id'])
        .order('created_at', ascending: false);
  }

  Stream<List<Map<String, dynamic>>> systemLogsStream({
    DateTime? from,
    DateTime? to,
    String? level,
  }) {
    final client = Supabase.instance.client;
    return client
        .from(SupabaseConfig.systemLogsTable)
        .stream(primaryKey: ['id'])
        .order('created_at', ascending: false);
  }
}

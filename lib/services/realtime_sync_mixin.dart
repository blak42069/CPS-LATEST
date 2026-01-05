import 'dart:async';
import 'package:flutter/foundation.dart';
import 'realtime_manager.dart';
import 'realtime_service.dart';

/// Mixin to add real-time synchronization to services
mixin RealtimeSyncMixin {
  final RealtimeManager _realtimeManager = RealtimeManager();
  final Map<String, StreamSubscription<RealtimeEvent>> _subscriptions = {};

  /// Initialize real-time sync
  Future<void> initializeRealtimeSync() async {
    await _realtimeManager.initialize();
  }

  /// Subscribe to real-time updates for a table
  void subscribeToTableUpdates(
    String tableName, {
    required void Function(RealtimeEvent event) onEvent,
    void Function(Object error)? onError,
  }) {
    // Cancel existing subscription if any
    _subscriptions[tableName]?.cancel();

    // Subscribe to new events
    _subscriptions[tableName] = _realtimeManager
        .getTableStream(tableName)
        .listen(
          onEvent,
          onError:
              onError ??
              (Object error) {
                if (kDebugMode) {
                  print('Realtime sync error for $tableName: $error');
                }
              },
        );
  }

  /// Subscribe to INSERT events
  void subscribeToInserts(
    String tableName, {
    required void Function(RealtimeEvent event) onInsert,
    void Function(Object error)? onError,
  }) {
    subscribeToTableUpdates(
      tableName,
      onEvent: (event) {
        if (event.eventType == 'INSERT') {
          onInsert(event);
        }
      },
      onError: onError,
    );
  }

  /// Subscribe to UPDATE events
  void subscribeToUpdates(
    String tableName, {
    required void Function(RealtimeEvent event) onUpdate,
    void Function(Object error)? onError,
  }) {
    subscribeToTableUpdates(
      tableName,
      onEvent: (event) {
        if (event.eventType == 'UPDATE') {
          onUpdate(event);
        }
      },
      onError: onError,
    );
  }

  /// Subscribe to DELETE events
  void subscribeToDeletes(
    String tableName, {
    required void Function(RealtimeEvent event) onDelete,
    void Function(Object error)? onError,
  }) {
    subscribeToTableUpdates(
      tableName,
      onEvent: (event) {
        if (event.eventType == 'DELETE') {
          onDelete(event);
        }
      },
      onError: onError,
    );
  }

  /// Subscribe to a specific record
  void subscribeToRecord(
    String tableName,
    String recordId, {
    required void Function(RealtimeEvent event) onEvent,
    void Function(Object error)? onError,
  }) {
    _subscriptions['$tableName:$recordId']?.cancel();

    _subscriptions['$tableName:$recordId'] = _realtimeManager
        .getRecordStream(tableName, recordId)
        .listen(onEvent, onError: onError);
  }

  /// Unsubscribe from a table
  void unsubscribeFromTable(String tableName) {
    _subscriptions[tableName]?.cancel();
    _subscriptions.remove(tableName);
  }

  /// Unsubscribe from a specific record
  void unsubscribeFromRecord(String tableName, String recordId) {
    _subscriptions['$tableName:$recordId']?.cancel();
    _subscriptions.remove('$tableName:$recordId');
  }

  /// Unsubscribe from all
  void unsubscribeAll() {
    for (final subscription in _subscriptions.values) {
      subscription.cancel();
    }
    _subscriptions.clear();
  }

  /// Dispose real-time sync
  Future<void> disposeRealtimeSync() async {
    unsubscribeAll();
  }
}

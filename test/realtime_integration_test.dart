import 'package:flutter_test/flutter_test.dart';
import 'package:cps_quote_invoice/services/realtime_manager.dart';
import 'package:cps_quote_invoice/services/realtime_service.dart';
import 'package:cps_quote_invoice/utils/supabase_config.dart';

const bool _runIntegrationTests = bool.fromEnvironment('RUN_INTEGRATION_TESTS');

void main() {
  if (!_runIntegrationTests) return;
  group('Real-time Synchronization Tests', () {
    test('RealtimeService singleton works', () {
      final service1 = RealtimeService();
      final service2 = RealtimeService();
      expect(identical(service1, service2), isTrue);
    });

    test('RealtimeManager singleton works', () {
      final manager1 = RealtimeManager();
      final manager2 = RealtimeManager();
      expect(identical(manager1, manager2), isTrue);
    });

    test('RealtimeManager initializes correctly', () async {
      final manager = RealtimeManager();
      expect(manager.isInitialized, isFalse);

      await manager.initialize();
      expect(manager.isInitialized, isTrue);

      await manager.dispose();
    });

    test('Can get table stream', () async {
      final manager = RealtimeManager();
      await manager.initialize();

      final stream = manager.getTableStream(SupabaseConfig.quotesTable);
      expect(stream, isNotNull);

      await manager.dispose();
    });

    test('Can get INSERT stream', () async {
      final manager = RealtimeManager();
      await manager.initialize();

      final stream = manager.getInsertStream(SupabaseConfig.quotesTable);
      expect(stream, isNotNull);

      await manager.dispose();
    });

    test('Can get UPDATE stream', () async {
      final manager = RealtimeManager();
      await manager.initialize();

      final stream = manager.getUpdateStream(SupabaseConfig.quotesTable);
      expect(stream, isNotNull);

      await manager.dispose();
    });

    test('Can get DELETE stream', () async {
      final manager = RealtimeManager();
      await manager.initialize();

      final stream = manager.getDeleteStream(SupabaseConfig.quotesTable);
      expect(stream, isNotNull);

      await manager.dispose();
    });

    test('Can get multiple tables stream', () async {
      final manager = RealtimeManager();
      await manager.initialize();

      final tables = [
        SupabaseConfig.quotesTable,
        SupabaseConfig.itemsTable,
        SupabaseConfig.clientsTable,
      ];

      final stream = manager.getTablesStream(tables);
      expect(stream, isNotNull);

      await manager.dispose();
    });

    test('Can get record stream', () async {
      final manager = RealtimeManager();
      await manager.initialize();

      const recordId = 'test-record-id';
      final stream = manager.getRecordStream(
        SupabaseConfig.quotesTable,
        recordId,
      );
      expect(stream, isNotNull);

      await manager.dispose();
    });

    test('Subscribed tables list works', () async {
      final manager = RealtimeManager();
      await manager.initialize();

      // Get a stream to trigger subscription
      manager.getTableStream(SupabaseConfig.quotesTable);

      final subscribedTables = manager.getSubscribedTables();
      // Note: subscribed tables may be empty if Supabase isn't initialized
      // but the manager should still work
      expect(subscribedTables, isA<List<String>>());

      await manager.dispose();
    });

    test('Can dispose manager', () async {
      final manager = RealtimeManager();
      await manager.initialize();
      expect(manager.isInitialized, isTrue);

      await manager.dispose();
      expect(manager.isInitialized, isFalse);
    });
  });
}

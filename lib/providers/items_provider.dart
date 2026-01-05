import 'dart:async' show unawaited;
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/item_model.dart';
import '../services/item_service.dart';
import '../services/realtime_channel_manager.dart';

/// Provider for managing items with real-time updates
class ItemsProvider extends ChangeNotifier {
  final ItemService _itemService = ItemService();
  final RealtimeChannelManager _channelManager = RealtimeChannelManager();
  RealtimeChannel? _itemsChannel;

  List<ItemModel> _items = [];
  bool _isLoading = false;
  String? _error;

  List<ItemModel> get items => _items;
  bool get isLoading => _isLoading;
  String? get error => _error;

  ItemsProvider() {
    _initializeRealtime();
    loadItems();
  }

  /// Initialize real-time subscriptions
  Future<void> _initializeRealtime() async {
    try {
      await _channelManager.initialize();
      await _subscribeToRealtime();
    } catch (e) {
      if (kDebugMode) {
        print('ItemsProvider: Error initializing realtime: $e');
      }
    }
  }

  /// Subscribe to real-time updates for items
  Future<void> _subscribeToRealtime() async {
    try {
      _itemsChannel = await _channelManager.subscribeToItemsAll((
        eventType,
        newRecord,
        oldRecord,
      ) {
        if (kDebugMode) {
          print('ItemsProvider: Received real-time event: $eventType');
        }

        // Reload items when any change occurs
        loadItems();
      });
      if (kDebugMode) {
        print('ItemsProvider: Subscribed to real-time updates');
      }
    } catch (error) {
      if (kDebugMode) {
        print('ItemsProvider: Real-time subscription error: $error');
      }
    }
  }

  /// Load all items from the database
  Future<void> loadItems() async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final items = await _itemService.getAllItems();
      _items = items;
      _error = null;
    } catch (e) {
      _error = e.toString();
      if (kDebugMode) {
        print('ItemsProvider: Error loading items: $e');
      }
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Get an item by ID
  ItemModel? getItemById(String id) {
    try {
      return _items.firstWhere((item) => item.id == id);
    } catch (e) {
      return null;
    }
  }

  /// Refresh items (force reload)
  Future<void> refresh() async {
    await loadItems();
  }

  /// Subscribe to a specific item's updates
  Future<void> subscribeToItem(String itemId) async {
    await _channelManager.subscribeToItem(itemId, (
      eventType,
      newRecord,
      oldRecord,
    ) {
      if (kDebugMode) {
        print('ItemsProvider: Item $itemId changed: $eventType');
      }
      // Reload items to get updated data
      loadItems();
    });
  }

  @override
  void dispose() {
    if (_itemsChannel != null) {
      // Fire-and-forget: unsubscribe is async but dispose must be synchronous
      // Using unawaited to explicitly document the intentional async operation
      unawaited(_channelManager.unsubscribe('items:all'));
      _itemsChannel = null;
    }
    super.dispose();
  }
}

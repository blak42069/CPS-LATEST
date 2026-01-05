import '../models/item_price_history_model.dart';
import '../utils/error_handler.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

/// Service for tracking item price changes
class ItemPriceHistoryService {
  static final ItemPriceHistoryService _instance =
      ItemPriceHistoryService._internal();
  factory ItemPriceHistoryService() => _instance;
  ItemPriceHistoryService._internal();

  late final SupabaseClient _supabase;

  void _initializeClient() {
    _supabase = Supabase.instance.client;
  }

  /// Record a price change
  Future<void> recordPriceChange({
    required String itemId,
    required double oldPrice,
    required double newPrice,
    required String changedBy,
    String? reason,
  }) async {
    return await ErrorHandler.handleAsync(() async {
      _initializeClient();

      // Only record if price actually changed
      if (oldPrice == newPrice) return;

      final priceHistory = ItemPriceHistoryModel(
        id: const Uuid().v4(),
        itemId: itemId,
        oldPrice: oldPrice,
        newPrice: newPrice,
        changedBy: changedBy,
        reason: reason,
        changedAt: DateTime.now(),
      );

      await _supabase.from('item_price_history').insert(priceHistory.toJson());
    }, context: 'ItemPriceHistoryService.recordPriceChange');
  }

  /// Get price history for a specific item
  Future<List<ItemPriceHistoryModel>> getPriceHistory(String itemId) async {
    return await ErrorHandler.handleAsync(() async {
      _initializeClient();

      final response = await _supabase
          .from('item_price_history')
          .select()
          .eq('item_id', itemId)
          .order('changed_at', ascending: false);

      return (response as List<dynamic>)
          .map(
            (json) =>
                ItemPriceHistoryModel.fromJson(json as Map<String, dynamic>),
          )
          .toList();
    }, context: 'ItemPriceHistoryService.getPriceHistory');
  }

  /// Get price history within date range
  Future<List<ItemPriceHistoryModel>> getPriceHistoryByDateRange({
    required String itemId,
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    return await ErrorHandler.handleAsync(() async {
      _initializeClient();

      final response = await _supabase
          .from('item_price_history')
          .select()
          .eq('item_id', itemId)
          .gte('changed_at', startDate.toIso8601String())
          .lte('changed_at', endDate.toIso8601String())
          .order('changed_at', ascending: false);

      return (response as List<dynamic>)
          .map(
            (json) =>
                ItemPriceHistoryModel.fromJson(json as Map<String, dynamic>),
          )
          .toList();
    }, context: 'ItemPriceHistoryService.getPriceHistoryByDateRange');
  }

  /// Get recent price changes across all items
  Future<List<ItemPriceHistoryModel>> getRecentPriceChanges({
    int limit = 50,
  }) async {
    return await ErrorHandler.handleAsync(() async {
      _initializeClient();

      final response = await _supabase
          .from('item_price_history')
          .select()
          .order('changed_at', ascending: false)
          .limit(limit);

      return (response as List<dynamic>)
          .map(
            (json) =>
                ItemPriceHistoryModel.fromJson(json as Map<String, dynamic>),
          )
          .toList();
    }, context: 'ItemPriceHistoryService.getRecentPriceChanges');
  }

  /// Get price changes by user
  Future<List<ItemPriceHistoryModel>> getPriceChangesByUser(
    String userId,
  ) async {
    return await ErrorHandler.handleAsync(() async {
      _initializeClient();

      final response = await _supabase
          .from('item_price_history')
          .select()
          .eq('changed_by', userId)
          .order('changed_at', ascending: false);

      return (response as List<dynamic>)
          .map(
            (json) =>
                ItemPriceHistoryModel.fromJson(json as Map<String, dynamic>),
          )
          .toList();
    }, context: 'ItemPriceHistoryService.getPriceChangesByUser');
  }

  /// Get price change statistics for an item
  Future<Map<String, dynamic>> getPriceChangeStatistics(String itemId) async {
    return await ErrorHandler.handleAsync(() async {
      _initializeClient();

      final history = await getPriceHistory(itemId);

      if (history.isEmpty) {
        return {
          'total_changes': 0,
          'price_increases': 0,
          'price_decreases': 0,
          'average_change': 0.0,
          'total_change': 0.0,
          'highest_price': 0.0,
          'lowest_price': 0.0,
        };
      }

      final increases = history.where((h) => h.isPriceIncrease).length;
      final decreases = history.where((h) => h.isPriceDecrease).length;
      final totalChange = history.fold<double>(
        0,
        (sum, h) => sum + h.priceChange,
      );
      final averageChange = totalChange / history.length;

      // Get all prices (old and new) to find highest/lowest
      final allPrices = <double>[];
      for (var h in history) {
        allPrices.add(h.oldPrice);
        allPrices.add(h.newPrice);
      }
      allPrices.sort();

      return {
        'total_changes': history.length,
        'price_increases': increases,
        'price_decreases': decreases,
        'average_change': averageChange,
        'total_change': totalChange,
        'highest_price': allPrices.last,
        'lowest_price': allPrices.first,
        'current_price': history.first.newPrice,
        'original_price': history.last.oldPrice,
      };
    }, context: 'ItemPriceHistoryService.getPriceChangeStatistics');
  }

  /// Get items with most price changes
  Future<List<Map<String, dynamic>>> getItemsWithMostPriceChanges({
    int limit = 10,
  }) async {
    return await ErrorHandler.handleAsync(() async {
      _initializeClient();

      // This would be better done with a SQL query, but for now we'll do it in code
      final allHistory = await getRecentPriceChanges(limit: 1000);

      // Group by item_id and count
      final Map<String, int> itemChangeCounts = {};
      for (var history in allHistory) {
        itemChangeCounts[history.itemId] =
            (itemChangeCounts[history.itemId] ?? 0) + 1;
      }

      // Sort by count and take top items
      final sorted = itemChangeCounts.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));

      return sorted
          .take(limit)
          .map((entry) => {'item_id': entry.key, 'change_count': entry.value})
          .toList();
    }, context: 'ItemPriceHistoryService.getItemsWithMostPriceChanges');
  }

  /// Get latest price for an item
  Future<double?> getLatestPrice(String itemId) async {
    return await ErrorHandler.handleAsync(() async {
      _initializeClient();

      final response = await _supabase
          .from('item_price_history')
          .select('new_price')
          .eq('item_id', itemId)
          .order('changed_at', ascending: false)
          .limit(1)
          .maybeSingle();

      if (response == null) return null;
      return (response['new_price'] as num).toDouble();
    }, context: 'ItemPriceHistoryService.getLatestPrice');
  }

  /// Delete price history for an item (admin only)
  Future<void> deletePriceHistory(String itemId) async {
    return await ErrorHandler.handleAsync(() async {
      _initializeClient();

      await _supabase.from('item_price_history').delete().eq('item_id', itemId);
    }, context: 'ItemPriceHistoryService.deletePriceHistory');
  }
}

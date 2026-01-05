import '../utils/error_handler.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Service for enhanced reporting (user performance, item performance, inventory)
class EnhancedReportingService {
  static final EnhancedReportingService _instance =
      EnhancedReportingService._internal();
  factory EnhancedReportingService() => _instance;
  EnhancedReportingService._internal();

  late final SupabaseClient _supabase;

  void _initializeClient() {
    _supabase = Supabase.instance.client;
  }

  /// Get user performance report
  Future<Map<String, dynamic>> getUserPerformanceReport({
    DateTime? startDate,
    DateTime? endDate,
    String? userId,
  }) async {
    return await ErrorHandler.handleAsync(() async {
      _initializeClient();

      final start =
          startDate ?? DateTime.now().subtract(const Duration(days: 30));
      final end = endDate ?? DateTime.now();

      // Get quotes created by users
      var quotesQuery = _supabase
          .from('quotes')
          .select('id, created_by, status, total, created_at')
          .gte('created_at', start.toIso8601String())
          .lte('created_at', end.toIso8601String());

      if (userId != null) {
        quotesQuery = quotesQuery.eq('created_by', userId);
      }

      final quotes = await quotesQuery;

      // Group by user
      final Map<String, Map<String, dynamic>> userStats = {};

      for (var quote in quotes as List) {
        final createdBy = quote['created_by'] as String;

        if (!userStats.containsKey(createdBy)) {
          userStats[createdBy] = {
            'user_id': createdBy,
            'total_quotes': 0,
            'approved_quotes': 0,
            'rejected_quotes': 0,
            'pending_quotes': 0,
            'total_value': 0.0,
            'approved_value': 0.0,
            'conversion_rate': 0.0,
          };
        }

        final stats = userStats[createdBy]!;
        stats['total_quotes'] = (stats['total_quotes'] as int) + 1;

        final status = quote['status'] as String;
        final total = (quote['total'] as num?)?.toDouble() ?? 0.0;

        stats['total_value'] = (stats['total_value'] as double) + total;

        if (status == 'approved') {
          stats['approved_quotes'] = (stats['approved_quotes'] as int) + 1;
          stats['approved_value'] = (stats['approved_value'] as double) + total;
        } else if (status == 'rejected') {
          stats['rejected_quotes'] = (stats['rejected_quotes'] as int) + 1;
        } else {
          stats['pending_quotes'] = (stats['pending_quotes'] as int) + 1;
        }
      }

      // Calculate conversion rates
      for (var stats in userStats.values) {
        final total = stats['total_quotes'] as int;
        final approved = stats['approved_quotes'] as int;
        stats['conversion_rate'] = total > 0 ? (approved / total) * 100 : 0.0;
      }

      // Get user names
      final userIds = userStats.keys.toList();
      if (userIds.isNotEmpty) {
        final users = await _supabase
            .from('users')
            .select('id, first_name, last_name')
            .inFilter('id', userIds);

        for (var user in users as List) {
          final userId = user['id'] as String;
          if (userStats.containsKey(userId)) {
            userStats[userId]!['user_name'] =
                '${user['first_name']} ${user['last_name']}';
          }
        }
      }

      return {
        'period_start': start.toIso8601String(),
        'period_end': end.toIso8601String(),
        'user_stats': userStats.values.toList(),
        'total_users': userStats.length,
      };
    }, context: 'EnhancedReportingService.getUserPerformanceReport');
  }

  /// Get item performance report
  Future<Map<String, dynamic>> getItemPerformanceReport({
    DateTime? startDate,
    DateTime? endDate,
    String? categoryName,
  }) async {
    return await ErrorHandler.handleAsync(() async {
      _initializeClient();

      final start =
          startDate ?? DateTime.now().subtract(const Duration(days: 30));
      final end = endDate ?? DateTime.now();

      // Get quote items within date range
      var quoteItemsQuery = _supabase
          .from('quote_items')
          .select('item_id, quantity, unit_price, total, quote_id')
          .gte('created_at', start.toIso8601String())
          .lte('created_at', end.toIso8601String());

      final quoteItems = await quoteItemsQuery;

      // Group by item
      final Map<String, Map<String, dynamic>> itemStats = {};

      for (var quoteItem in quoteItems as List) {
        final itemId = quoteItem['item_id'] as String;

        if (!itemStats.containsKey(itemId)) {
          itemStats[itemId] = {
            'item_id': itemId,
            'times_quoted': 0,
            'total_quantity': 0.0,
            'total_revenue': 0.0,
            'average_price': 0.0,
            'unique_quotes': <String>{},
          };
        }

        final stats = itemStats[itemId]!;
        stats['times_quoted'] = (stats['times_quoted'] as int) + 1;
        stats['total_quantity'] =
            (stats['total_quantity'] as double) +
            ((quoteItem['quantity'] as num?)?.toDouble() ?? 0.0);
        stats['total_revenue'] =
            (stats['total_revenue'] as double) +
            ((quoteItem['total'] as num?)?.toDouble() ?? 0.0);

        (stats['unique_quotes'] as Set<String>).add(
          quoteItem['quote_id'] as String,
        );
      }

      // Calculate averages and get item details
      final itemIds = itemStats.keys.toList();
      if (itemIds.isNotEmpty) {
        var itemsQuery = _supabase
            .from('items')
            .select('id, description, category_name, unit_price')
            .inFilter('id', itemIds);

        if (categoryName != null) {
          itemsQuery = itemsQuery.eq('category_name', categoryName);
        }

        final items = await itemsQuery;

        for (var item in items as List) {
          final itemId = item['id'] as String;
          if (itemStats.containsKey(itemId)) {
            final stats = itemStats[itemId]!;
            stats['description'] = item['description'];
            stats['category_name'] = item['category_name'];
            stats['current_price'] =
                (item['unit_price'] as num?)?.toDouble() ?? 0.0;

            final timesQuoted = stats['times_quoted'] as int;
            final totalRevenue = stats['total_revenue'] as double;
            stats['average_price'] = timesQuoted > 0
                ? totalRevenue / timesQuoted
                : 0.0;
            stats['unique_quote_count'] =
                (stats['unique_quotes'] as Set).length;
            stats.remove('unique_quotes'); // Remove the set before returning
          }
        }
      }

      // Sort by total revenue (highest first)
      final sortedStats = itemStats.values.toList()
        ..sort(
          (a, b) => (b['total_revenue'] as double).compareTo(
            a['total_revenue'] as double,
          ),
        );

      return {
        'period_start': start.toIso8601String(),
        'period_end': end.toIso8601String(),
        'item_stats': sortedStats,
        'total_items': sortedStats.length,
        'category_filter': categoryName,
      };
    }, context: 'EnhancedReportingService.getItemPerformanceReport');
  }

  /// Get inventory report
  Future<Map<String, dynamic>> getInventoryReport({
    String? categoryName,
    bool? lowStockOnly,
  }) async {
    return await ErrorHandler.handleAsync(() async {
      _initializeClient();

      var query = _supabase
          .from('items')
          .select(
            'id, description, category_name, subcategory_name, unit_price, cost_price, supplier_name, is_active',
          );

      if (categoryName != null) {
        query = query.eq('category_name', categoryName);
      }

      final items = await query;

      // Calculate inventory metrics
      final List<Map<String, dynamic>> inventoryData = [];
      double totalValue = 0.0;
      double totalCost = 0.0;
      int activeItems = 0;
      int inactiveItems = 0;

      for (var item in items as List) {
        final unitPrice = (item['unit_price'] as num?)?.toDouble() ?? 0.0;
        final costPrice = (item['cost_price'] as num?)?.toDouble() ?? 0.0;
        final isActive = item['is_active'] as bool? ?? true;

        final margin = unitPrice - costPrice;
        final marginPercent = costPrice > 0 ? (margin / costPrice) * 100 : 0.0;

        inventoryData.add({
          'id': item['id'],
          'description': item['description'],
          'category_name': item['category_name'],
          'subcategory_name': item['subcategory_name'],
          'unit_price': unitPrice,
          'cost_price': costPrice,
          'margin': margin,
          'margin_percent': marginPercent,
          'supplier_name': item['supplier_name'],
          'is_active': isActive,
        });

        totalValue += unitPrice;
        totalCost += costPrice;

        if (isActive) {
          activeItems++;
        } else {
          inactiveItems++;
        }
      }

      // Sort by margin percent (highest first)
      inventoryData.sort(
        (a, b) => (b['margin_percent'] as double).compareTo(
          a['margin_percent'] as double,
        ),
      );

      final totalMargin = totalValue - totalCost;
      final averageMargin = totalCost > 0
          ? (totalMargin / totalCost) * 100
          : 0.0;

      return {
        'inventory_items': inventoryData,
        'total_items': inventoryData.length,
        'active_items': activeItems,
        'inactive_items': inactiveItems,
        'total_value': totalValue,
        'total_cost': totalCost,
        'total_margin': totalMargin,
        'average_margin_percent': averageMargin,
        'category_filter': categoryName,
      };
    }, context: 'EnhancedReportingService.getInventoryReport');
  }

  /// Get top performing items
  Future<List<Map<String, dynamic>>> getTopPerformingItems({
    DateTime? startDate,
    DateTime? endDate,
    int limit = 10,
  }) async {
    return await ErrorHandler.handleAsync(() async {
      final report = await getItemPerformanceReport(
        startDate: startDate,
        endDate: endDate,
      );

      final items = report['item_stats'] as List<Map<String, dynamic>>;
      return items.take(limit).toList();
    }, context: 'EnhancedReportingService.getTopPerformingItems');
  }

  /// Get top performing users
  Future<List<Map<String, dynamic>>> getTopPerformingUsers({
    DateTime? startDate,
    DateTime? endDate,
    int limit = 10,
  }) async {
    return await ErrorHandler.handleAsync(() async {
      final report = await getUserPerformanceReport(
        startDate: startDate,
        endDate: endDate,
      );

      final users = report['user_stats'] as List<Map<String, dynamic>>;
      users.sort(
        (a, b) => (b['approved_value'] as double).compareTo(
          a['approved_value'] as double,
        ),
      );

      return users.take(limit).toList();
    }, context: 'EnhancedReportingService.getTopPerformingUsers');
  }
}

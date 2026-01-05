/// Sales report data model
class SalesReportModel {
  final DateTime startDate;
  final DateTime endDate;
  final String groupBy; // 'day', 'week', 'month', 'client', 'user'
  final double totalRevenue;
  final int totalQuotes;
  final int totalInvoices;
  final List<SalesReportItem> items;

  SalesReportModel({
    required this.startDate,
    required this.endDate,
    required this.groupBy,
    required this.totalRevenue,
    required this.totalQuotes,
    required this.totalInvoices,
    required this.items,
  });

  Map<String, dynamic> toJson() {
    return {
      'startDate': startDate.toIso8601String(),
      'endDate': endDate.toIso8601String(),
      'groupBy': groupBy,
      'totalRevenue': totalRevenue,
      'totalQuotes': totalQuotes,
      'totalInvoices': totalInvoices,
      'items': items.map((item) => item.toJson()).toList(),
    };
  }

  factory SalesReportModel.fromJson(Map<String, dynamic> json) {
    return SalesReportModel(
      startDate: DateTime.parse(json['startDate'] as String),
      endDate: DateTime.parse(json['endDate'] as String),
      groupBy: json['groupBy'] as String,
      totalRevenue: (json['totalRevenue'] as num).toDouble(),
      totalQuotes: json['totalQuotes'] as int,
      totalInvoices: json['totalInvoices'] as int,
      items: (json['items'] as List<dynamic>)
          .map((item) => SalesReportItem.fromJson(item as Map<String, dynamic>))
          .toList(),
    );
  }
}

/// Individual item in sales report
class SalesReportItem {
  final String label; // Date, client name, or user name depending on groupBy
  final double revenue;
  final int quoteCount;
  final int invoiceCount;
  final DateTime? date; // For time-based grouping

  SalesReportItem({
    required this.label,
    required this.revenue,
    required this.quoteCount,
    required this.invoiceCount,
    this.date,
  });

  Map<String, dynamic> toJson() {
    return {
      'label': label,
      'revenue': revenue,
      'quoteCount': quoteCount,
      'invoiceCount': invoiceCount,
      'date': date?.toIso8601String(),
    };
  }

  factory SalesReportItem.fromJson(Map<String, dynamic> json) {
    return SalesReportItem(
      label: json['label'] as String,
      revenue: (json['revenue'] as num).toDouble(),
      quoteCount: json['quoteCount'] as int,
      invoiceCount: json['invoiceCount'] as int,
      date: json['date'] != null
          ? DateTime.parse(json['date'] as String)
          : null,
    );
  }
}

/// Quote conversion report model
class QuoteConversionReportModel {
  final DateTime startDate;
  final DateTime endDate;
  final int totalQuotes;
  final int convertedQuotes;
  final int pendingQuotes;
  final int rejectedQuotes;
  final double conversionRate; // Percentage
  final double averageQuoteValue;
  final double averageConvertedValue;
  final List<ConversionByUser> conversionByUser;

  QuoteConversionReportModel({
    required this.startDate,
    required this.endDate,
    required this.totalQuotes,
    required this.convertedQuotes,
    required this.pendingQuotes,
    required this.rejectedQuotes,
    required this.conversionRate,
    required this.averageQuoteValue,
    required this.averageConvertedValue,
    required this.conversionByUser,
  });

  Map<String, dynamic> toJson() {
    return {
      'startDate': startDate.toIso8601String(),
      'endDate': endDate.toIso8601String(),
      'totalQuotes': totalQuotes,
      'convertedQuotes': convertedQuotes,
      'pendingQuotes': pendingQuotes,
      'rejectedQuotes': rejectedQuotes,
      'conversionRate': conversionRate,
      'averageQuoteValue': averageQuoteValue,
      'averageConvertedValue': averageConvertedValue,
      'conversionByUser': conversionByUser
          .map((item) => item.toJson())
          .toList(),
    };
  }

  factory QuoteConversionReportModel.fromJson(Map<String, dynamic> json) {
    return QuoteConversionReportModel(
      startDate: DateTime.parse(json['startDate'] as String),
      endDate: DateTime.parse(json['endDate'] as String),
      totalQuotes: json['totalQuotes'] as int,
      convertedQuotes: json['convertedQuotes'] as int,
      pendingQuotes: json['pendingQuotes'] as int,
      rejectedQuotes: json['rejectedQuotes'] as int,
      conversionRate: (json['conversionRate'] as num).toDouble(),
      averageQuoteValue: (json['averageQuoteValue'] as num).toDouble(),
      averageConvertedValue: (json['averageConvertedValue'] as num).toDouble(),
      conversionByUser: (json['conversionByUser'] as List<dynamic>)
          .map(
            (item) => ConversionByUser.fromJson(item as Map<String, dynamic>),
          )
          .toList(),
    );
  }
}

/// Conversion statistics by user
class ConversionByUser {
  final String userId;
  final String userName;
  final int totalQuotes;
  final int convertedQuotes;
  final double conversionRate;

  ConversionByUser({
    required this.userId,
    required this.userName,
    required this.totalQuotes,
    required this.convertedQuotes,
    required this.conversionRate,
  });

  Map<String, dynamic> toJson() {
    return {
      'userId': userId,
      'userName': userName,
      'totalQuotes': totalQuotes,
      'convertedQuotes': convertedQuotes,
      'conversionRate': conversionRate,
    };
  }

  factory ConversionByUser.fromJson(Map<String, dynamic> json) {
    return ConversionByUser(
      userId: json['userId'] as String,
      userName: json['userName'] as String,
      totalQuotes: json['totalQuotes'] as int,
      convertedQuotes: json['convertedQuotes'] as int,
      conversionRate: (json['conversionRate'] as num).toDouble(),
    );
  }
}

/// Revenue analytics report model
class RevenueReportModel {
  final DateTime startDate;
  final DateTime endDate;
  final double totalRevenue;
  final double averageOrderValue;
  final int totalOrders;
  final List<RevenueByPeriod> revenueByPeriod;
  final List<RevenueByClient> topClients;
  final List<RevenueByProduct> topProducts;

  RevenueReportModel({
    required this.startDate,
    required this.endDate,
    required this.totalRevenue,
    required this.averageOrderValue,
    required this.totalOrders,
    required this.revenueByPeriod,
    required this.topClients,
    required this.topProducts,
  });

  Map<String, dynamic> toJson() {
    return {
      'startDate': startDate.toIso8601String(),
      'endDate': endDate.toIso8601String(),
      'totalRevenue': totalRevenue,
      'averageOrderValue': averageOrderValue,
      'totalOrders': totalOrders,
      'revenueByPeriod': revenueByPeriod.map((item) => item.toJson()).toList(),
      'topClients': topClients.map((item) => item.toJson()).toList(),
      'topProducts': topProducts.map((item) => item.toJson()).toList(),
    };
  }

  factory RevenueReportModel.fromJson(Map<String, dynamic> json) {
    return RevenueReportModel(
      startDate: DateTime.parse(json['startDate'] as String),
      endDate: DateTime.parse(json['endDate'] as String),
      totalRevenue: (json['totalRevenue'] as num).toDouble(),
      averageOrderValue: (json['averageOrderValue'] as num).toDouble(),
      totalOrders: json['totalOrders'] as int,
      revenueByPeriod: (json['revenueByPeriod'] as List<dynamic>)
          .map((item) => RevenueByPeriod.fromJson(item as Map<String, dynamic>))
          .toList(),
      topClients: (json['topClients'] as List<dynamic>)
          .map((item) => RevenueByClient.fromJson(item as Map<String, dynamic>))
          .toList(),
      topProducts: (json['topProducts'] as List<dynamic>)
          .map(
            (item) => RevenueByProduct.fromJson(item as Map<String, dynamic>),
          )
          .toList(),
    );
  }
}

/// Revenue by time period
class RevenueByPeriod {
  final DateTime date;
  final String label;
  final double revenue;
  final int orderCount;

  RevenueByPeriod({
    required this.date,
    required this.label,
    required this.revenue,
    required this.orderCount,
  });

  Map<String, dynamic> toJson() {
    return {
      'date': date.toIso8601String(),
      'label': label,
      'revenue': revenue,
      'orderCount': orderCount,
    };
  }

  factory RevenueByPeriod.fromJson(Map<String, dynamic> json) {
    return RevenueByPeriod(
      date: DateTime.parse(json['date'] as String),
      label: json['label'] as String,
      revenue: (json['revenue'] as num).toDouble(),
      orderCount: json['orderCount'] as int,
    );
  }
}

/// Revenue by client
class RevenueByClient {
  final String clientId;
  final String clientName;
  final double revenue;
  final int orderCount;

  RevenueByClient({
    required this.clientId,
    required this.clientName,
    required this.revenue,
    required this.orderCount,
  });

  Map<String, dynamic> toJson() {
    return {
      'clientId': clientId,
      'clientName': clientName,
      'revenue': revenue,
      'orderCount': orderCount,
    };
  }

  factory RevenueByClient.fromJson(Map<String, dynamic> json) {
    return RevenueByClient(
      clientId: json['clientId'] as String,
      clientName: json['clientName'] as String,
      revenue: (json['revenue'] as num).toDouble(),
      orderCount: json['orderCount'] as int,
    );
  }
}

/// Revenue by product
class RevenueByProduct {
  final String productId;
  final String productName;
  final double revenue;
  final int quantitySold;

  RevenueByProduct({
    required this.productId,
    required this.productName,
    required this.revenue,
    required this.quantitySold,
  });

  Map<String, dynamic> toJson() {
    return {
      'productId': productId,
      'productName': productName,
      'revenue': revenue,
      'quantitySold': quantitySold,
    };
  }

  factory RevenueByProduct.fromJson(Map<String, dynamic> json) {
    return RevenueByProduct(
      productId: json['productId'] as String,
      productName: json['productName'] as String,
      revenue: (json['revenue'] as num).toDouble(),
      quantitySold: json['quantitySold'] as int,
    );
  }
}

/// Client statistics report model
class ClientStatisticsModel {
  final int totalClients;
  final int activeClients; // Clients with quotes in the period
  final int newClients; // Clients added in the period
  final double averageRevenuePerClient;
  final List<ClientStatItem> topClients;
  final List<ClientStatItem> clientsByQuoteCount;

  ClientStatisticsModel({
    required this.totalClients,
    required this.activeClients,
    required this.newClients,
    required this.averageRevenuePerClient,
    required this.topClients,
    required this.clientsByQuoteCount,
  });

  Map<String, dynamic> toJson() {
    return {
      'totalClients': totalClients,
      'activeClients': activeClients,
      'newClients': newClients,
      'averageRevenuePerClient': averageRevenuePerClient,
      'topClients': topClients.map((item) => item.toJson()).toList(),
      'clientsByQuoteCount': clientsByQuoteCount
          .map((item) => item.toJson())
          .toList(),
    };
  }

  factory ClientStatisticsModel.fromJson(Map<String, dynamic> json) {
    return ClientStatisticsModel(
      totalClients: json['totalClients'] as int,
      activeClients: json['activeClients'] as int,
      newClients: json['newClients'] as int,
      averageRevenuePerClient: (json['averageRevenuePerClient'] as num)
          .toDouble(),
      topClients: (json['topClients'] as List<dynamic>)
          .map((item) => ClientStatItem.fromJson(item as Map<String, dynamic>))
          .toList(),
      clientsByQuoteCount: (json['clientsByQuoteCount'] as List<dynamic>)
          .map((item) => ClientStatItem.fromJson(item as Map<String, dynamic>))
          .toList(),
    );
  }
}

/// Individual client statistics item
class ClientStatItem {
  final String clientId;
  final String clientName;
  final double totalRevenue;
  final int quoteCount;
  final DateTime? lastQuoteDate;

  ClientStatItem({
    required this.clientId,
    required this.clientName,
    required this.totalRevenue,
    required this.quoteCount,
    this.lastQuoteDate,
  });

  Map<String, dynamic> toJson() {
    return {
      'clientId': clientId,
      'clientName': clientName,
      'totalRevenue': totalRevenue,
      'quoteCount': quoteCount,
      'lastQuoteDate': lastQuoteDate?.toIso8601String(),
    };
  }

  factory ClientStatItem.fromJson(Map<String, dynamic> json) {
    return ClientStatItem(
      clientId: json['clientId'] as String,
      clientName: json['clientName'] as String,
      totalRevenue: (json['totalRevenue'] as num).toDouble(),
      quoteCount: json['quoteCount'] as int,
      lastQuoteDate: json['lastQuoteDate'] != null
          ? DateTime.parse(json['lastQuoteDate'] as String)
          : null,
    );
  }
}

/// Item performance report model
class ItemPerformanceReportModel {
  final DateTime startDate;
  final DateTime endDate;
  final List<ItemPerformanceItem> items;
  final int totalItemsSold;
  final double totalRevenue;
  final ItemPerformanceItem? topItem;

  ItemPerformanceReportModel({
    required this.startDate,
    required this.endDate,
    required this.items,
    required this.totalItemsSold,
    required this.totalRevenue,
    this.topItem,
  });

  Map<String, dynamic> toJson() {
    return {
      'startDate': startDate.toIso8601String(),
      'endDate': endDate.toIso8601String(),
      'items': items.map((item) => item.toJson()).toList(),
      'totalItemsSold': totalItemsSold,
      'totalRevenue': totalRevenue,
      'topItem': topItem?.toJson(),
    };
  }

  factory ItemPerformanceReportModel.fromJson(Map<String, dynamic> json) {
    return ItemPerformanceReportModel(
      startDate: DateTime.parse(json['startDate'] as String),
      endDate: DateTime.parse(json['endDate'] as String),
      items: (json['items'] as List<dynamic>)
          .map(
            (item) =>
                ItemPerformanceItem.fromJson(item as Map<String, dynamic>),
          )
          .toList(),
      totalItemsSold: json['totalItemsSold'] as int,
      totalRevenue: (json['totalRevenue'] as num).toDouble(),
      topItem: json['topItem'] != null
          ? ItemPerformanceItem.fromJson(
              json['topItem'] as Map<String, dynamic>,
            )
          : null,
    );
  }
}

/// Individual item performance data
class ItemPerformanceItem {
  final String itemId;
  final String itemName;
  final String? itemCode;
  final String? description;
  final String? category;
  final int quantitySold;
  final double revenue;
  final double totalRevenue; // Alias for revenue for backward compatibility
  final double averagePrice;
  final int quoteCount;

  ItemPerformanceItem({
    required this.itemId,
    required this.itemName,
    this.itemCode,
    this.description,
    this.category,
    required this.quantitySold,
    required this.revenue,
    required this.averagePrice,
    required this.quoteCount,
  }) : totalRevenue = revenue;

  Map<String, dynamic> toJson() {
    return {
      'itemId': itemId,
      'itemName': itemName,
      'itemCode': itemCode,
      'description': description,
      'category': category,
      'quantitySold': quantitySold,
      'revenue': revenue,
      'totalRevenue': totalRevenue,
      'averagePrice': averagePrice,
      'quoteCount': quoteCount,
    };
  }

  factory ItemPerformanceItem.fromJson(Map<String, dynamic> json) {
    return ItemPerformanceItem(
      itemId: json['itemId'] as String,
      itemName: json['itemName'] as String,
      itemCode: json['itemCode'] as String?,
      description: json['description'] as String?,
      category: json['category'] as String?,
      quantitySold: json['quantitySold'] as int,
      revenue: (json['revenue'] as num).toDouble(),
      averagePrice: (json['averagePrice'] as num).toDouble(),
      quoteCount: json['quoteCount'] as int,
    );
  }
}

/// Inventory report model
class InventoryReportModel {
  final DateTime generatedAt;
  final List<InventoryItem> items;
  final int totalItems;
  final int lowStockItems;
  final int outOfStockItems;
  final double totalInventoryValue;

  InventoryReportModel({
    required this.generatedAt,
    required this.items,
    required this.totalItems,
    required this.lowStockItems,
    required this.outOfStockItems,
    required this.totalInventoryValue,
  });

  Map<String, dynamic> toJson() {
    return {
      'generatedAt': generatedAt.toIso8601String(),
      'items': items.map((item) => item.toJson()).toList(),
      'totalItems': totalItems,
      'lowStockItems': lowStockItems,
      'outOfStockItems': outOfStockItems,
      'totalInventoryValue': totalInventoryValue,
    };
  }

  factory InventoryReportModel.fromJson(Map<String, dynamic> json) {
    return InventoryReportModel(
      generatedAt: DateTime.parse(json['generatedAt'] as String),
      items: (json['items'] as List<dynamic>)
          .map((item) => InventoryItem.fromJson(item as Map<String, dynamic>))
          .toList(),
      totalItems: json['totalItems'] as int,
      lowStockItems: json['lowStockItems'] as int,
      outOfStockItems: json['outOfStockItems'] as int,
      totalInventoryValue: (json['totalInventoryValue'] as num).toDouble(),
    );
  }
}

/// Individual inventory item
class InventoryItem {
  final String itemId;
  final String itemName;
  final String? itemCode;
  final String? description;
  final String? category;
  final int quantity;
  final double unitPrice;
  final double totalValue;
  final String status; // 'in_stock', 'low_stock', 'out_of_stock'
  final int? lowStockThreshold;

  InventoryItem({
    required this.itemId,
    required this.itemName,
    this.itemCode,
    this.description,
    this.category,
    required this.quantity,
    required this.unitPrice,
    required this.totalValue,
    required this.status,
    this.lowStockThreshold,
  });

  Map<String, dynamic> toJson() {
    return {
      'itemId': itemId,
      'itemName': itemName,
      'itemCode': itemCode,
      'description': description,
      'category': category,
      'quantity': quantity,
      'unitPrice': unitPrice,
      'totalValue': totalValue,
      'status': status,
      'lowStockThreshold': lowStockThreshold,
    };
  }

  factory InventoryItem.fromJson(Map<String, dynamic> json) {
    return InventoryItem(
      itemId: json['itemId'] as String,
      itemName: json['itemName'] as String,
      itemCode: json['itemCode'] as String?,
      description: json['description'] as String?,
      category: json['category'] as String?,
      quantity: json['quantity'] as int,
      unitPrice: (json['unitPrice'] as num).toDouble(),
      totalValue: (json['totalValue'] as num).toDouble(),
      status: json['status'] as String,
      lowStockThreshold: json['lowStockThreshold'] as int?,
    );
  }
}

/// User activity report model
class UserActivityReportModel {
  final DateTime startDate;
  final DateTime endDate;
  final List<UserActivityItem> users;
  final int totalQuotesCreated;
  final double totalRevenue;

  UserActivityReportModel({
    required this.startDate,
    required this.endDate,
    required this.users,
    required this.totalQuotesCreated,
    required this.totalRevenue,
  });

  Map<String, dynamic> toJson() {
    return {
      'startDate': startDate.toIso8601String(),
      'endDate': endDate.toIso8601String(),
      'users': users.map((user) => user.toJson()).toList(),
      'totalQuotesCreated': totalQuotesCreated,
      'totalRevenue': totalRevenue,
    };
  }

  factory UserActivityReportModel.fromJson(Map<String, dynamic> json) {
    return UserActivityReportModel(
      startDate: DateTime.parse(json['startDate'] as String),
      endDate: DateTime.parse(json['endDate'] as String),
      users: (json['users'] as List<dynamic>)
          .map(
            (user) => UserActivityItem.fromJson(user as Map<String, dynamic>),
          )
          .toList(),
      totalQuotesCreated: json['totalQuotesCreated'] as int,
      totalRevenue: (json['totalRevenue'] as num).toDouble(),
    );
  }
}

/// Individual user activity data
class UserActivityItem {
  final String userId;
  final String userName;
  final int quotesCreated;
  final int quotesConverted;
  final double conversionRate;
  final double totalRevenue;
  final double averageQuoteValue;
  final DateTime? lastActivityDate;

  UserActivityItem({
    required this.userId,
    required this.userName,
    required this.quotesCreated,
    required this.quotesConverted,
    required this.conversionRate,
    required this.totalRevenue,
    required this.averageQuoteValue,
    this.lastActivityDate,
  });

  Map<String, dynamic> toJson() {
    return {
      'userId': userId,
      'userName': userName,
      'quotesCreated': quotesCreated,
      'quotesConverted': quotesConverted,
      'conversionRate': conversionRate,
      'totalRevenue': totalRevenue,
      'averageQuoteValue': averageQuoteValue,
      'lastActivityDate': lastActivityDate?.toIso8601String(),
    };
  }

  factory UserActivityItem.fromJson(Map<String, dynamic> json) {
    return UserActivityItem(
      userId: json['userId'] as String,
      userName: json['userName'] as String,
      quotesCreated: json['quotesCreated'] as int,
      quotesConverted: json['quotesConverted'] as int,
      conversionRate: (json['conversionRate'] as num).toDouble(),
      totalRevenue: (json['totalRevenue'] as num).toDouble(),
      averageQuoteValue: (json['averageQuoteValue'] as num).toDouble(),
      lastActivityDate: json['lastActivityDate'] != null
          ? DateTime.parse(json['lastActivityDate'] as String)
          : null,
    );
  }
}

/// User performance report model
class UserPerformanceReportModel {
  final DateTime startDate;
  final DateTime endDate;
  final List<UserPerformanceItem> users;
  final int totalUsers;
  final double totalRevenue;
  final int totalInvoices;

  UserPerformanceReportModel({
    required this.startDate,
    required this.endDate,
    required this.users,
    required this.totalUsers,
    required this.totalRevenue,
    required this.totalInvoices,
  });

  Map<String, dynamic> toJson() {
    return {
      'startDate': startDate.toIso8601String(),
      'endDate': endDate.toIso8601String(),
      'users': users.map((u) => u.toJson()).toList(),
      'totalUsers': totalUsers,
      'totalRevenue': totalRevenue,
      'totalInvoices': totalInvoices,
    };
  }

  factory UserPerformanceReportModel.fromJson(Map<String, dynamic> json) {
    return UserPerformanceReportModel(
      startDate: DateTime.parse(json['startDate'] as String),
      endDate: DateTime.parse(json['endDate'] as String),
      users: (json['users'] as List<dynamic>)
          .map((u) => UserPerformanceItem.fromJson(u as Map<String, dynamic>))
          .toList(),
      totalUsers: (json['totalUsers'] as int?) ?? 0,
      totalRevenue: (json['totalRevenue'] as num?)?.toDouble() ?? 0.0,
      totalInvoices:
          (json['totalInvoices'] as int?) ??
          (json['totalQuotes'] as int?) ??
          0, // Support both for backward compatibility
    );
  }
}

/// Individual user performance item
class UserPerformanceItem {
  final String userId;
  final String userName;
  final int quotesCreated;
  final int quotesConverted;
  final double totalRevenue;
  final double averageQuoteValue;
  final double conversionRate; // Percentage
  final int rank; // Performance ranking

  UserPerformanceItem({
    required this.userId,
    required this.userName,
    required this.quotesCreated,
    required this.quotesConverted,
    required this.totalRevenue,
    required this.averageQuoteValue,
    required this.conversionRate,
    required this.rank,
  });

  Map<String, dynamic> toJson() {
    return {
      'userId': userId,
      'userName': userName,
      'quotesCreated': quotesCreated,
      'quotesConverted': quotesConverted,
      'totalRevenue': totalRevenue,
      'averageQuoteValue': averageQuoteValue,
      'conversionRate': conversionRate,
      'rank': rank,
    };
  }

  factory UserPerformanceItem.fromJson(Map<String, dynamic> json) {
    return UserPerformanceItem(
      userId: json['userId'] as String,
      userName: json['userName'] as String,
      quotesCreated: json['quotesCreated'] as int,
      quotesConverted: json['quotesConverted'] as int,
      totalRevenue: (json['totalRevenue'] as num).toDouble(),
      averageQuoteValue: (json['averageQuoteValue'] as num).toDouble(),
      conversionRate: (json['conversionRate'] as num).toDouble(),
      rank: json['rank'] as int,
    );
  }
}

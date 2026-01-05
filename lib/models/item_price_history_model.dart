/// Model for tracking item price changes over time
class ItemPriceHistoryModel {
  final String id;
  final String itemId;
  final double oldPrice;
  final double newPrice;
  final double priceChange; // Calculated: newPrice - oldPrice
  final double percentageChange; // Calculated: (priceChange / oldPrice) * 100
  final String changedBy; // User ID who made the change
  final String? reason; // Optional reason for price change
  final DateTime changedAt;

  ItemPriceHistoryModel({
    required this.id,
    required this.itemId,
    required this.oldPrice,
    required this.newPrice,
    required this.changedBy,
    this.reason,
    required this.changedAt,
  }) : priceChange = newPrice - oldPrice,
       percentageChange = oldPrice > 0
           ? ((newPrice - oldPrice) / oldPrice) * 100
           : 0;

  factory ItemPriceHistoryModel.fromJson(Map<String, dynamic> json) {
    return ItemPriceHistoryModel(
      id: json['id'] as String,
      itemId: json['item_id'] as String,
      oldPrice: (json['old_price'] as num).toDouble(),
      newPrice: (json['new_price'] as num).toDouble(),
      changedBy: json['changed_by'] as String,
      reason: json['reason'] as String?,
      changedAt: DateTime.parse(json['changed_at'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'item_id': itemId,
      'old_price': oldPrice,
      'new_price': newPrice,
      'price_change': priceChange,
      'percentage_change': percentageChange,
      'changed_by': changedBy,
      'reason': reason,
      'changed_at': changedAt.toIso8601String(),
    };
  }

  /// Get formatted price change string
  String get formattedPriceChange {
    final sign = priceChange >= 0 ? '+' : '';
    return '$sign${priceChange.toStringAsFixed(2)}';
  }

  /// Get formatted percentage change string
  String get formattedPercentageChange {
    final sign = percentageChange >= 0 ? '+' : '';
    return '$sign${percentageChange.toStringAsFixed(2)}%';
  }

  /// Check if price increased
  bool get isPriceIncrease => priceChange > 0;

  /// Check if price decreased
  bool get isPriceDecrease => priceChange < 0;
}

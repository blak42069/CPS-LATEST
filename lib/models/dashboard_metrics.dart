/// Model for admin dashboard metrics
class DashboardMetrics {
  final double revenue;
  final int totalInvoices;
  final int totalQuotes;
  final int pendingRequests;
  final int totalClients;
  final int totalItems;
  final int lowStockItems;
  final DateTime timestamp;

  DashboardMetrics({
    required this.revenue,
    required this.totalInvoices,
    required this.totalQuotes,
    required this.pendingRequests,
    required this.totalClients,
    required this.totalItems,
    required this.lowStockItems,
    required this.timestamp,
  });

  factory DashboardMetrics.fromMap(Map<String, dynamic> map) {
    return DashboardMetrics(
      revenue: (map['revenue'] as num?)?.toDouble() ?? 0.0,
      totalInvoices: (map['total_invoices'] as int?) ?? 0,
      totalQuotes: (map['total_quotes'] as int?) ?? 0,
      pendingRequests: (map['pending_requests'] as int?) ?? 0,
      totalClients: (map['total_clients'] as int?) ?? 0,
      totalItems: (map['total_items'] as int?) ?? 0,
      lowStockItems: (map['low_stock_items'] as int?) ?? 0,
      timestamp: map['timestamp'] != null
          ? DateTime.parse(map['timestamp'] as String)
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'revenue': revenue,
      'total_invoices': totalInvoices,
      'total_quotes': totalQuotes,
      'pending_requests': pendingRequests,
      'total_clients': totalClients,
      'total_items': totalItems,
      'low_stock_items': lowStockItems,
      'timestamp': timestamp.toIso8601String(),
    };
  }
}

/// Model for access request item
class RequestAccessItem {
  final String id;
  final String firstName;
  final String lastName;
  final String email;
  final String? phone;
  final DateTime requestDate;
  final String status;

  RequestAccessItem({
    required this.id,
    required this.firstName,
    required this.lastName,
    required this.email,
    this.phone,
    required this.requestDate,
    required this.status,
  });

  factory RequestAccessItem.fromMap(Map<String, dynamic> map) {
    return RequestAccessItem(
      id: map['id'] as String,
      firstName: map['first_name'] as String,
      lastName: map['last_name'] as String,
      email: map['email'] as String,
      phone: map['phone'] as String?,
      requestDate: DateTime.parse(
        map['request_date'] as String? ?? map['created_at'] as String,
      ),
      status: map['status'] as String? ?? 'pending',
    );
  }
}

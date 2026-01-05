import '../models/report_models.dart';
import '../models/quote_model.dart';
import '../utils/error_handler.dart';
import '../utils/logger.dart';
import '../utils/model_adapter.dart';
import 'storage/storage_provider.dart';
import 'storage/storage_provider_factory.dart';
import '../utils/supabase_config.dart';

class ReportingService {
  late StorageProvider _storageProvider;
  final StorageProviderFactory _factory = StorageProviderFactory();
  static final Logger _logger = Logger.getLogger('ReportingService');
  bool _initialized = false;

  // Initialize the storage provider
  Future<void> _initializeProvider() async {
    if (!_initialized) {
      _storageProvider = await _factory.getCurrentProvider();
      await _storageProvider.initialize();
      _initialized = true;
    }
  }

  /// Generate sales report
  /// groupBy: 'day', 'week', 'month', 'client', 'user'
  Future<SalesReportModel> generateSalesReport({
    required DateTime startDate,
    required DateTime endDate,
    required String groupBy,
  }) async {
    return await ErrorHandler.handleAsync(() async {
      await _initializeProvider();
      _logger.i(
        'Generating sales report from $startDate to $endDate, grouped by $groupBy',
      );

      // Use optimized database function with date filtering
      final response = await _storageProvider.rpc('get_quotes_with_items', {
        'p_start_date': startDate.toIso8601String(),
        'p_end_date': endDate.toIso8601String(),
      });

      _logger.d('Sales RPC response type: ${response.runtimeType}');

      // Handle both List and JSONB array responses
      List<dynamic> quotesData;
      if (response is List) {
        quotesData = response;
      } else if (response is Map && response.containsKey('data')) {
        quotesData = response['data'] is List
            ? (response['data'] as List)
            : <dynamic>[];
      } else {
        _logger.w('Unexpected response format, using empty list');
        quotesData = [];
      }

      _logger.i('Processing ${quotesData.length} quotes for sales report');
      final quotes = quotesData
          .map((data) => _quoteFromDb(data as Map<String, dynamic>))
          .toList();

      // Calculate totals
      // Revenue should only be calculated from invoices, not quotes
      final invoices = quotes
          .where((q) => q.documentType.toLowerCase() == 'invoice')
          .toList();
      double totalRevenue = invoices.fold<double>(
        0.0,
        (sum, q) => sum + q.total,
      );
      int totalQuotes = quotes.length;
      int totalInvoices = invoices.length;

      // Group data based on groupBy parameter
      List<SalesReportItem> items = [];

      if (groupBy == 'client') {
        items = _groupByClient(quotes);
      } else if (groupBy == 'user') {
        items = _groupByUser(quotes);
      } else {
        items = _groupByPeriod(quotes, groupBy, startDate, endDate);
      }

      return SalesReportModel(
        startDate: startDate,
        endDate: endDate,
        groupBy: groupBy,
        totalRevenue: totalRevenue,
        totalQuotes: totalQuotes,
        totalInvoices: totalInvoices,
        items: items,
      );
    }, context: 'Generating sales report');
  }

  /// Generate quote conversion report
  Future<QuoteConversionReportModel> generateQuoteConversionReport({
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    return await ErrorHandler.handleAsync(() async {
      await _initializeProvider();
      _logger.i(
        'Generating quote conversion report from $startDate to $endDate',
      );

      // Use optimized database function with date filtering
      final response = await _storageProvider.rpc('get_quotes_with_items', {
        'p_start_date': startDate.toIso8601String(),
        'p_end_date': endDate.toIso8601String(),
      });

      _logger.d('RPC response type: ${response.runtimeType}');
      _logger.d('RPC response: $response');

      // Handle both List and JSONB array responses
      List<dynamic> quotesData;
      if (response is List) {
        quotesData = response;
      } else if (response is Map && response.containsKey('data')) {
        quotesData = response['data'] is List
            ? (response['data'] as List)
            : <dynamic>[];
      } else {
        _logger.w('Unexpected response format, using empty list');
        quotesData = [];
      }

      _logger.i('Processing ${quotesData.length} quotes for conversion report');
      final quotes = quotesData
          .map((data) => _quoteFromDb(data as Map<String, dynamic>))
          .toList();

      int totalQuotes = quotes.length;
      int convertedQuotes = quotes
          .where((q) => q.documentType.toLowerCase() == 'invoice')
          .length;
      int pendingQuotes = quotes
          .where((q) => q.documentType.toLowerCase() == 'quote')
          .length;
      int rejectedQuotes = quotes
          .where((q) => q.documentType.toLowerCase() == 'rejected')
          .length;

      double conversionRate = totalQuotes > 0
          ? (convertedQuotes / totalQuotes) * 100
          : 0;

      double totalQuoteValue = quotes.fold<double>(
        0.0,
        (double sum, q) => sum + q.total,
      );
      double totalConvertedValue = quotes
          .where((q) => q.documentType.toLowerCase() == 'invoice')
          .fold<double>(0.0, (double sum, q) => sum + q.total);

      double averageQuoteValue = totalQuotes > 0
          ? totalQuoteValue / totalQuotes
          : 0;
      double averageConvertedValue = convertedQuotes > 0
          ? totalConvertedValue / convertedQuotes
          : 0;

      // Group by user
      List<ConversionByUser> conversionByUser = _calculateConversionByUser(
        quotes,
      );

      return QuoteConversionReportModel(
        startDate: startDate,
        endDate: endDate,
        totalQuotes: totalQuotes,
        convertedQuotes: convertedQuotes,
        pendingQuotes: pendingQuotes,
        rejectedQuotes: rejectedQuotes,
        conversionRate: conversionRate,
        averageQuoteValue: averageQuoteValue,
        averageConvertedValue: averageConvertedValue,
        conversionByUser: conversionByUser,
      );
    }, context: 'Generating quote conversion report');
  }

  /// Generate revenue report
  Future<RevenueReportModel> generateRevenueReport({
    required DateTime startDate,
    required DateTime endDate,
    String period = 'month', // 'day', 'week', 'month'
  }) async {
    return await ErrorHandler.handleAsync(() async {
      await _initializeProvider();
      _logger.i('Generating revenue report from $startDate to $endDate');

      // Use optimized database function with date and document type filtering
      // Filter for invoices only (converted quotes) - use lowercase to match database
      final response = await _storageProvider.rpc('get_quotes_with_items', {
        'p_start_date': startDate.toIso8601String(),
        'p_end_date': endDate.toIso8601String(),
        'p_document_type': 'invoice',
      });

      _logger.d('Revenue RPC response type: ${response.runtimeType}');

      // Handle both List and JSONB array responses
      List<dynamic> quotesData;
      if (response is List) {
        quotesData = response;
      } else if (response is Map && response.containsKey('data')) {
        quotesData = response['data'] is List
            ? (response['data'] as List)
            : <dynamic>[];
      } else {
        _logger.w('Unexpected response format, using empty list');
        quotesData = [];
      }

      _logger.i('Processing ${quotesData.length} invoices for revenue report');
      final invoices = quotesData
          .map((data) => _quoteFromDb(data as Map<String, dynamic>))
          .toList();

      // Calculate total revenue from invoice totals
      double totalRevenue = invoices.fold<double>(
        0.0,
        (sum, q) => sum + q.total,
      );
      int totalOrders = invoices.length;
      double averageOrderValue = totalOrders > 0
          ? totalRevenue / totalOrders
          : 0;

      // Revenue by period
      List<RevenueByPeriod> revenueByPeriod = _calculateRevenueByPeriod(
        invoices,
        period,
        startDate,
        endDate,
      );

      // Top clients
      List<RevenueByClient> topClients = _calculateTopClients(invoices);

      // Top products
      List<RevenueByProduct> topProducts = await _calculateTopProducts(
        invoices,
      );

      return RevenueReportModel(
        startDate: startDate,
        endDate: endDate,
        totalRevenue: totalRevenue,
        averageOrderValue: averageOrderValue,
        totalOrders: totalOrders,
        revenueByPeriod: revenueByPeriod,
        topClients: topClients,
        topProducts: topProducts,
      );
    }, context: 'Generating revenue report');
  }

  /// Generate client statistics
  Future<ClientStatisticsModel> generateClientStatistics({
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    return await ErrorHandler.handleAsync(() async {
      await _initializeProvider();
      _logger.i('Generating client statistics from $startDate to $endDate');

      // Get all clients
      final clientsResponse = await _storageProvider.select(
        SupabaseConfig.clientsTable,
      );

      int totalClients = clientsResponse.length;

      // Use optimized database function with date filtering
      final response = await _storageProvider.rpc('get_quotes_with_items', {
        'p_start_date': startDate.toIso8601String(),
        'p_end_date': endDate.toIso8601String(),
      });

      _logger.d('Client stats RPC response type: ${response.runtimeType}');

      // Handle both List and JSONB array responses
      List<dynamic> quotesData;
      if (response is List) {
        quotesData = response;
      } else if (response is Map && response.containsKey('data')) {
        quotesData = response['data'] is List
            ? (response['data'] as List)
            : <dynamic>[];
      } else {
        _logger.w('Unexpected response format, using empty list');
        quotesData = [];
      }

      _logger.i('Processing ${quotesData.length} quotes for client statistics');
      final quotes = quotesData
          .map((data) => _quoteFromDb(data as Map<String, dynamic>))
          .toList();

      // Calculate active clients
      Set<String> activeClientIds = quotes.map((q) => q.custCode).toSet();
      int activeClients = activeClientIds.length;

      // Calculate new clients in the period
      int newClients = clientsResponse.where((client) {
        final createdAt = DateTime.parse(
          (client['created_at'] as String?) ?? '',
        );
        return createdAt.isAfter(startDate.subtract(const Duration(days: 1))) &&
            createdAt.isBefore(endDate.add(const Duration(days: 1)));
      }).length;

      // Calculate average revenue per client
      // Revenue should only be calculated from invoices, not quotes
      final invoices = quotes
          .where((q) => q.documentType.toLowerCase() == 'invoice')
          .toList();
      double totalRevenue = invoices.fold<double>(
        0.0,
        (sum, q) => sum + q.total,
      );
      double averageRevenuePerClient = activeClients > 0
          ? totalRevenue / activeClients
          : 0;

      // Top clients by revenue
      List<ClientStatItem> topClients = _calculateClientStats(
        quotes,
        sortBy: 'revenue',
      );

      // Clients by quote count
      List<ClientStatItem> clientsByQuoteCount = _calculateClientStats(
        quotes,
        sortBy: 'count',
      );

      return ClientStatisticsModel(
        totalClients: totalClients,
        activeClients: activeClients,
        newClients: newClients,
        averageRevenuePerClient: averageRevenuePerClient,
        topClients: topClients.take(10).toList(),
        clientsByQuoteCount: clientsByQuoteCount.take(10).toList(),
      );
    }, context: 'Generating client statistics');
  }

  // Helper methods

  List<SalesReportItem> _groupByClient(List<QuoteModel> quotes) {
    Map<String, SalesReportItem> clientMap = {};

    for (var quote in quotes) {
      if (!clientMap.containsKey(quote.custCode)) {
        clientMap[quote.custCode] = SalesReportItem(
          label: quote.clientName,
          revenue: 0,
          quoteCount: 0,
          invoiceCount: 0,
        );
      }

      final item = clientMap[quote.custCode]!;
      final isInvoice = quote.documentType.toLowerCase() == 'invoice';
      clientMap[quote.custCode] = SalesReportItem(
        label: item.label,
        // Only add revenue from invoices, not quotes
        revenue: item.revenue + (isInvoice ? quote.total : 0),
        quoteCount: item.quoteCount + 1,
        invoiceCount: item.invoiceCount + (isInvoice ? 1 : 0),
      );
    }

    return clientMap.values.toList()
      ..sort((a, b) => b.revenue.compareTo(a.revenue));
  }

  List<SalesReportItem> _groupByUser(List<QuoteModel> quotes) {
    Map<String, SalesReportItem> userMap = {};

    for (var quote in quotes) {
      final userName = quote.createdByUserName;
      if (!userMap.containsKey(userName)) {
        userMap[userName] = SalesReportItem(
          label: userName,
          revenue: 0,
          quoteCount: 0,
          invoiceCount: 0,
        );
      }

      final item = userMap[userName]!;
      final isInvoice = quote.documentType.toLowerCase() == 'invoice';
      userMap[userName] = SalesReportItem(
        label: item.label,
        // Only add revenue from invoices, not quotes
        revenue: item.revenue + (isInvoice ? quote.total : 0),
        quoteCount: item.quoteCount + 1,
        invoiceCount: item.invoiceCount + (isInvoice ? 1 : 0),
      );
    }

    return userMap.values.toList()
      ..sort((a, b) => b.revenue.compareTo(a.revenue));
  }

  List<SalesReportItem> _groupByPeriod(
    List<QuoteModel> quotes,
    String period,
    DateTime startDate,
    DateTime endDate,
  ) {
    Map<String, SalesReportItem> periodMap = {};

    for (var quote in quotes) {
      String key;
      String label;
      DateTime periodDate;

      if (period == 'day') {
        periodDate = DateTime(
          quote.date.year,
          quote.date.month,
          quote.date.day,
        );
        key = periodDate.toIso8601String();
        label = '${periodDate.day}/${periodDate.month}/${periodDate.year}';
      } else if (period == 'week') {
        // Get start of week (Monday)
        int daysToSubtract = quote.date.weekday - 1;
        periodDate = DateTime(
          quote.date.year,
          quote.date.month,
          quote.date.day,
        ).subtract(Duration(days: daysToSubtract));
        key = periodDate.toIso8601String();
        label =
            'Week of ${periodDate.day}/${periodDate.month}/${periodDate.year}';
      } else {
        // month
        periodDate = DateTime(quote.date.year, quote.date.month, 1);
        key = periodDate.toIso8601String();
        label = '${periodDate.month}/${periodDate.year}';
      }

      if (!periodMap.containsKey(key)) {
        periodMap[key] = SalesReportItem(
          label: label,
          revenue: 0,
          quoteCount: 0,
          invoiceCount: 0,
          date: periodDate,
        );
      }

      final item = periodMap[key]!;
      final isInvoice = quote.documentType.toLowerCase() == 'invoice';
      periodMap[key] = SalesReportItem(
        label: item.label,
        // Only add revenue from invoices, not quotes
        revenue: item.revenue + (isInvoice ? quote.total : 0),
        quoteCount: item.quoteCount + 1,
        invoiceCount: item.invoiceCount + (isInvoice ? 1 : 0),
        date: item.date,
      );
    }

    return periodMap.values.toList()
      ..sort((a, b) => a.date!.compareTo(b.date!));
  }

  List<ConversionByUser> _calculateConversionByUser(List<QuoteModel> quotes) {
    Map<String, Map<String, dynamic>> userMap = {};

    for (var quote in quotes) {
      final userName = quote.createdByUserName;
      if (!userMap.containsKey(userName)) {
        userMap[userName] = {
          'userName': userName,
          'totalQuotes': 0,
          'convertedQuotes': 0,
        };
      }

      userMap[userName]!['totalQuotes'] += 1;
      if (quote.documentType.toLowerCase() == 'invoice') {
        userMap[userName]!['convertedQuotes'] += 1;
      }
    }

    return userMap.entries.map((entry) {
      final totalQuotes = entry.value['totalQuotes'] as int;
      final convertedQuotes = entry.value['convertedQuotes'] as int;
      final conversionRate = totalQuotes > 0
          ? (convertedQuotes / totalQuotes) * 100
          : 0.0;

      return ConversionByUser(
        userId: entry.key,
        userName: (entry.value['userName'] as String?) ?? '',
        totalQuotes: totalQuotes,
        convertedQuotes: convertedQuotes,
        conversionRate: conversionRate,
      );
    }).toList()..sort((a, b) => b.conversionRate.compareTo(a.conversionRate));
  }

  List<RevenueByPeriod> _calculateRevenueByPeriod(
    List<QuoteModel> invoices,
    String period,
    DateTime startDate,
    DateTime endDate,
  ) {
    Map<String, RevenueByPeriod> periodMap = {};

    for (var invoice in invoices) {
      String key;
      String label;
      DateTime periodDate;

      if (period == 'day') {
        periodDate = DateTime(
          invoice.date.year,
          invoice.date.month,
          invoice.date.day,
        );
        key = periodDate.toIso8601String();
        label = '${periodDate.day}/${periodDate.month}/${periodDate.year}';
      } else if (period == 'week') {
        int daysToSubtract = invoice.date.weekday - 1;
        periodDate = DateTime(
          invoice.date.year,
          invoice.date.month,
          invoice.date.day,
        ).subtract(Duration(days: daysToSubtract));
        key = periodDate.toIso8601String();
        label =
            'Week of ${periodDate.day}/${periodDate.month}/${periodDate.year}';
      } else {
        periodDate = DateTime(invoice.date.year, invoice.date.month, 1);
        key = periodDate.toIso8601String();
        label = '${periodDate.month}/${periodDate.year}';
      }

      if (!periodMap.containsKey(key)) {
        periodMap[key] = RevenueByPeriod(
          date: periodDate,
          label: label,
          revenue: 0,
          orderCount: 0,
        );
      }

      final item = periodMap[key]!;
      periodMap[key] = RevenueByPeriod(
        date: item.date,
        label: item.label,
        revenue: item.revenue + invoice.total,
        orderCount: item.orderCount + 1,
      );
    }

    return periodMap.values.toList()..sort((a, b) => a.date.compareTo(b.date));
  }

  List<RevenueByClient> _calculateTopClients(List<QuoteModel> invoices) {
    Map<String, RevenueByClient> clientMap = {};

    for (var invoice in invoices) {
      final clientId = invoice.custCode;
      if (!clientMap.containsKey(clientId)) {
        clientMap[clientId] = RevenueByClient(
          clientId: clientId,
          clientName: invoice.clientName,
          revenue: 0,
          orderCount: 0,
        );
      }

      final item = clientMap[clientId]!;
      clientMap[clientId] = RevenueByClient(
        clientId: item.clientId,
        clientName: item.clientName,
        revenue: item.revenue + invoice.total,
        orderCount: item.orderCount + 1,
      );
    }

    return clientMap.values.toList()
      ..sort((a, b) => b.revenue.compareTo(a.revenue))
      ..take(10).toList();
  }

  Future<List<RevenueByProduct>> _calculateTopProducts(
    List<QuoteModel> invoices,
  ) async {
    Map<String, RevenueByProduct> productMap = {};

    for (var invoice in invoices) {
      // Calculate invoice subtotal (sum of item totals with profit margin)
      final invoiceSubtotal = invoice.items.fold<double>(
        0.0,
        (sum, item) => sum + item.total,
      );

      // Invoice total includes VAT: (subtotal - discount) + VAT
      // This matches QuoteModel's calculation
      final invoiceTotal = invoice.total;

      for (var item in invoice.items) {
        final productId = item.itemCode;

        // Calculate revenue proportionally from invoice total (includes VAT)
        // This ensures revenue matches the sales report
        double revenue = 0.0;
        if (invoiceSubtotal > 0) {
          // Calculate proportion of this item in the invoice
          final proportion = item.total / invoiceSubtotal;
          // Apply proportion to invoice total (which includes VAT)
          revenue = invoiceTotal * proportion;
        }

        if (!productMap.containsKey(productId)) {
          productMap[productId] = RevenueByProduct(
            productId: productId,
            productName: item.description,
            revenue: 0,
            quantitySold: 0,
          );
        }

        final product = productMap[productId]!;
        productMap[productId] = RevenueByProduct(
          productId: product.productId,
          productName: product.productName,
          revenue: product.revenue + revenue,
          quantitySold: product.quantitySold + item.quantity.toInt(),
        );
      }
    }

    return productMap.values.toList()
      ..sort((a, b) => b.revenue.compareTo(a.revenue))
      ..take(10).toList();
  }

  List<ClientStatItem> _calculateClientStats(
    List<QuoteModel> quotes, {
    required String sortBy,
  }) {
    Map<String, ClientStatItem> clientMap = {};

    for (var quote in quotes) {
      final clientId = quote.custCode;
      if (!clientMap.containsKey(clientId)) {
        clientMap[clientId] = ClientStatItem(
          clientId: clientId,
          clientName: quote.clientName,
          totalRevenue: 0,
          quoteCount: 0,
          lastQuoteDate: quote.date,
        );
      }

      final item = clientMap[clientId]!;
      final isInvoice = quote.documentType.toLowerCase() == 'invoice';
      clientMap[clientId] = ClientStatItem(
        clientId: item.clientId,
        clientName: item.clientName,
        // Only add revenue from invoices, not quotes
        totalRevenue: item.totalRevenue + (isInvoice ? quote.total : 0),
        quoteCount: item.quoteCount + 1,
        lastQuoteDate: quote.date.isAfter(item.lastQuoteDate ?? DateTime(1900))
            ? quote.date
            : item.lastQuoteDate,
      );
    }

    var list = clientMap.values.toList();
    if (sortBy == 'revenue') {
      list.sort((a, b) => b.totalRevenue.compareTo(a.totalRevenue));
    } else {
      list.sort((a, b) => b.quoteCount.compareTo(a.quoteCount));
    }

    return list;
  }

  // Helper to convert database map to QuoteModel - simplified version for reporting
  QuoteModel _quoteFromDb(Map<String, dynamic> data) {
    // Parse items from the embedded items JSONB array
    final List<dynamic> itemsData = data['items'] is List
        ? (data['items'] as List)
        : <dynamic>[];
    final items = itemsData.map<QuoteItemModel>((itemData) {
      return QuoteItemModel(
        id: itemData['id']?.toString() ?? '',
        itemCode: itemData['item_code']?.toString() ?? '',
        description: itemData['description']?.toString() ?? '',
        quantity: ModelAdapter.parseQuantity(itemData['quantity']),
        unitPrice: (itemData['unit_price'] as num?)?.toDouble() ?? 0.0,
        profitMarginPercentage:
            (itemData['profit_margin_percentage'] as num?)?.toDouble() ?? 0.0,
      );
    }).toList();

    // Parse date - handle both string and DateTime
    DateTime quoteDate;
    if (data['date'] is DateTime) {
      quoteDate = data['date'] as DateTime;
    } else if (data['date'] is String) {
      quoteDate = DateTime.parse(data['date'] as String);
    } else {
      quoteDate = DateTime.now();
    }

    // QuoteModel automatically calculates subTotal, vat, and total from items
    return QuoteModel(
      id: data['id']?.toString() ?? '',
      docNumber: data['doc_number']?.toString() ?? '',
      custCode: data['cust_code']?.toString() ?? '',
      date: quoteDate,
      clientName: data['client_name']?.toString() ?? '',
      clientAddress: data['client_address']?.toString() ?? '',
      deliveryAddress: data['delivery_address']?.toString() ?? '',
      createdByUserName: data['created_by_user_name']?.toString() ?? '',
      createdByUserId: data['created_by_user_id']?.toString(),
      items: items,
      discount: (data['discount'] as num?)?.toDouble() ?? 0.0,
      remarks: data['remarks']?.toString() ?? '',
      documentType: data['document_type']?.toString() ?? 'quote',
      status: data['status']?.toString() ?? 'pending',
      // Quote approval workflow fields
      approvedByUserId: data['approved_by_user_id']?.toString(),
      rejectedByUserId: data['rejected_by_user_id']?.toString(),
      rejectionReason: data['rejection_reason']?.toString(),
      approvedAt: data['approved_at'] != null
          ? DateTime.parse(data['approved_at'].toString())
          : null,
      rejectedAt: data['rejected_at'] != null
          ? DateTime.parse(data['rejected_at'].toString())
          : null,
      resubmittedAt: data['resubmitted_at'] != null
          ? DateTime.parse(data['resubmitted_at'].toString())
          : null,
      resubmissionCount: (data['resubmission_count'] as int?) ?? 0,
      clientVatNumber: data['client_vat_number']?.toString() ?? '',
      clientLocation: data['client_location']?.toString() ?? '',
      clientContactFirstName:
          data['client_contact_first_name']?.toString() ?? '',
      clientContactLastName: data['client_contact_last_name']?.toString() ?? '',
      clientContactPhone: data['client_contact_phone']?.toString() ?? '',
      clientContactEmail: data['client_contact_email']?.toString() ?? '',
      surveyorName: data['surveyor_name']?.toString() ?? '',
      surveyorPhone: data['surveyor_phone']?.toString() ?? '',
      surveyorEmail: data['surveyor_email']?.toString() ?? '',
      preparerName: data['preparer_name']?.toString() ?? '',
      preparerPhone: data['preparer_phone']?.toString() ?? '',
      preparerEmail: data['preparer_email']?.toString() ?? '',
    );
  }

  /// Generate item performance report
  Future<ItemPerformanceReportModel> generateItemPerformanceReport({
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    return await ErrorHandler.handleAsync(() async {
      await _initializeProvider();
      _logger.i(
        'Generating item performance report from $startDate to $endDate',
      );

      // Get all quotes with items in date range
      final response = await _storageProvider.rpc('get_quotes_with_items', {
        'p_start_date': startDate.toIso8601String(),
        'p_end_date': endDate.toIso8601String(),
      });

      List<dynamic> quotesData;
      if (response is List) {
        quotesData = response;
      } else if (response is Map && response.containsKey('data')) {
        quotesData = response['data'] is List
            ? (response['data'] as List)
            : <dynamic>[];
      } else {
        quotesData = [];
      }

      // Aggregate item performance from all quotes and invoices
      // Revenue should only be calculated from invoices, but show all items
      // IMPORTANT: Revenue must match sales report - use invoice total proportionally
      final Map<String, ItemPerformanceItem> itemMap = {};

      for (var quoteData in quotesData) {
        final documentType = quoteData['document_type']?.toString() ?? 'quote';
        final isInvoice = documentType.toLowerCase() == 'invoice';

        // Items are in JSONB array from the database function
        final List<dynamic> items = quoteData['items'] is List
            ? (quoteData['items'] as List)
            : <dynamic>[];

        // For invoices, calculate the total using the same method as QuoteModel
        // The database function's total_amount is (subtotal - discount) without VAT
        // We need to add VAT to match QuoteModel's calculation: (subtotal - discount) + VAT
        double invoiceTotal = 0.0;
        double invoiceSubtotal = 0.0;
        double discount = (quoteData['discount'] as num?)?.toDouble() ?? 0.0;

        if (isInvoice && items.isNotEmpty) {
          // Calculate subtotal from items (same as QuoteModel)
          // Each item total = unit_price * quantity * (1 + profit_margin_percentage / 100)
          invoiceSubtotal = items.fold<double>(0.0, (double sum, dynamic item) {
            final itemMap = item as Map<String, dynamic>;
            final qty = (itemMap['quantity'] as num?)?.toInt() ?? 0;
            final price = (itemMap['unit_price'] as num?)?.toDouble() ?? 0.0;
            final profitMargin =
                (itemMap['profit_margin_percentage'] as num?)?.toDouble() ??
                0.0;
            final itemTotal = price * qty * (1 + (profitMargin / 100));
            return sum + itemTotal;
          });

          // Calculate total with VAT (same as QuoteModel: (subtotal - discount) + VAT)
          // VAT = (subtotal - discount) * 0.15
          final vat = (invoiceSubtotal - discount) * 0.15;
          invoiceTotal = (invoiceSubtotal - discount) + vat;
        }

        for (var itemData in items) {
          final itemDataMap = itemData as Map<String, dynamic>;
          // Use item_code as the key since it's unique per item
          final itemCode =
              itemDataMap['item_code']?.toString() ??
              itemDataMap['id']?.toString() ??
              '';
          final itemName = itemDataMap['description']?.toString() ?? 'Unknown';
          final category = itemDataMap['category']?.toString();
          final quantity = (itemDataMap['quantity'] as num?)?.toInt() ?? 0;
          final unitPrice =
              (itemDataMap['unit_price'] as num?)?.toDouble() ?? 0.0;
          final profitMargin =
              (itemDataMap['profit_margin_percentage'] as num?)?.toDouble() ??
              0.0;

          // Count quantity sold only from invoices (actual sales)
          final int quantitySold = isInvoice ? quantity : 0;

          // Calculate revenue proportionally from invoice total to match sales report
          double revenue = 0.0;
          if (isInvoice && invoiceSubtotal > 0 && invoiceTotal > 0) {
            // Calculate item's subtotal (with profit margin)
            final itemSubtotal =
                unitPrice * quantity * (1 + (profitMargin / 100));
            // Calculate proportion of this item in the invoice
            final proportion = itemSubtotal / invoiceSubtotal;
            // Apply proportion to invoice total (which includes VAT)
            revenue = invoiceTotal * proportion;
          }

          if (itemCode.isEmpty) continue; // Skip items without codes

          if (itemMap.containsKey(itemCode)) {
            final existing = itemMap[itemCode]!;
            final int newQuantitySold = existing.quantitySold + quantitySold;
            final double newRevenue = existing.revenue + revenue;
            itemMap[itemCode] = ItemPerformanceItem(
              itemId: itemCode,
              itemName: itemName,
              itemCode: itemCode,
              description: itemName,
              category: category,
              quantitySold: newQuantitySold,
              revenue: newRevenue,
              averagePrice: newQuantitySold > 0
                  ? newRevenue / newQuantitySold
                  : 0.0,
              quoteCount: existing.quoteCount + 1,
            );
          } else {
            itemMap[itemCode] = ItemPerformanceItem(
              itemId: itemCode,
              itemName: itemName,
              itemCode: itemCode,
              description: itemName,
              category: category,
              quantitySold: quantitySold,
              revenue: revenue,
              averagePrice: quantitySold > 0
                  ? revenue / quantitySold
                  : unitPrice,
              quoteCount: 1,
            );
          }
        }
      }

      final items = itemMap.values.toList()
        ..sort((a, b) => b.revenue.compareTo(a.revenue));

      final totalItemsSold = items.fold<int>(
        0,
        (sum, item) => sum + item.quantitySold,
      );
      final totalRevenue = items.fold<double>(
        0,
        (sum, item) => sum + item.revenue,
      );
      final topItem = items.isNotEmpty ? items.first : null;

      return ItemPerformanceReportModel(
        startDate: startDate,
        endDate: endDate,
        items: items,
        totalItemsSold: totalItemsSold,
        totalRevenue: totalRevenue,
        topItem: topItem,
      );
    }, context: 'Failed to generate item performance report');
  }

  /// Generate inventory report
  Future<InventoryReportModel> generateInventoryReport() async {
    return await ErrorHandler.handleAsync(() async {
      await _initializeProvider();
      _logger.i('Generating inventory report');

      // Get all items from database
      // Note: The items table doesn't have quantity - quantity is in quote_items
      // For inventory report, we'll show items with their unit prices
      // and calculate stock from quote_items if needed
      final response = await _storageProvider.select('items');

      final itemsData = response as List? ?? [];

      final items = <InventoryItem>[];
      int lowStockCount = 0;
      int outOfStockCount = 0;
      double totalValue = 0.0;

      for (var itemData in itemsData) {
        // Items table doesn't have quantity - this is a catalog table
        // For inventory purposes, we'll show items as available (quantity = 1)
        // In a real system, you'd have a separate inventory/stock table
        final quantity = 1; // Default to 1 for catalog items
        final price = (itemData['unit_price'] as num?)?.toDouble() ?? 0.0;
        final value = quantity * price;

        // For now, all items are considered in stock since we don't track actual inventory
        // In a production system, you'd query actual stock levels
        String status = 'in_stock';
        final lowStockThreshold = 10; // Default threshold

        items.add(
          InventoryItem(
            itemId: itemData['id']?.toString() ?? '',
            itemName: itemData['description']?.toString() ?? 'Unknown',
            itemCode: itemData['supplier_code']?.toString(),
            description: itemData['description']?.toString(),
            category: itemData['category_name']?.toString(),
            quantity: quantity,
            unitPrice: price,
            totalValue: value,
            status: status,
            lowStockThreshold: lowStockThreshold,
          ),
        );

        totalValue += value;
      }

      return InventoryReportModel(
        generatedAt: DateTime.now(),
        items: items,
        totalItems: items.length,
        lowStockItems: lowStockCount,
        outOfStockItems: outOfStockCount,
        totalInventoryValue: totalValue,
      );
    }, context: 'Failed to generate inventory report');
  }

  /// Generate user activity report
  Future<UserActivityReportModel> generateUserActivityReport({
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    return await ErrorHandler.handleAsync(() async {
      await _initializeProvider();
      _logger.i('Generating user activity report from $startDate to $endDate');

      // Get all quotes in date range
      final response = await _storageProvider.rpc('get_quotes_with_items', {
        'p_start_date': startDate.toIso8601String(),
        'p_end_date': endDate.toIso8601String(),
      });

      List<dynamic> quotesData;
      if (response is List) {
        quotesData = response;
      } else if (response is Map && response.containsKey('data')) {
        quotesData = response['data'] is List
            ? (response['data'] as List)
            : <dynamic>[];
      } else {
        quotesData = [];
      }

      // Aggregate by user
      // Convert to QuoteModel to get correct totals with VAT
      final quotes = quotesData
          .map((data) => _quoteFromDb(data as Map<String, dynamic>))
          .toList();
      final Map<String, UserActivityItem> userMap = {};

      for (var quote in quotes) {
        final userId = quote.createdByUserId ?? '';
        final userName = quote.createdByUserName;
        final date = quote.date;

        // Check if converted (invoice) - use document_type
        final isConverted = quote.documentType.toLowerCase() == 'invoice';

        // Revenue should only be calculated from invoices, not quotes
        final revenue = isConverted ? quote.total : 0.0;

        if (userMap.containsKey(userId)) {
          final existing = userMap[userId]!;
          final newQuotesCreated = existing.quotesCreated + 1;
          final newQuotesConverted =
              existing.quotesConverted + (isConverted ? 1 : 0);
          final newRevenue = existing.totalRevenue + revenue;

          userMap[userId] = UserActivityItem(
            userId: userId,
            userName: userName,
            quotesCreated: newQuotesCreated,
            quotesConverted: newQuotesConverted,
            conversionRate: newQuotesCreated > 0
                ? (newQuotesConverted / newQuotesCreated) * 100
                : 0.0,
            totalRevenue: newRevenue,
            averageQuoteValue: newQuotesCreated > 0
                ? newRevenue / newQuotesCreated
                : 0.0,
            lastActivityDate:
                date.isAfter(existing.lastActivityDate ?? DateTime(1900))
                ? date
                : existing.lastActivityDate,
          );
        } else {
          userMap[userId] = UserActivityItem(
            userId: userId,
            userName: userName,
            quotesCreated: 1,
            quotesConverted: isConverted ? 1 : 0,
            conversionRate: isConverted ? 100.0 : 0.0,
            totalRevenue: revenue,
            averageQuoteValue: revenue,
            lastActivityDate: date,
          );
        }
      }

      final users = userMap.values.toList()
        ..sort((a, b) => b.totalRevenue.compareTo(a.totalRevenue));

      final totalQuotesCreated = users.fold<int>(
        0,
        (sum, user) => sum + user.quotesCreated,
      );
      final totalRevenue = users.fold<double>(
        0.0,
        (sum, user) => sum + user.totalRevenue,
      );

      return UserActivityReportModel(
        startDate: startDate,
        endDate: endDate,
        users: users,
        totalQuotesCreated: totalQuotesCreated,
        totalRevenue: totalRevenue,
      );
    }, context: 'Failed to generate user activity report');
  }

  /// Generate user performance report
  Future<UserPerformanceReportModel> generateUserPerformanceReport({
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    return await ErrorHandler.handleAsync(() async {
      await _initializeProvider();
      _logger.i(
        'Generating user performance report from $startDate to $endDate',
      );

      // Get all quotes in the date range
      final response = await _storageProvider.rpc('get_quotes_with_items', {
        'p_start_date': startDate.toIso8601String(),
        'p_end_date': endDate.toIso8601String(),
      });

      List<dynamic> quotesData;
      if (response is List) {
        quotesData = response;
      } else if (response is Map && response.containsKey('data')) {
        quotesData = response['data'] is List
            ? (response['data'] as List)
            : <dynamic>[];
      } else {
        quotesData = [];
      }

      final quotes = quotesData
          .map((data) => _quoteFromDb(data as Map<String, dynamic>))
          .toList();

      // Group by user
      final Map<String, Map<String, dynamic>> userStats = {};
      double totalRevenue = 0;
      // Count only invoices for total
      final invoices = quotes
          .where((q) => q.documentType.toLowerCase() == 'invoice')
          .toList();
      int totalInvoices = invoices.length;

      for (var quote in quotes) {
        final userId = quote.createdByUserId ?? 'unknown';
        final userName = quote.createdByUserName;

        if (!userStats.containsKey(userId)) {
          userStats[userId] = {
            'userId': userId,
            'userName': userName,
            'quotesCreated': 0,
            'quotesConverted': 0,
            'totalRevenue': 0.0,
          };
        }

        userStats[userId]!['quotesCreated'] =
            (userStats[userId]!['quotesCreated'] as int) + 1;

        final isInvoice = quote.documentType.toLowerCase() == 'invoice';
        if (isInvoice) {
          userStats[userId]!['quotesConverted'] =
              (userStats[userId]!['quotesConverted'] as int) + 1;
        }

        // Revenue should only be calculated from invoices, not quotes
        final revenue = isInvoice ? quote.total : 0.0;
        userStats[userId]!['totalRevenue'] =
            (userStats[userId]!['totalRevenue'] as double) + revenue;
        totalRevenue += revenue;
      }

      // Calculate performance metrics and rank users
      final List<UserPerformanceItem> users = [];
      for (var stats in userStats.values) {
        final quotesCreated = stats['quotesCreated'] as int;
        final quotesConverted = stats['quotesConverted'] as int;
        final revenue = stats['totalRevenue'] as double;

        users.add(
          UserPerformanceItem(
            userId: (stats['userId'] as String?) ?? '',
            userName: (stats['userName'] as String?) ?? '',
            quotesCreated: quotesCreated,
            quotesConverted: quotesConverted,
            totalRevenue: revenue,
            averageQuoteValue: quotesCreated > 0 ? revenue / quotesCreated : 0,
            conversionRate: quotesCreated > 0
                ? (quotesConverted / quotesCreated * 100)
                : 0,
            rank: 0, // Will be set after sorting
          ),
        );
      }

      // Sort by total revenue (descending) and assign ranks
      users.sort((a, b) => b.totalRevenue.compareTo(a.totalRevenue));
      for (int i = 0; i < users.length; i++) {
        users[i] = UserPerformanceItem(
          userId: users[i].userId,
          userName: users[i].userName,
          quotesCreated: users[i].quotesCreated,
          quotesConverted: users[i].quotesConverted,
          totalRevenue: users[i].totalRevenue,
          averageQuoteValue: users[i].averageQuoteValue,
          conversionRate: users[i].conversionRate,
          rank: i + 1,
        );
      }

      return UserPerformanceReportModel(
        startDate: startDate,
        endDate: endDate,
        users: users,
        totalUsers: users.length,
        totalRevenue: totalRevenue,
        totalInvoices: totalInvoices,
      );
    }, context: 'Failed to generate user performance report');
  }
}

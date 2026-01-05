import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:intl/intl.dart';
import '../models/report_models.dart';
import '../utils/logger.dart';

/// Service for exporting reports to PDF format
class PdfExportService {
  static final Logger _logger = Logger.getLogger('PdfExportService');

  /// Export sales report to PDF
  static Future<void> exportSalesReportToPdf(SalesReportModel report) async {
    try {
      _logger.i('Exporting sales report to PDF');

      final pdf = pw.Document();

      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(32),
          build: (context) => [
            _buildHeader('Sales Report'),
            _buildDateRange(report.startDate, report.endDate),
            pw.SizedBox(height: 20),

            // Summary section
            _buildSummarySection([
              {
                'label': 'Total Revenue',
                'value': 'R ${report.totalRevenue.toStringAsFixed(2)}',
              },
              {'label': 'Total Quotes', 'value': '${report.totalQuotes}'},
              {'label': 'Total Invoices', 'value': '${report.totalInvoices}'},
              {'label': 'Group By', 'value': report.groupBy},
            ]),
            pw.SizedBox(height: 20),

            // Data table
            _buildSalesDataTable(report.items),
          ],
          footer: (context) => _buildFooter(context),
        ),
      );

      await _savePdf(
        pdf,
        'Sales_Report_${DateFormat('yyyy-MM-dd').format(DateTime.now())}.pdf',
      );
      _logger.i('Sales report PDF exported successfully');
    } catch (e) {
      _logger.e('Error exporting sales report to PDF: $e');
      rethrow;
    }
  }

  /// Export quote conversion report to PDF
  static Future<void> exportConversionReportToPdf(
    QuoteConversionReportModel report,
  ) async {
    try {
      _logger.i('Exporting conversion report to PDF');

      final pdf = pw.Document();

      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(32),
          build: (context) => [
            _buildHeader('Quote Conversion Report'),
            _buildDateRange(report.startDate, report.endDate),
            pw.SizedBox(height: 20),

            // Summary section
            _buildSummarySection([
              {'label': 'Total Quotes', 'value': '${report.totalQuotes}'},
              {'label': 'Converted', 'value': '${report.convertedQuotes}'},
              {'label': 'Pending', 'value': '${report.pendingQuotes}'},
              {'label': 'Rejected', 'value': '${report.rejectedQuotes}'},
              {
                'label': 'Conversion Rate',
                'value': '${report.conversionRate.toStringAsFixed(1)}%',
              },
              {
                'label': 'Avg Quote Value',
                'value': 'R ${report.averageQuoteValue.toStringAsFixed(2)}',
              },
            ]),
            pw.SizedBox(height: 20),

            // Conversion by user table
            if (report.conversionByUser.isNotEmpty)
              _buildConversionByUserTable(report.conversionByUser),
          ],
          footer: (context) => _buildFooter(context),
        ),
      );

      await _savePdf(
        pdf,
        'Conversion_Report_${DateFormat('yyyy-MM-dd').format(DateTime.now())}.pdf',
      );
      _logger.i('Conversion report PDF exported successfully');
    } catch (e) {
      _logger.e('Error exporting conversion report to PDF: $e');
      rethrow;
    }
  }

  /// Export revenue report to PDF
  static Future<void> exportRevenueReportToPdf(
    RevenueReportModel report,
  ) async {
    try {
      _logger.i('Exporting revenue report to PDF');

      final pdf = pw.Document();

      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(32),
          build: (context) => [
            _buildHeader('Revenue Report'),
            _buildDateRange(report.startDate, report.endDate),
            pw.SizedBox(height: 20),

            // Summary section
            _buildSummarySection([
              {
                'label': 'Total Revenue',
                'value': 'R ${report.totalRevenue.toStringAsFixed(2)}',
              },
              {
                'label': 'Average Order Value',
                'value': 'R ${report.averageOrderValue.toStringAsFixed(2)}',
              },
              {'label': 'Total Orders', 'value': '${report.totalOrders}'},
            ]),
            pw.SizedBox(height: 20),

            // Revenue data table
            _buildRevenueByPeriodTable(report.revenueByPeriod),
          ],
          footer: (context) => _buildFooter(context),
        ),
      );

      await _savePdf(
        pdf,
        'Revenue_Report_${DateFormat('yyyy-MM-dd').format(DateTime.now())}.pdf',
      );
      _logger.i('Revenue report PDF exported successfully');
    } catch (e) {
      _logger.e('Error exporting revenue report to PDF: $e');
      rethrow;
    }
  }

  /// Export client statistics to PDF
  static Future<void> exportClientStatsToPdf(
    ClientStatisticsModel stats,
  ) async {
    try {
      _logger.i('Exporting client statistics to PDF');

      final pdf = pw.Document();

      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(32),
          build: (context) => [
            _buildHeader('Client Statistics'),
            pw.SizedBox(height: 20),

            // Summary section
            _buildSummarySection([
              {'label': 'Total Clients', 'value': '${stats.totalClients}'},
              {'label': 'Active Clients', 'value': '${stats.activeClients}'},
              {'label': 'New Clients', 'value': '${stats.newClients}'},
            ]),
            pw.SizedBox(height: 20),

            // Top clients table
            if (stats.topClients.isNotEmpty)
              _buildClientStatsTable(stats.topClients),
          ],
          footer: (context) => _buildFooter(context),
        ),
      );

      await _savePdf(
        pdf,
        'Client_Statistics_${DateFormat('yyyy-MM-dd').format(DateTime.now())}.pdf',
      );
      _logger.i('Client statistics PDF exported successfully');
    } catch (e) {
      _logger.e('Error exporting client statistics to PDF: $e');
      rethrow;
    }
  }

  /// Export item performance report to PDF
  static Future<void> exportItemPerformanceToPdf(
    ItemPerformanceReportModel report,
  ) async {
    try {
      _logger.i('Exporting item performance report to PDF');

      final pdf = pw.Document();

      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(32),
          build: (context) {
            final totalRevenue = report.items.fold<double>(
              0,
              (sum, item) => sum + item.totalRevenue,
            );
            return [
              _buildHeader('Item Performance Report'),
              _buildDateRange(report.startDate, report.endDate),
              pw.SizedBox(height: 20),

              // Summary section
              _buildSummarySection([
                {'label': 'Total Items', 'value': '${report.items.length}'},
                {
                  'label': 'Total Revenue',
                  'value': 'R ${totalRevenue.toStringAsFixed(2)}',
                },
              ]),
              pw.SizedBox(height: 20),

              // Items table
              _buildItemPerformanceTable(report.items),
            ];
          },
          footer: (context) => _buildFooter(context),
        ),
      );

      await _savePdf(
        pdf,
        'Item_Performance_${DateFormat('yyyy-MM-dd').format(DateTime.now())}.pdf',
      );
      _logger.i('Item performance report PDF exported successfully');
    } catch (e) {
      _logger.e('Error exporting item performance report to PDF: $e');
      rethrow;
    }
  }

  /// Export inventory report to PDF
  static Future<void> exportInventoryToPdf(InventoryReportModel report) async {
    try {
      _logger.i('Exporting inventory report to PDF');

      final pdf = pw.Document();

      final lowStockItems = report.items
          .where(
            (item) =>
                item.quantity <= (item.lowStockThreshold ?? 0) &&
                item.quantity > 0,
          )
          .length;
      final outOfStockItems = report.items
          .where((item) => item.quantity == 0)
          .length;

      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(32),
          build: (context) => [
            _buildHeader('Inventory Report'),
            pw.Text(
              'Generated: ${DateFormat('MMM dd, yyyy HH:mm').format(report.generatedAt)}',
            ),
            pw.SizedBox(height: 20),

            // Summary section
            _buildSummarySection([
              {'label': 'Total Items', 'value': '${report.totalItems}'},
              {'label': 'Low Stock Items', 'value': '$lowStockItems'},
              {'label': 'Out of Stock Items', 'value': '$outOfStockItems'},
            ]),
            pw.SizedBox(height: 20),

            // Inventory table
            _buildInventoryTable(report.items),
          ],
          footer: (context) => _buildFooter(context),
        ),
      );

      await _savePdf(
        pdf,
        'Inventory_Report_${DateFormat('yyyy-MM-dd').format(DateTime.now())}.pdf',
      );
      _logger.i('Inventory report PDF exported successfully');
    } catch (e) {
      _logger.e('Error exporting inventory report to PDF: $e');
      rethrow;
    }
  }

  /// Export user activity report to PDF
  static Future<void> exportUserActivityToPdf(
    UserActivityReportModel report,
  ) async {
    try {
      _logger.i('Exporting user activity report to PDF');

      final pdf = pw.Document();

      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(32),
          build: (context) => [
            _buildHeader('User Activity Report'),
            _buildDateRange(report.startDate, report.endDate),
            pw.SizedBox(height: 20),

            // Summary section
            _buildSummarySection([
              {'label': 'Active Users', 'value': '${report.users.length}'},
              {
                'label': 'Total Quotes Created',
                'value': '${report.totalQuotesCreated}',
              },
              {
                'label': 'Total Revenue',
                'value': 'R ${report.totalRevenue.toStringAsFixed(2)}',
              },
            ]),
            pw.SizedBox(height: 20),

            // User activity table
            _buildUserActivityTable(report.users),
          ],
          footer: (context) => _buildFooter(context),
        ),
      );

      await _savePdf(
        pdf,
        'User_Activity_${DateFormat('yyyy-MM-dd').format(DateTime.now())}.pdf',
      );
      _logger.i('User activity report PDF exported successfully');
    } catch (e) {
      _logger.e('Error exporting user activity report to PDF: $e');
      rethrow;
    }
  }

  /// Export user performance report to PDF
  static Future<void> exportUserPerformanceToPdf(
    UserPerformanceReportModel report,
  ) async {
    try {
      _logger.i('Exporting user performance report to PDF');

      final pdf = pw.Document();

      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(32),
          build: (context) => [
            _buildHeader('User Performance Report'),
            _buildDateRange(report.startDate, report.endDate),
            pw.SizedBox(height: 20),

            // Summary section
            _buildSummarySection([
              {'label': 'Total Users', 'value': '${report.totalUsers}'},
              {
                'label': 'Total Revenue',
                'value': 'R ${report.totalRevenue.toStringAsFixed(2)}',
              },
              {'label': 'Total Invoices', 'value': '${report.totalInvoices}'},
            ]),
            pw.SizedBox(height: 20),

            // Performance leaderboard
            _buildUserPerformanceTable(report.users),
          ],
          footer: (context) => _buildFooter(context),
        ),
      );

      await _savePdf(
        pdf,
        'User_Performance_${DateFormat('yyyy-MM-dd').format(DateTime.now())}.pdf',
      );
      _logger.i('User performance report PDF exported successfully');
    } catch (e) {
      _logger.e('Error exporting user performance report to PDF: $e');
      rethrow;
    }
  }

  // ==================== HELPER METHODS ====================

  /// Build PDF header
  static pw.Widget _buildHeader(String title) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          title,
          style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold),
        ),
        pw.SizedBox(height: 4),
        pw.Divider(thickness: 2),
      ],
    );
  }

  /// Build date range display
  static pw.Widget _buildDateRange(DateTime startDate, DateTime endDate) {
    return pw.Text(
      'Period: ${DateFormat('MMM dd, yyyy').format(startDate)} - ${DateFormat('MMM dd, yyyy').format(endDate)}',
      style: const pw.TextStyle(fontSize: 12, color: PdfColors.grey700),
    );
  }

  /// Build summary section
  static pw.Widget _buildSummarySection(List<Map<String, String>> items) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(16),
      decoration: pw.BoxDecoration(
        color: PdfColors.grey200,
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(8)),
      ),
      child: pw.Wrap(
        spacing: 20,
        runSpacing: 10,
        children: items.map((item) {
          return pw.Container(
            width: 150,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  item['label']!,
                  style: const pw.TextStyle(
                    fontSize: 10,
                    color: PdfColors.grey700,
                  ),
                ),
                pw.SizedBox(height: 4),
                pw.Text(
                  item['value']!,
                  style: pw.TextStyle(
                    fontSize: 14,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  /// Build sales data table
  static pw.Widget _buildSalesDataTable(List<SalesReportItem> items) {
    return pw.TableHelper.fromTextArray(
      headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10),
      cellStyle: const pw.TextStyle(fontSize: 9),
      headerDecoration: const pw.BoxDecoration(color: PdfColors.grey300),
      cellHeight: 25,
      cellAlignments: {
        0: pw.Alignment.centerLeft,
        1: pw.Alignment.centerRight,
        2: pw.Alignment.centerRight,
        3: pw.Alignment.centerRight,
      },
      headers: ['Label', 'Revenue', 'Quotes', 'Invoices'],
      data: items
          .map(
            (item) => [
              item.label,
              'R ${item.revenue.toStringAsFixed(2)}',
              '${item.quoteCount}',
              '${item.invoiceCount}',
            ],
          )
          .toList(),
    );
  }

  /// Build conversion by user table
  static pw.Widget _buildConversionByUserTable(List<ConversionByUser> users) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          'Conversion by User',
          style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
        ),
        pw.SizedBox(height: 10),
        pw.TableHelper.fromTextArray(
          headerStyle: pw.TextStyle(
            fontWeight: pw.FontWeight.bold,
            fontSize: 10,
          ),
          cellStyle: const pw.TextStyle(fontSize: 9),
          headerDecoration: const pw.BoxDecoration(color: PdfColors.grey300),
          cellHeight: 25,
          headers: ['User', 'Quotes', 'Converted', 'Rate'],
          data: users
              .map(
                (user) => [
                  user.userName,
                  '${user.totalQuotes}',
                  '${user.convertedQuotes}',
                  '${user.conversionRate.toStringAsFixed(1)}%',
                ],
              )
              .toList(),
        ),
      ],
    );
  }

  /// Build revenue by period table
  static pw.Widget _buildRevenueByPeriodTable(List<RevenueByPeriod> data) {
    return pw.TableHelper.fromTextArray(
      headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10),
      cellStyle: const pw.TextStyle(fontSize: 9),
      headerDecoration: const pw.BoxDecoration(color: PdfColors.grey300),
      cellHeight: 25,
      headers: ['Period', 'Revenue'],
      data: data
          .map(
            (period) => [
              period.label,
              'R ${period.revenue.toStringAsFixed(2)}',
            ],
          )
          .toList(),
    );
  }

  /// Build client stats table (for client statistics reports)
  static pw.Widget _buildClientStatsTable(List<ClientStatItem> clients) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          'Top Clients',
          style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
        ),
        pw.SizedBox(height: 10),
        pw.TableHelper.fromTextArray(
          headerStyle: pw.TextStyle(
            fontWeight: pw.FontWeight.bold,
            fontSize: 10,
          ),
          cellStyle: const pw.TextStyle(fontSize: 9),
          headerDecoration: const pw.BoxDecoration(color: PdfColors.grey300),
          cellHeight: 25,
          headers: ['Client', 'Quotes', 'Revenue'],
          data: clients
              .map(
                (client) => [
                  client.clientName,
                  '${client.quoteCount}',
                  'R ${client.totalRevenue.toStringAsFixed(2)}',
                ],
              )
              .toList(),
        ),
      ],
    );
  }

  /// Build item performance table
  static pw.Widget _buildItemPerformanceTable(List<ItemPerformanceItem> items) {
    return pw.TableHelper.fromTextArray(
      headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10),
      cellStyle: const pw.TextStyle(fontSize: 9),
      headerDecoration: const pw.BoxDecoration(color: PdfColors.grey300),
      cellHeight: 25,
      headers: ['Item Code', 'Description', 'Qty Sold', 'Revenue', 'Avg Price'],
      data: items
          .take(50)
          .map(
            (item) => [
              item.itemCode,
              (item.description?.length ?? 0) > 30
                  ? '${item.description?.substring(0, 30)}...'
                  : (item.description ?? ''),
              '${item.quantitySold}',
              'R ${item.totalRevenue.toStringAsFixed(2)}',
              'R ${item.averagePrice.toStringAsFixed(2)}',
            ],
          )
          .toList(),
    );
  }

  /// Build inventory table
  static pw.Widget _buildInventoryTable(List<InventoryItem> items) {
    return pw.TableHelper.fromTextArray(
      headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10),
      cellStyle: const pw.TextStyle(fontSize: 9),
      headerDecoration: const pw.BoxDecoration(color: PdfColors.grey300),
      cellHeight: 25,
      headers: ['Item Code', 'Description', 'Quantity', 'Threshold', 'Status'],
      data: items.take(50).map((item) {
        String status = 'In Stock';
        if (item.quantity == 0) {
          status = 'Out of Stock';
        } else if (item.quantity <= (item.lowStockThreshold ?? 0)) {
          status = 'Low Stock';
        }

        return [
          item.itemCode,
          (item.description?.length ?? 0) > 30
              ? '${item.description?.substring(0, 30)}...'
              : (item.description ?? ''),
          '${item.quantity}',
          '${item.lowStockThreshold}',
          status,
        ];
      }).toList(),
    );
  }

  /// Build user activity table
  static pw.Widget _buildUserActivityTable(List<UserActivityItem> users) {
    return pw.TableHelper.fromTextArray(
      headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10),
      cellStyle: const pw.TextStyle(fontSize: 9),
      headerDecoration: const pw.BoxDecoration(color: PdfColors.grey300),
      cellHeight: 25,
      headers: ['User', 'Quotes', 'Conv. Rate', 'Revenue', 'Last Activity'],
      data: users
          .map(
            (user) => [
              user.userName,
              '${user.quotesCreated}',
              '${user.conversionRate.toStringAsFixed(1)}%',
              'R ${user.totalRevenue.toStringAsFixed(2)}',
              user.lastActivityDate != null
                  ? DateFormat('MMM dd').format(user.lastActivityDate!)
                  : 'N/A',
            ],
          )
          .toList(),
    );
  }

  /// Build user performance table
  static pw.Widget _buildUserPerformanceTable(List<UserPerformanceItem> users) {
    return pw.TableHelper.fromTextArray(
      headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10),
      cellStyle: const pw.TextStyle(fontSize: 9),
      headerDecoration: const pw.BoxDecoration(color: PdfColors.grey300),
      cellHeight: 25,
      headers: [
        'Rank',
        'User',
        'Quotes',
        'Converted',
        'Conv. Rate',
        'Revenue',
        'Avg Value',
      ],
      data: users
          .map(
            (user) => [
              '#${user.rank}',
              user.userName,
              '${user.quotesCreated}',
              '${user.quotesConverted}',
              '${user.conversionRate.toStringAsFixed(1)}%',
              'R ${user.totalRevenue.toStringAsFixed(2)}',
              'R ${user.averageQuoteValue.toStringAsFixed(2)}',
            ],
          )
          .toList(),
    );
  }

  /// Build PDF footer
  static pw.Widget _buildFooter(pw.Context context) {
    return pw.Container(
      alignment: pw.Alignment.centerRight,
      margin: const pw.EdgeInsets.only(top: 10),
      child: pw.Text(
        'Page ${context.pageNumber} of ${context.pagesCount}',
        style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey600),
      ),
    );
  }

  /// Save and download PDF
  static Future<void> _savePdf(pw.Document pdf, String filename) async {
    final Uint8List bytes = await pdf.save();
    await Printing.sharePdf(bytes: bytes, filename: filename);
  }
}

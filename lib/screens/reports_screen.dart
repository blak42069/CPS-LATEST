import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:fl_chart/fl_chart.dart';
import '../services/reporting_service.dart';
import '../services/permission_service.dart';
import '../services/excel_service.dart';
import '../services/pdf_export_service.dart';
import '../models/report_models.dart';
import '../models/permission_model_v2.dart';
import '../utils/helpers.dart';
import '../utils/constants.dart';
import '../widgets/monthly_calendar.dart';
import '../widgets/custom_card.dart';
import '../widgets/cps_loading_screen.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final ReportingService _reportingService = ReportingService();

  // Date range
  DateTime _startDate = DateTime.now().subtract(const Duration(days: 30));
  DateTime _endDate = DateTime.now();

  // Sales report
  SalesReportModel? _salesReport;
  String _salesGroupBy = 'month'; // 'day', 'week', 'month', 'client', 'user'

  // Conversion report
  QuoteConversionReportModel? _conversionReport;

  // Revenue report
  RevenueReportModel? _revenueReport;
  String _revenuePeriod = 'month'; // 'day', 'week', 'month'

  // Client statistics
  ClientStatisticsModel? _clientStats;

  // Item performance report
  ItemPerformanceReportModel? _itemPerformanceReport;

  // Inventory report
  InventoryReportModel? _inventoryReport;

  // User activity report
  UserActivityReportModel? _userActivityReport;

  // User performance report
  UserPerformanceReportModel? _userPerformanceReport;

  bool _isLoading = false;
  bool _permissionsChecked = false;

  // Permission flags
  bool _canViewSales = false;
  bool _canViewRevenue = false;
  bool _canViewConversion = false;
  bool _canViewClient = false;
  bool _canViewItemPerformance = false;
  bool _canViewInventory = false;
  bool _canViewUserActivity = false;
  bool _canViewUserPerformance = false;
  bool _canExport = false;
  bool _canExportPdf = false;

  // Available tabs based on permissions
  List<_ReportTab> _availableTabs = [];

  @override
  void initState() {
    super.initState();
    _checkPermissionsAndInitialize();
  }

  Future<void> _checkPermissionsAndInitialize() async {
    await _checkPermissions();
    if (mounted && _availableTabs.isNotEmpty) {
      _tabController = TabController(
        length: _availableTabs.length,
        vsync: this,
      );
      _loadReports();
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _checkPermissions() async {
    final permissionService = PermissionService();

    final canViewSales = await permissionService.hasPermission(
      Permission.viewSalesReports,
    );
    final canViewRevenue = await permissionService.hasPermission(
      Permission.viewRevenueReports,
    );
    final canViewConversion = await permissionService.hasPermission(
      Permission.viewQuoteConversionReports,
    );
    final canViewClient = await permissionService.hasPermission(
      Permission.viewClientReports,
    );
    final canViewItemPerformance = await permissionService.hasPermission(
      Permission.viewItemPerformanceReports,
    );
    final canViewInventory = await permissionService.hasPermission(
      Permission.viewInventoryReports,
    );
    final canViewUserActivity = await permissionService.hasPermission(
      Permission.viewUserActivityReports,
    );
    final canViewUserPerformance = await permissionService.hasPermission(
      Permission.viewUserPerformanceReports,
    );
    final canExport = await permissionService.hasPermission(
      Permission.exportReports,
    );
    final canExportPdf = await permissionService.hasPermission(
      Permission.exportReportsPdf,
    );

    if (mounted) {
      setState(() {
        _canViewSales = canViewSales;
        _canViewRevenue = canViewRevenue;
        _canViewConversion = canViewConversion;
        _canViewClient = canViewClient;
        _canViewItemPerformance = canViewItemPerformance;
        _canViewInventory = canViewInventory;
        _canViewUserActivity = canViewUserActivity;
        _canViewUserPerformance = canViewUserPerformance;
        _canExport = canExport;
        _canExportPdf = canExportPdf;
        _permissionsChecked = true;

        // Build available tabs list
        _availableTabs = [];
        if (canViewSales) {
          _availableTabs.add(_ReportTab('Sales', Icons.trending_up, 0));
        }
        if (canViewConversion) {
          _availableTabs.add(_ReportTab('Conversion', Icons.pie_chart, 1));
        }
        if (canViewRevenue) {
          _availableTabs.add(_ReportTab('Revenue', Icons.payments, 2));
        }
        if (canViewClient) {
          _availableTabs.add(_ReportTab('Clients', Icons.people, 3));
        }
        if (canViewItemPerformance) {
          _availableTabs.add(_ReportTab('Items', Icons.inventory, 4));
        }
        if (canViewInventory) {
          _availableTabs.add(_ReportTab('Inventory', Icons.warehouse, 5));
        }
        if (canViewUserActivity) {
          _availableTabs.add(_ReportTab('Activity', Icons.timeline, 6));
        }
        if (canViewUserPerformance) {
          _availableTabs.add(_ReportTab('Performance', Icons.leaderboard, 7));
        }
      });
    }
  }

  Future<void> _loadReports() async {
    if (!mounted || !_permissionsChecked) return;

    setState(() => _isLoading = true);

    try {
      final salesReport = _canViewSales
          ? await _reportingService
                .generateSalesReport(
                  startDate: _startDate,
                  endDate: _endDate,
                  groupBy: _salesGroupBy,
                )
                .timeout(
                  const Duration(seconds: 30),
                  onTimeout: () => throw TimeoutException(
                    'Sales report generation timed out',
                  ),
                )
          : null;

      final conversionReport = _canViewConversion
          ? await _reportingService
                .generateQuoteConversionReport(
                  startDate: _startDate,
                  endDate: _endDate,
                )
                .timeout(
                  const Duration(seconds: 30),
                  onTimeout: () => throw TimeoutException(
                    'Conversion report generation timed out',
                  ),
                )
          : null;

      final revenueReport = _canViewRevenue
          ? await _reportingService
                .generateRevenueReport(
                  startDate: _startDate,
                  endDate: _endDate,
                  period: _revenuePeriod,
                )
                .timeout(
                  const Duration(seconds: 30),
                  onTimeout: () => throw TimeoutException(
                    'Revenue report generation timed out',
                  ),
                )
          : null;

      final clientStats = _canViewClient
          ? await _reportingService
                .generateClientStatistics(
                  startDate: _startDate,
                  endDate: _endDate,
                )
                .timeout(
                  const Duration(seconds: 30),
                  onTimeout: () => throw TimeoutException(
                    'Client statistics generation timed out',
                  ),
                )
          : null;

      final itemPerformanceReport = _canViewItemPerformance
          ? await _reportingService
                .generateItemPerformanceReport(
                  startDate: _startDate,
                  endDate: _endDate,
                )
                .timeout(
                  const Duration(seconds: 30),
                  onTimeout: () => throw TimeoutException(
                    'Item performance report generation timed out',
                  ),
                )
          : null;

      final inventoryReport = _canViewInventory
          ? await _reportingService.generateInventoryReport().timeout(
              const Duration(seconds: 30),
              onTimeout: () => throw TimeoutException(
                'Inventory report generation timed out',
              ),
            )
          : null;

      final userActivityReport = _canViewUserActivity
          ? await _reportingService
                .generateUserActivityReport(
                  startDate: _startDate,
                  endDate: _endDate,
                )
                .timeout(
                  const Duration(seconds: 30),
                  onTimeout: () => throw TimeoutException(
                    'User activity report generation timed out',
                  ),
                )
          : null;

      final userPerformanceReport = _canViewUserPerformance
          ? await _reportingService
                .generateUserPerformanceReport(
                  startDate: _startDate,
                  endDate: _endDate,
                )
                .timeout(
                  const Duration(seconds: 30),
                  onTimeout: () => throw TimeoutException(
                    'User performance report generation timed out',
                  ),
                )
          : null;

      if (mounted) {
        setState(() {
          _salesReport = salesReport;
          _conversionReport = conversionReport;
          _revenueReport = revenueReport;
          _clientStats = clientStats;
          _itemPerformanceReport = itemPerformanceReport;
          _inventoryReport = inventoryReport;
          _userActivityReport = userActivityReport;
          _userPerformanceReport = userPerformanceReport;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        Helpers.showErrorSnackbar(context, 'Failed to load reports: $e');
      }
    }
  }

  Future<void> _exportCurrentReport() async {
    if (!_canExport) {
      if (mounted) {
        Helpers.showErrorSnackbar(context, 'No permission to export reports');
      }
      return;
    }

    try {
      final currentTab = _tabController.index;
      if (currentTab >= _availableTabs.length) return;

      final reportType = _availableTabs[currentTab].reportType;
      String reportName = '';

      switch (reportType) {
        case 0: // Sales
          if (_salesReport != null) {
            reportName =
                'Sales_Report_${DateFormat('yyyy-MM-dd').format(DateTime.now())}';
            await ExcelService.exportSalesReportToExcel(_salesReport!);
          }
          break;
        case 1: // Conversion
          if (_conversionReport != null) {
            reportName =
                'Conversion_Report_${DateFormat('yyyy-MM-dd').format(DateTime.now())}';
            await ExcelService.exportConversionReportToExcel(
              _conversionReport!,
            );
          }
          break;
        case 2: // Revenue
          if (_revenueReport != null) {
            reportName =
                'Revenue_Report_${DateFormat('yyyy-MM-dd').format(DateTime.now())}';
            await ExcelService.exportRevenueReportToExcel(_revenueReport!);
          }
          break;
        case 3: // Clients
          if (_clientStats != null) {
            reportName =
                'Client_Statistics_${DateFormat('yyyy-MM-dd').format(DateTime.now())}';
            await ExcelService.exportClientStatsToExcel(_clientStats!);
          }
          break;
        case 4: // Items
          if (_itemPerformanceReport != null) {
            reportName =
                'Item_Performance_${DateFormat('yyyy-MM-dd').format(DateTime.now())}';
            await ExcelService.exportItemPerformanceToExcel(
              _itemPerformanceReport!,
            );
          }
          break;
        case 5: // Inventory
          if (_inventoryReport != null) {
            reportName =
                'Inventory_Report_${DateFormat('yyyy-MM-dd').format(DateTime.now())}';
            await ExcelService.exportInventoryToExcel(_inventoryReport!);
          }
          break;
        case 6: // User Activity
          if (_userActivityReport != null) {
            reportName =
                'User_Activity_${DateFormat('yyyy-MM-dd').format(DateTime.now())}';
            await ExcelService.exportUserActivityToExcel(_userActivityReport!);
          }
          break;
        case 7: // User Performance
          if (_userPerformanceReport != null) {
            reportName =
                'User_Performance_${DateFormat('yyyy-MM-dd').format(DateTime.now())}';
            await ExcelService.exportUserPerformanceToExcel(
              _userPerformanceReport!,
            );
          }
          break;
      }

      if (mounted && reportName.isNotEmpty) {
        Helpers.showSuccessSnackbar(context, 'Report exported successfully!');
      } else if (mounted) {
        Helpers.showErrorSnackbar(context, 'No data available to export');
      }
    } catch (e) {
      if (mounted) {
        Helpers.showErrorSnackbar(context, 'Failed to export report: $e');
      }
    }
  }

  Future<void> _exportCurrentReportToPdf() async {
    if (!_canExportPdf) {
      if (mounted) {
        Helpers.showErrorSnackbar(
          context,
          'No permission to export reports to PDF',
        );
      }
      return;
    }

    try {
      final currentTab = _tabController.index;
      if (currentTab >= _availableTabs.length) return;

      final reportType = _availableTabs[currentTab].reportType;
      String reportName = '';

      switch (reportType) {
        case 0: // Sales
          if (_salesReport != null) {
            reportName = 'Sales Report';
            await PdfExportService.exportSalesReportToPdf(_salesReport!);
          }
          break;
        case 1: // Conversion
          if (_conversionReport != null) {
            reportName = 'Conversion Report';
            await PdfExportService.exportConversionReportToPdf(
              _conversionReport!,
            );
          }
          break;
        case 2: // Revenue
          if (_revenueReport != null) {
            reportName = 'Revenue Report';
            await PdfExportService.exportRevenueReportToPdf(_revenueReport!);
          }
          break;
        case 3: // Clients
          if (_clientStats != null) {
            reportName = 'Client Statistics';
            await PdfExportService.exportClientStatsToPdf(_clientStats!);
          }
          break;
        case 4: // Items
          if (_itemPerformanceReport != null) {
            reportName = 'Item Performance';
            await PdfExportService.exportItemPerformanceToPdf(
              _itemPerformanceReport!,
            );
          }
          break;
        case 5: // Inventory
          if (_inventoryReport != null) {
            reportName = 'Inventory Report';
            await PdfExportService.exportInventoryToPdf(_inventoryReport!);
          }
          break;
        case 6: // User Activity
          if (_userActivityReport != null) {
            reportName = 'User Activity';
            await PdfExportService.exportUserActivityToPdf(
              _userActivityReport!,
            );
          }
          break;
        case 7: // User Performance
          if (_userPerformanceReport != null) {
            reportName = 'User Performance';
            await PdfExportService.exportUserPerformanceToPdf(
              _userPerformanceReport!,
            );
          }
          break;
      }

      if (mounted && reportName.isNotEmpty) {
        Helpers.showSuccessSnackbar(
          context,
          '$reportName exported to PDF successfully!',
        );
      } else if (mounted) {
        Helpers.showErrorSnackbar(context, 'No data available to export');
      }
    } catch (e) {
      if (mounted) {
        Helpers.showErrorSnackbar(
          context,
          'Failed to export report to PDF: $e',
        );
      }
    }
  }

  Future<void> _selectDateRange() async {
    await showDialog<void>(
      context: context,
      builder: (BuildContext context) {
        return _DateRangePickerDialog(
          initialStartDate: _startDate,
          initialEndDate: _endDate,
          onApply: (startDate, endDate) {
            setState(() {
              _startDate = startDate;
              _endDate = endDate;
            });
            _loadReports();
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_permissionsChecked) {
      return const Scaffold(body: CPSLoadingScreen());
    }

    if (_availableTabs.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Reports & Analytics')),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.lock_outline, size: 80, color: Colors.grey[600]),
              const SizedBox(height: 24),
              Text(
                'No Permission to View Reports',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey[400],
                ),
              ),
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 48),
                child: Text(
                  'You do not have permission to view any reports. Please contact your administrator to request access.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 16, color: Colors.grey[600]),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Reports & Analytics'),
        actions: [
          if (_canExportPdf)
            IconButton(
              icon: const Icon(Icons.picture_as_pdf),
              onPressed: _exportCurrentReportToPdf,
              tooltip: 'Export to PDF',
            ),
          if (_canExport)
            IconButton(
              icon: const Icon(Icons.file_download),
              onPressed: _exportCurrentReport,
              tooltip: 'Export to Excel',
            ),
          IconButton(
            icon: const Icon(Icons.date_range),
            onPressed: _selectDateRange,
            tooltip: 'Select Date Range',
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadReports,
            tooltip: 'Refresh Reports',
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          tabs: _availableTabs.map((tab) {
            return Tab(text: tab.name, icon: Icon(tab.icon));
          }).toList(),
        ),
      ),
      body: Stack(
        children: [
          _isLoading
              ? const CPSLoadingScreen()
              : Column(
                  children: [
                    // Date range display
                    Container(
                      padding: const EdgeInsets.fromLTRB(16, 60, 16, 16),
                      color: Colors.grey[900],
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.calendar_today,
                            size: 16,
                            color: Colors.white70,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${DateFormat('MMM dd, yyyy').format(_startDate)} - ${DateFormat('MMM dd, yyyy').format(_endDate)}',
                            style: const TextStyle(color: Colors.white70),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: TabBarView(
                        controller: _tabController,
                        children: _availableTabs
                            .map((tab) => _buildTabContent(tab.reportType))
                            .toList(),
                      ),
                    ),
                  ],
                ),
        ],
      ),
    );
  }

  Widget _buildTabContent(int reportType) {
    switch (reportType) {
      case 0:
        return _buildSalesTab();
      case 1:
        return _buildConversionTab();
      case 2:
        return _buildRevenueTab();
      case 3:
        return _buildClientsTab();
      case 4:
        return _buildItemPerformanceTab();
      case 5:
        return _buildInventoryTab();
      case 6:
        return _buildUserActivityTab();
      case 7:
        return _buildUserPerformanceTab();
      default:
        return const Center(child: Text('Unknown report type'));
    }
  }

  Widget _buildSalesTab() {
    if (!_canViewSales) {
      return _buildPermissionDenied('Sales Reports');
    }
    if (_salesReport == null) {
      return const Center(child: Text('No data available'));
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Group by selector
          Row(
            children: [
              const Text('Group by:', style: TextStyle(color: Colors.white)),
              const SizedBox(width: 16),
              DropdownButton<String>(
                value: _salesGroupBy,
                dropdownColor: Colors.grey[900],
                style: const TextStyle(color: Colors.white),
                items: const [
                  DropdownMenuItem(value: 'day', child: Text('Day')),
                  DropdownMenuItem(value: 'week', child: Text('Week')),
                  DropdownMenuItem(value: 'month', child: Text('Month')),
                  DropdownMenuItem(value: 'client', child: Text('Client')),
                  DropdownMenuItem(value: 'user', child: Text('User')),
                ],
                onChanged: (value) {
                  if (value != null) {
                    setState(() => _salesGroupBy = value);
                    _loadReports();
                  }
                },
              ),
            ],
          ),
          const SizedBox(height: 24),

          // Summary cards
          Row(
            children: [
              Expanded(
                child: _buildSummaryCard(
                  'Total Revenue',
                  'R ${_salesReport!.totalRevenue.toStringAsFixed(2)}',
                  Icons.payments,
                  Colors.green,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _buildSummaryCard(
                  'Total Quotes',
                  _salesReport!.totalQuotes.toString(),
                  Icons.description,
                  Colors.blue,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _buildSummaryCard(
                  'Invoices',
                  _salesReport!.totalInvoices.toString(),
                  Icons.receipt,
                  AppConstants.primaryColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),

          // Chart
          if (_salesReport!.items.isNotEmpty) ...[
            const Text(
              'Sales Breakdown',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 300,
              child: RepaintBoundary(child: _buildSalesChart()),
            ),
          ],

          const SizedBox(height: 24),

          // Data table
          const Text(
            'Detailed Breakdown',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 16),
          _buildSalesTable(),
        ],
      ),
    );
  }

  Widget _buildConversionTab() {
    if (!_canViewConversion) {
      return _buildPermissionDenied('Quote Conversion Reports');
    }
    if (_conversionReport == null) {
      return const Center(child: Text('No data available'));
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Summary cards
          Row(
            children: [
              Expanded(
                child: _buildSummaryCard(
                  'Conversion Rate',
                  '${_conversionReport!.conversionRate.toStringAsFixed(1)}%',
                  Icons.trending_up,
                  Colors.green,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _buildSummaryCard(
                  'Total Quotes',
                  _conversionReport!.totalQuotes.toString(),
                  Icons.description,
                  Colors.blue,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _buildSummaryCard(
                  'Converted',
                  _conversionReport!.convertedQuotes.toString(),
                  Icons.check_circle,
                  Colors.green,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _buildSummaryCard(
                  'Pending',
                  _conversionReport!.pendingQuotes.toString(),
                  Icons.pending,
                  Colors.orange,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _buildSummaryCard(
                  'Rejected',
                  _conversionReport!.rejectedQuotes.toString(),
                  Icons.cancel,
                  Colors.red,
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),

          // Pie chart
          const Text(
            'Quote Status Distribution',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 250,
            child: RepaintBoundary(child: _buildConversionPieChart()),
          ),
          const SizedBox(height: 16),
          // Legend
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _buildLegendItem(
                'Converted',
                Colors.green,
                _conversionReport!.convertedQuotes,
              ),
              const SizedBox(width: 24),
              _buildLegendItem(
                'Pending',
                Colors.orange,
                _conversionReport!.pendingQuotes,
              ),
              const SizedBox(width: 24),
              _buildLegendItem(
                'Rejected',
                Colors.red,
                _conversionReport!.rejectedQuotes,
              ),
            ],
          ),

          const SizedBox(height: 24),

          // Conversion by user
          if (_conversionReport!.conversionByUser.isNotEmpty) ...[
            const Text(
              'Conversion by User',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 16),
            _buildConversionByUserTable(),
          ],
        ],
      ),
    );
  }

  Widget _buildRevenueTab() {
    if (!_canViewRevenue) {
      return _buildPermissionDenied('Revenue Reports');
    }
    if (_revenueReport == null) {
      return const Center(child: Text('No data available'));
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Period selector
          Row(
            children: [
              const Text('Period:', style: TextStyle(color: Colors.white)),
              const SizedBox(width: 16),
              DropdownButton<String>(
                value: _revenuePeriod,
                dropdownColor: Colors.grey[900],
                style: const TextStyle(color: Colors.white),
                items: const [
                  DropdownMenuItem(value: 'day', child: Text('Daily')),
                  DropdownMenuItem(value: 'week', child: Text('Weekly')),
                  DropdownMenuItem(value: 'month', child: Text('Monthly')),
                ],
                onChanged: (value) {
                  if (value != null) {
                    setState(() => _revenuePeriod = value);
                    _loadReports();
                  }
                },
              ),
            ],
          ),
          const SizedBox(height: 24),

          // Summary cards
          Row(
            children: [
              Expanded(
                child: _buildSummaryCard(
                  'Total Revenue',
                  'R ${_revenueReport!.totalRevenue.toStringAsFixed(2)}',
                  Icons.payments,
                  Colors.green,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _buildSummaryCard(
                  'Avg Order Value',
                  'R ${_revenueReport!.averageOrderValue.toStringAsFixed(2)}',
                  Icons.shopping_cart,
                  Colors.blue,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _buildSummaryCard(
                  'Total Orders',
                  _revenueReport!.totalOrders.toString(),
                  Icons.receipt,
                  AppConstants.primaryColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),

          // Revenue trend chart
          if (_revenueReport!.revenueByPeriod.isNotEmpty) ...[
            const Text(
              'Revenue Trend',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 300,
              child: RepaintBoundary(child: _buildRevenueTrendChart()),
            ),
          ],

          const SizedBox(height: 24),

          // Top clients
          if (_revenueReport!.topClients.isNotEmpty) ...[
            const Text(
              'Top 10 Clients by Revenue',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 16),
            _buildTopClientsTable(),
          ],
        ],
      ),
    );
  }

  Widget _buildClientsTab() {
    if (!_canViewClient) {
      return _buildPermissionDenied('Client Reports');
    }
    if (_clientStats == null) {
      return const Center(child: Text('No data available'));
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Summary cards
          Row(
            children: [
              Expanded(
                child: _buildSummaryCard(
                  'Total Clients',
                  _clientStats!.totalClients.toString(),
                  Icons.people,
                  Colors.blue,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _buildSummaryCard(
                  'Active Clients',
                  _clientStats!.activeClients.toString(),
                  Icons.person,
                  Colors.green,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _buildSummaryCard(
                  'New Clients',
                  _clientStats!.newClients.toString(),
                  Icons.person_add,
                  AppConstants.primaryColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _buildSummaryCard(
                  'Avg Revenue/Client',
                  'R ${_clientStats!.averageRevenuePerClient.toStringAsFixed(2)}',
                  Icons.payments,
                  Colors.purple,
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),

          // Top clients by revenue
          if (_clientStats!.topClients.isNotEmpty) ...[
            const Text(
              'Top 10 Clients by Revenue',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 16),
            _buildClientStatsTable(_clientStats!.topClients, 'revenue'),
          ],

          const SizedBox(height: 24),

          // Top clients by quote count
          if (_clientStats!.clientsByQuoteCount.isNotEmpty) ...[
            const Text(
              'Top 10 Clients by Quote Count',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 16),
            _buildClientStatsTable(_clientStats!.clientsByQuoteCount, 'count'),
          ],
        ],
      ),
    );
  }

  Widget _buildSummaryCard(
    String title,
    String value,
    IconData icon,
    Color color,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey[900],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3 * 255)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 24),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.7 * 255),
                    fontSize: 14,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  // Sales bar chart
  Widget _buildSalesChart() {
    if (_salesReport == null || _salesReport!.items.isEmpty) {
      return const Center(
        child: Text(
          'No data available',
          style: TextStyle(color: Colors.white70),
        ),
      );
    }

    // Limit to top 10 items for better visualization
    final items = _salesReport!.items.take(10).toList();
    final maxRevenue = items
        .map((e) => e.revenue)
        .reduce((a, b) => a > b ? a : b);

    // Ensure we have a valid interval (avoid division by zero)
    final horizontalInterval = maxRevenue > 0 ? maxRevenue / 5 : 1.0;
    final chartMaxY = maxRevenue > 0
        ? maxRevenue * 1.2
        : 10.0; // Add 20% padding or default to 10

    return BarChart(
      BarChartData(
        alignment: BarChartAlignment.spaceAround,
        maxY: chartMaxY,
        barTouchData: BarTouchData(
          enabled: true,
          touchTooltipData: BarTouchTooltipData(
            getTooltipColor: (group) =>
                AppConstants.primaryColor.withValues(alpha: 0.8),
            tooltipPadding: const EdgeInsets.all(8),
            tooltipMargin: 8,
            getTooltipItem: (group, groupIndex, rod, rodIndex) {
              final item = items[group.x.toInt()];
              return BarTooltipItem(
                '${item.label}\n',
                const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
                children: [
                  TextSpan(
                    text: Helpers.formatCurrency(item.revenue),
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ],
              );
            },
          ),
        ),
        titlesData: FlTitlesData(
          show: true,
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 40,
              getTitlesWidget: (value, meta) {
                if (value.toInt() >= items.length) return const SizedBox();
                final item = items[value.toInt()];
                // Truncate long labels
                String label = item.label;
                if (label.length > 10) {
                  label = '${label.substring(0, 8)}...';
                }
                return Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    label,
                    style: const TextStyle(color: Colors.white70, fontSize: 10),
                    textAlign: TextAlign.center,
                  ),
                );
              },
            ),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 60,
              getTitlesWidget: (value, meta) {
                return Text(
                  Helpers.formatCurrency(value),
                  style: const TextStyle(color: Colors.white70, fontSize: 10),
                );
              },
            ),
          ),
          topTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          rightTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
        ),
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: horizontalInterval,
          getDrawingHorizontalLine: (value) {
            return FlLine(
              color: Colors.white.withValues(alpha: 0.1),
              strokeWidth: 1,
            );
          },
        ),
        borderData: FlBorderData(show: false),
        barGroups: items.asMap().entries.map((entry) {
          return BarChartGroupData(
            x: entry.key,
            barRods: [
              BarChartRodData(
                toY: entry.value.revenue,
                color: AppConstants.primaryColor,
                width: 16,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(6),
                  topRight: Radius.circular(6),
                ),
              ),
            ],
          );
        }).toList(),
      ),
    );
  }

  Widget _buildSalesTable() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.grey[900],
        borderRadius: BorderRadius.circular(12),
      ),
      child: DataTable(
        columns: const [
          DataColumn(
            label: Text(
              'Label',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          DataColumn(
            label: Text(
              'Revenue',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          DataColumn(
            label: Text(
              'Quotes',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          DataColumn(
            label: Text(
              'Invoices',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
        rows: _salesReport!.items.map((item) {
          return DataRow(
            cells: [
              DataCell(
                Text(item.label, style: const TextStyle(color: Colors.white)),
              ),
              DataCell(
                Text(
                  'R ${item.revenue.toStringAsFixed(2)}',
                  style: const TextStyle(color: Colors.white),
                ),
              ),
              DataCell(
                Text(
                  item.quoteCount.toString(),
                  style: const TextStyle(color: Colors.white),
                ),
              ),
              DataCell(
                Text(
                  item.invoiceCount.toString(),
                  style: const TextStyle(color: Colors.white),
                ),
              ),
            ],
          );
        }).toList(),
      ),
    );
  }

  Widget _buildConversionPieChart() {
    if (_conversionReport == null || _conversionReport!.totalQuotes == 0) {
      return const Center(
        child: Text(
          'No data available',
          style: TextStyle(color: Colors.white70),
        ),
      );
    }

    final converted = _conversionReport!.convertedQuotes;
    final pending = _conversionReport!.pendingQuotes;
    final rejected = _conversionReport!.rejectedQuotes;
    final total = _conversionReport!.totalQuotes;

    return PieChart(
      PieChartData(
        sectionsSpace: 2,
        centerSpaceRadius: 60,
        sections: [
          if (converted > 0)
            PieChartSectionData(
              color: Colors.green,
              value: converted.toDouble(),
              title: '${((converted / total) * 100).toStringAsFixed(1)}%',
              radius: 80,
              titleStyle: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
          if (pending > 0)
            PieChartSectionData(
              color: Colors.orange,
              value: pending.toDouble(),
              title: '${((pending / total) * 100).toStringAsFixed(1)}%',
              radius: 80,
              titleStyle: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
          if (rejected > 0)
            PieChartSectionData(
              color: Colors.red,
              value: rejected.toDouble(),
              title: '${((rejected / total) * 100).toStringAsFixed(1)}%',
              radius: 80,
              titleStyle: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
        ],
        pieTouchData: PieTouchData(enabled: true),
      ),
    );
  }

  Widget _buildConversionByUserTable() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.grey[900],
        borderRadius: BorderRadius.circular(12),
      ),
      child: DataTable(
        columns: const [
          DataColumn(
            label: Text(
              'User',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          DataColumn(
            label: Text(
              'Total Quotes',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          DataColumn(
            label: Text(
              'Converted',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          DataColumn(
            label: Text(
              'Rate',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
        rows: _conversionReport!.conversionByUser.map((item) {
          return DataRow(
            cells: [
              DataCell(
                Text(
                  item.userName,
                  style: const TextStyle(color: Colors.white),
                ),
              ),
              DataCell(
                Text(
                  item.totalQuotes.toString(),
                  style: const TextStyle(color: Colors.white),
                ),
              ),
              DataCell(
                Text(
                  item.convertedQuotes.toString(),
                  style: const TextStyle(color: Colors.white),
                ),
              ),
              DataCell(
                Text(
                  '${item.conversionRate.toStringAsFixed(1)}%',
                  style: const TextStyle(color: Colors.white),
                ),
              ),
            ],
          );
        }).toList(),
      ),
    );
  }

  Widget _buildRevenueTrendChart() {
    if (_revenueReport == null || _revenueReport!.revenueByPeriod.isEmpty) {
      return const Center(
        child: Text(
          'No data available',
          style: TextStyle(color: Colors.white70),
        ),
      );
    }

    final periods = _revenueReport!.revenueByPeriod;
    final maxRevenue = periods
        .map((e) => e.revenue)
        .reduce((a, b) => a > b ? a : b);
    final minRevenue = periods
        .map((e) => e.revenue)
        .reduce((a, b) => a < b ? a : b);

    // Ensure we have a valid interval (avoid division by zero when all values are the same)
    final revenueDiff = maxRevenue - minRevenue;
    final horizontalInterval = revenueDiff > 0
        ? revenueDiff / 5
        : (maxRevenue > 0 ? maxRevenue / 5 : 1.0);

    return LineChart(
      LineChartData(
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: horizontalInterval,
          getDrawingHorizontalLine: (value) {
            return FlLine(
              color: Colors.white.withValues(alpha: 0.1),
              strokeWidth: 1,
            );
          },
        ),
        titlesData: FlTitlesData(
          show: true,
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 40,
              interval: periods.length > 10
                  ? (periods.length / 5).ceilToDouble()
                  : 1,
              getTitlesWidget: (value, meta) {
                final index = value.toInt();
                if (index < 0 || index >= periods.length) {
                  return const SizedBox();
                }
                final period = periods[index];
                // Show abbreviated label
                String label = period.label;
                if (label.length > 8) {
                  label = label.substring(0, 6);
                }
                return Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    label,
                    style: const TextStyle(color: Colors.white70, fontSize: 10),
                    textAlign: TextAlign.center,
                  ),
                );
              },
            ),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 60,
              getTitlesWidget: (value, meta) {
                return Text(
                  Helpers.formatCurrency(value),
                  style: const TextStyle(color: Colors.white70, fontSize: 10),
                );
              },
            ),
          ),
          topTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          rightTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
        ),
        borderData: FlBorderData(show: false),
        minX: 0,
        maxX: (periods.length - 1).toDouble(),
        minY: minRevenue * 0.9, // Add 10% padding below
        maxY: maxRevenue * 1.1, // Add 10% padding above
        lineBarsData: [
          LineChartBarData(
            spots: periods.asMap().entries.map((entry) {
              return FlSpot(entry.key.toDouble(), entry.value.revenue);
            }).toList(),
            isCurved: true,
            color: AppConstants.primaryColor,
            barWidth: 3,
            isStrokeCapRound: true,
            dotData: FlDotData(
              show: true,
              getDotPainter: (spot, percent, barData, index) {
                return FlDotCirclePainter(
                  radius: 4,
                  color: AppConstants.primaryColor,
                  strokeWidth: 2,
                  strokeColor: Colors.white,
                );
              },
            ),
            belowBarData: BarAreaData(
              show: true,
              color: AppConstants.primaryColor.withValues(alpha: 0.2),
            ),
          ),
        ],
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            getTooltipColor: (touchedSpot) =>
                AppConstants.primaryColor.withValues(alpha: 0.8),
            tooltipPadding: const EdgeInsets.all(8),
            tooltipMargin: 8,
            getTooltipItems: (List<LineBarSpot> touchedSpots) {
              return touchedSpots.map((spot) {
                final period = periods[spot.x.toInt()];
                return LineTooltipItem(
                  '${period.label}\n',
                  const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                  children: [
                    TextSpan(
                      text: Helpers.formatCurrency(spot.y),
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                      ),
                    ),
                  ],
                );
              }).toList();
            },
          ),
        ),
      ),
    );
  }

  Widget _buildTopClientsTable() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.grey[900],
        borderRadius: BorderRadius.circular(12),
      ),
      child: DataTable(
        columns: const [
          DataColumn(
            label: Text(
              'Client',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          DataColumn(
            label: Text(
              'Revenue',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          DataColumn(
            label: Text(
              'Orders',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
        rows: _revenueReport!.topClients.map((item) {
          return DataRow(
            cells: [
              DataCell(
                Text(
                  item.clientName,
                  style: const TextStyle(color: Colors.white),
                ),
              ),
              DataCell(
                Text(
                  'R ${item.revenue.toStringAsFixed(2)}',
                  style: const TextStyle(color: Colors.white),
                ),
              ),
              DataCell(
                Text(
                  item.orderCount.toString(),
                  style: const TextStyle(color: Colors.white),
                ),
              ),
            ],
          );
        }).toList(),
      ),
    );
  }

  Widget _buildClientStatsTable(List<ClientStatItem> clients, String sortBy) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.grey[900],
        borderRadius: BorderRadius.circular(12),
      ),
      child: DataTable(
        columns: const [
          DataColumn(
            label: Text(
              'Client',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          DataColumn(
            label: Text(
              'Revenue',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          DataColumn(
            label: Text(
              'Quotes',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          DataColumn(
            label: Text(
              'Last Quote',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
        rows: clients.map((item) {
          return DataRow(
            cells: [
              DataCell(
                Text(
                  item.clientName,
                  style: const TextStyle(color: Colors.white),
                ),
              ),
              DataCell(
                Text(
                  'R ${item.totalRevenue.toStringAsFixed(2)}',
                  style: const TextStyle(color: Colors.white),
                ),
              ),
              DataCell(
                Text(
                  item.quoteCount.toString(),
                  style: const TextStyle(color: Colors.white),
                ),
              ),
              DataCell(
                Text(
                  item.lastQuoteDate != null
                      ? DateFormat('MMM dd, yyyy').format(item.lastQuoteDate!)
                      : 'N/A',
                  style: const TextStyle(color: Colors.white),
                ),
              ),
            ],
          );
        }).toList(),
      ),
    );
  }

  // Helper method to build legend items for pie chart
  Widget _buildLegendItem(String label, Color color, int count) {
    return Row(
      children: [
        Container(
          width: 16,
          height: 16,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        Text(
          '$label ($count)',
          style: const TextStyle(color: Colors.white70, fontSize: 12),
        ),
      ],
    );
  }

  Widget _buildItemPerformanceTab() {
    if (!_canViewItemPerformance) {
      return _buildPermissionDenied('Item Performance Reports');
    }
    if (_itemPerformanceReport == null) {
      return const Center(child: Text('No data available'));
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Summary cards
          Row(
            children: [
              Expanded(
                child: CustomCard(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Total Items',
                          style: TextStyle(color: Colors.white70),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '${_itemPerformanceReport!.items.length}',
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: CustomCard(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Total Revenue',
                          style: TextStyle(color: Colors.white70),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'R ${_itemPerformanceReport!.items.fold<double>(0, (sum, item) => sum + item.totalRevenue).toStringAsFixed(2)}',
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),

          // Top 10 Items Chart
          const Text(
            'Top 10 Items by Revenue',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 16),
          CustomCard(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: SizedBox(
                height: 300,
                child: _itemPerformanceReport!.items.isEmpty
                    ? const Center(child: Text('No items data'))
                    : BarChart(
                        BarChartData(
                          alignment: BarChartAlignment.spaceAround,
                          maxY:
                              _itemPerformanceReport!.items
                                  .take(10)
                                  .map((e) => e.totalRevenue)
                                  .reduce((a, b) => a > b ? a : b) *
                              1.2,
                          barGroups: _itemPerformanceReport!.items
                              .take(10)
                              .toList()
                              .asMap()
                              .entries
                              .map((entry) {
                                return BarChartGroupData(
                                  x: entry.key,
                                  barRods: [
                                    BarChartRodData(
                                      toY: entry.value.totalRevenue,
                                      color: AppConstants.primaryColor,
                                      width: 16,
                                    ),
                                  ],
                                );
                              })
                              .toList(),
                          titlesData: FlTitlesData(
                            leftTitles: AxisTitles(
                              sideTitles: SideTitles(
                                showTitles: true,
                                reservedSize: 60,
                              ),
                            ),
                            bottomTitles: AxisTitles(
                              sideTitles: SideTitles(showTitles: false),
                            ),
                            topTitles: const AxisTitles(
                              sideTitles: SideTitles(showTitles: false),
                            ),
                            rightTitles: const AxisTitles(
                              sideTitles: SideTitles(showTitles: false),
                            ),
                          ),
                        ),
                      ),
              ),
            ),
          ),
          const SizedBox(height: 24),

          // Items table
          const Text(
            'All Items Performance',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 16),
          CustomCard(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columns: const [
                  DataColumn(label: Text('Item Code')),
                  DataColumn(label: Text('Description')),
                  DataColumn(label: Text('Qty Sold')),
                  DataColumn(label: Text('Revenue')),
                  DataColumn(label: Text('Avg Price')),
                ],
                rows: _itemPerformanceReport!.items.map((item) {
                  return DataRow(
                    cells: [
                      DataCell(Text(item.itemCode ?? '')),
                      DataCell(Text(item.description ?? '')),
                      DataCell(Text('${item.quantitySold}')),
                      DataCell(
                        Text('R ${item.totalRevenue.toStringAsFixed(2)}'),
                      ),
                      DataCell(
                        Text('R ${item.averagePrice.toStringAsFixed(2)}'),
                      ),
                    ],
                  );
                }).toList(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInventoryTab() {
    if (!_canViewInventory) {
      return _buildPermissionDenied('Inventory Reports');
    }
    if (_inventoryReport == null) {
      return const Center(child: Text('No data available'));
    }

    final lowStockItems = _inventoryReport!.items
        .where(
          (item) =>
              item.quantity <= (item.lowStockThreshold ?? 0) &&
              item.quantity > 0,
        )
        .length;
    final outOfStockItems = _inventoryReport!.items
        .where((item) => item.quantity == 0)
        .length;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Summary cards
          Row(
            children: [
              Expanded(
                child: CustomCard(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Total Items',
                          style: TextStyle(color: Colors.white70),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '${_inventoryReport!.totalItems}',
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: CustomCard(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Low Stock',
                          style: TextStyle(color: Colors.orange),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '$lowStockItems',
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: Colors.orange,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: CustomCard(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Out of Stock',
                          style: TextStyle(color: Colors.red),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '$outOfStockItems',
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: Colors.red,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),

          // Inventory table
          const Text(
            'Current Inventory',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 16),
          CustomCard(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columns: const [
                  DataColumn(label: Text('Item Code')),
                  DataColumn(label: Text('Description')),
                  DataColumn(label: Text('Quantity')),
                  DataColumn(label: Text('Low Stock Threshold')),
                  DataColumn(label: Text('Status')),
                ],
                rows: _inventoryReport!.items.map((item) {
                  Color statusColor = Colors.green;
                  String status = 'In Stock';
                  if (item.quantity == 0) {
                    statusColor = Colors.red;
                    status = 'Out of Stock';
                  } else if (item.quantity <= (item.lowStockThreshold ?? 0)) {
                    statusColor = Colors.orange;
                    status = 'Low Stock';
                  }

                  return DataRow(
                    cells: [
                      DataCell(Text(item.itemCode ?? '')),
                      DataCell(Text(item.description ?? '')),
                      DataCell(Text('${item.quantity}')),
                      DataCell(Text('${item.lowStockThreshold ?? 0}')),
                      DataCell(
                        Text(
                          status,
                          style: TextStyle(
                            color: statusColor,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  );
                }).toList(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUserActivityTab() {
    if (!_canViewUserActivity) {
      return _buildPermissionDenied('User Activity Reports');
    }
    if (_userActivityReport == null) {
      return const Center(child: Text('No data available'));
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Summary cards
          Row(
            children: [
              Expanded(
                child: CustomCard(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Active Users',
                          style: TextStyle(color: Colors.white70),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '${_userActivityReport!.users.length}',
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: CustomCard(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Total Quotes Created',
                          style: TextStyle(color: Colors.white70),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '${_userActivityReport!.totalQuotesCreated}',
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),

          // User activity chart
          const Text(
            'User Activity',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 16),
          CustomCard(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: SizedBox(
                height: 300,
                child: _userActivityReport!.users.isEmpty
                    ? const Center(child: Text('No user activity data'))
                    : BarChart(
                        BarChartData(
                          alignment: BarChartAlignment.spaceAround,
                          maxY:
                              _userActivityReport!.users
                                  .map((e) => e.quotesCreated.toDouble())
                                  .reduce((a, b) => a > b ? a : b) *
                              1.2,
                          barGroups: _userActivityReport!.users
                              .asMap()
                              .entries
                              .map((entry) {
                                return BarChartGroupData(
                                  x: entry.key,
                                  barRods: [
                                    BarChartRodData(
                                      toY: entry.value.quotesCreated.toDouble(),
                                      color: AppConstants.primaryColor,
                                      width: 16,
                                    ),
                                  ],
                                );
                              })
                              .toList(),
                          titlesData: FlTitlesData(
                            leftTitles: AxisTitles(
                              sideTitles: SideTitles(
                                showTitles: true,
                                reservedSize: 40,
                              ),
                            ),
                            bottomTitles: AxisTitles(
                              sideTitles: SideTitles(showTitles: false),
                            ),
                            topTitles: const AxisTitles(
                              sideTitles: SideTitles(showTitles: false),
                            ),
                            rightTitles: const AxisTitles(
                              sideTitles: SideTitles(showTitles: false),
                            ),
                          ),
                        ),
                      ),
              ),
            ),
          ),
          const SizedBox(height: 24),

          // User activity table
          const Text(
            'User Activity Details',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 16),
          CustomCard(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columns: const [
                  DataColumn(label: Text('User')),
                  DataColumn(label: Text('Quotes Created')),
                  DataColumn(label: Text('Conversion Rate')),
                  DataColumn(label: Text('Total Revenue')),
                  DataColumn(label: Text('Last Activity')),
                ],
                rows: _userActivityReport!.users.map((user) {
                  return DataRow(
                    cells: [
                      DataCell(Text(user.userName)),
                      DataCell(Text('${user.quotesCreated}')),
                      DataCell(
                        Text('${user.conversionRate.toStringAsFixed(1)}%'),
                      ),
                      DataCell(
                        Text('R ${user.totalRevenue.toStringAsFixed(2)}'),
                      ),
                      DataCell(
                        Text(
                          user.lastActivityDate != null
                              ? DateFormat(
                                  'MMM dd, yyyy',
                                ).format(user.lastActivityDate!)
                              : 'N/A',
                        ),
                      ),
                    ],
                  );
                }).toList(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUserPerformanceTab() {
    if (!_canViewUserPerformance) {
      return _buildPermissionDenied('User Performance Reports');
    }
    if (_userPerformanceReport == null) {
      return const Center(child: Text('No data available'));
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Summary cards
          Row(
            children: [
              Expanded(
                child: CustomCard(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Total Users',
                          style: TextStyle(color: Colors.white70),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '${_userPerformanceReport!.totalUsers}',
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: CustomCard(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Total Revenue',
                          style: TextStyle(color: Colors.white70),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'R ${_userPerformanceReport!.totalRevenue.toStringAsFixed(2)}',
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: CustomCard(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Total Invoices',
                          style: TextStyle(color: Colors.white70),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '${(_userPerformanceReport?.totalInvoices ?? 0)}',
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),

          // Top performers leaderboard
          const Text(
            'Performance Leaderboard',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 16),
          CustomCard(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: _userPerformanceReport!.users.take(10).map((user) {
                  Color rankColor = user.rank == 1
                      ? Colors.amber
                      : (user.rank == 2
                            ? Colors.grey
                            : (user.rank == 3 ? Colors.brown : Colors.white70));
                  IconData rankIcon = user.rank == 1
                      ? Icons.emoji_events
                      : (user.rank == 2
                            ? Icons.military_tech
                            : (user.rank == 3
                                  ? Icons.workspace_premium
                                  : Icons.person));

                  return Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppConstants.cardColor,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: rankColor.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(rankIcon, color: rankColor, size: 32),
                        const SizedBox(width: 12),
                        Text(
                          '#${user.rank}',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: rankColor,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                user.userName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'R ${user.totalRevenue.toStringAsFixed(2)} • ${user.quotesCreated} quotes • ${user.conversionRate.toStringAsFixed(1)}% conversion',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Colors.white70,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
          const SizedBox(height: 24),

          // Performance table
          const Text(
            'All Users Performance',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 16),
          CustomCard(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columns: const [
                  DataColumn(label: Text('Rank')),
                  DataColumn(label: Text('User')),
                  DataColumn(label: Text('Quotes Created')),
                  DataColumn(label: Text('Quotes Converted')),
                  DataColumn(label: Text('Conversion Rate')),
                  DataColumn(label: Text('Total Revenue')),
                  DataColumn(label: Text('Avg Quote Value')),
                ],
                rows: _userPerformanceReport!.users.map((user) {
                  return DataRow(
                    cells: [
                      DataCell(Text('#${user.rank}')),
                      DataCell(Text(user.userName)),
                      DataCell(Text('${user.quotesCreated}')),
                      DataCell(Text('${user.quotesConverted}')),
                      DataCell(
                        Text('${user.conversionRate.toStringAsFixed(1)}%'),
                      ),
                      DataCell(
                        Text('R ${user.totalRevenue.toStringAsFixed(2)}'),
                      ),
                      DataCell(
                        Text('R ${user.averageQuoteValue.toStringAsFixed(2)}'),
                      ),
                    ],
                  );
                }).toList(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Helper method to build permission denied message
  Widget _buildPermissionDenied(String reportName) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.lock_outline, size: 64, color: Colors.grey[600]),
          const SizedBox(height: 16),
          Text(
            'Permission Denied',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Colors.grey[400],
            ),
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 48),
            child: Text(
              'You do not have permission to view $reportName. Please contact your administrator.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: Colors.grey[600]),
            ),
          ),
        ],
      ),
    );
  }
}

// Helper class to represent a report tab
class _ReportTab {
  final String name;
  final IconData icon;
  final int reportType;

  _ReportTab(this.name, this.icon, this.reportType);
}

// Date Range Picker Dialog Widget
class _DateRangePickerDialog extends StatefulWidget {
  final DateTime initialStartDate;
  final DateTime initialEndDate;
  final void Function(DateTime startDate, DateTime endDate) onApply;

  const _DateRangePickerDialog({
    required this.initialStartDate,
    required this.initialEndDate,
    required this.onApply,
  });

  @override
  State<_DateRangePickerDialog> createState() => _DateRangePickerDialogState();
}

class _DateRangePickerDialogState extends State<_DateRangePickerDialog> {
  late DateTime _startDate;
  late DateTime _endDate;

  @override
  void initState() {
    super.initState();
    _startDate = widget.initialStartDate;
    _endDate = widget.initialEndDate;
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 600, maxHeight: 700),
        decoration: BoxDecoration(
          color: Colors.grey[900],
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: AppConstants.primaryColor.withValues(alpha: 0.3),
            width: 1,
          ),
        ),
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Title
                const Text(
                  'Select Date Range',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 24),

                // Start Date Calendar
                const Text(
                  'Start Date',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppConstants.primaryColor,
                  ),
                ),
                const SizedBox(height: 12),
                CustomCard(
                  color: AppConstants.darkOrangeColor,
                  child: MonthlyCalendar(
                    isInteractive: true,
                    showBackground: false,
                    initialDate: _startDate,
                    onDateSelected: (date) {
                      setState(() {
                        _startDate = date;
                        // If start date is after end date, adjust end date
                        if (date.isAfter(_endDate)) {
                          _endDate = date;
                        }
                      });
                    },
                  ),
                ),
                const SizedBox(height: 24),

                // End Date Calendar
                const Text(
                  'End Date',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppConstants.primaryColor,
                  ),
                ),
                const SizedBox(height: 12),
                CustomCard(
                  color: AppConstants.darkOrangeColor,
                  child: MonthlyCalendar(
                    isInteractive: true,
                    showBackground: false,
                    initialDate: _endDate,
                    onDateSelected: (date) {
                      setState(() {
                        _endDate = date;
                        // If end date is before start date, adjust start date
                        if (date.isBefore(_startDate)) {
                          _startDate = date;
                        }
                      });
                    },
                  ),
                ),
                const SizedBox(height: 24),

                // Selected Range Display
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.calendar_today,
                        size: 16,
                        color: Colors.white70,
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          '${DateFormat('MMM dd, yyyy').format(_startDate)} - ${DateFormat('MMM dd, yyyy').format(_endDate)}',
                          style: const TextStyle(color: Colors.white70),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // Action Buttons
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text(
                        'Cancel',
                        style: TextStyle(color: Colors.white70),
                      ),
                    ),
                    const SizedBox(width: 12),
                    ElevatedButton(
                      onPressed: () {
                        widget.onApply(_startDate, _endDate);
                        Navigator.of(context).pop();
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppConstants.primaryColor,
                        foregroundColor: Colors.white,
                      ),
                      child: const Text('Apply'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

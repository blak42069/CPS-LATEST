import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/dashboard_metrics.dart';
import '../services/dashboard_realtime_service.dart';
import '../utils/logger.dart';

/// Controller for managing admin dashboard state
/// Handles metrics and access requests with realtime updates
class DashboardController extends ChangeNotifier {
  static final Logger _logger = Logger.getLogger('DashboardController');

  final DashboardRealtimeService _realtimeService = DashboardRealtimeService();
  final SupabaseClient _supabase = Supabase.instance.client;

  StreamSubscription<DashboardMetrics>? _metricsSubscription;
  StreamSubscription<RequestAccessItem>? _accessRequestSubscription;

  // State
  DashboardMetrics? _metrics;
  List<RequestAccessItem> _pendingRequests = [];
  bool _isLoadingInitial = false;
  bool _isUpdating = false;

  // Getters
  DashboardMetrics? get metrics => _metrics;
  List<RequestAccessItem> get pendingRequests => _pendingRequests;
  bool get isLoadingInitial => _isLoadingInitial;
  bool get isUpdating => _isUpdating;
  int get pendingRequestsCount => _pendingRequests.length;

  /// Initialize the controller
  /// Loads initial data and subscribes to realtime updates
  Future<void> init() async {
    _isLoadingInitial = true;
    notifyListeners();

    try {
      // Load initial metrics
      await refreshMetrics();

      // Load initial access requests
      await refreshAccessRequests();

      // Subscribe to realtime updates
      await _realtimeService.subscribe();

      // Listen for metrics updates
      _metricsSubscription = _realtimeService.metricsStream.listen(
        (metrics) {
          _metrics = metrics;
          _logger.i('Metrics updated via realtime');
          notifyListeners();
        },
        onError: (Object error) {
          _logger.e('Error in metrics stream: $error');
        },
      );

      // Listen for new access requests
      _accessRequestSubscription = _realtimeService.accessRequestStream.listen(
        (request) {
          // Check if request already exists
          final existingIndex = _pendingRequests.indexWhere(
            (r) => r.id == request.id,
          );
          if (existingIndex >= 0) {
            _pendingRequests[existingIndex] = request;
          } else {
            _pendingRequests.insert(0, request);
          }
          _logger.i('Access request updated via realtime: ${request.id}');
          notifyListeners();
        },
        onError: (Object error) {
          _logger.e('Error in access request stream: $error');
        },
      );

      _logger.i('DashboardController initialized');
    } catch (e) {
      _logger.e('Error initializing DashboardController: $e');
    } finally {
      _isLoadingInitial = false;
      notifyListeners();
    }
  }

  /// Refresh metrics from database
  Future<void> refreshMetrics() async {
    _isUpdating = true;
    notifyListeners();

    try {
      final data = await _supabase.rpc<Map<String, dynamic>>(
        'get_admin_dashboard_metrics',
      );
      _metrics = DashboardMetrics.fromMap(data);
      _logger.i('Metrics refreshed');
    } catch (e) {
      _logger.e('Error refreshing metrics: $e');
    } finally {
      _isUpdating = false;
      notifyListeners();
    }
  }

  /// Refresh access requests from database
  Future<void> refreshAccessRequests() async {
    try {
      final data = await _supabase
          .from('user_requests')
          .select('*')
          .eq('status', 'pending')
          .order('created_at', ascending: false);

      _pendingRequests = data
          .map(
            (item) =>
                RequestAccessItem.fromMap(Map<String, dynamic>.from(item)),
          )
          .toList();
      _logger.i('Access requests refreshed: ${_pendingRequests.length}');
      notifyListeners();
    } catch (e) {
      _logger.e('Error refreshing access requests: $e');
    }
  }

  /// Dispose the controller
  @override
  void dispose() {
    _metricsSubscription?.cancel();
    _accessRequestSubscription?.cancel();
    _realtimeService.dispose();
    super.dispose();
  }
}

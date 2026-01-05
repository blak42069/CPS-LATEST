import 'dart:async';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/dashboard_metrics.dart';
import '../utils/logger.dart';
import 'realtime_channel_manager.dart';

/// Service for handling realtime dashboard updates
/// Subscribes to dashboard:admins channel for metrics and access requests
class DashboardRealtimeService {
  static final Logger _logger = Logger.getLogger('DashboardRealtimeService');
  final RealtimeChannelManager _channelManager = RealtimeChannelManager();

  RealtimeChannel? _dashboardChannel;
  final _metricsStreamController =
      StreamController<DashboardMetrics>.broadcast();
  final _accessRequestStreamController =
      StreamController<RequestAccessItem>.broadcast();
  bool _isSubscribed = false;

  /// Stream of dashboard metrics updates
  Stream<DashboardMetrics> get metricsStream => _metricsStreamController.stream;

  /// Stream of new access requests
  Stream<RequestAccessItem> get accessRequestStream =>
      _accessRequestStreamController.stream;

  /// Subscribe to dashboard updates
  /// Channel: dashboard:admins
  /// Events: dashboard.metrics.updated, access_request.new
  Future<void> subscribe() async {
    if (_isSubscribed) {
      _logger.i('Already subscribed to dashboard updates');
      return;
    }

    try {
      await _channelManager.initialize();

      const topic = 'dashboard:admins';

      // Subscribe to the channel
      _dashboardChannel = await _channelManager.subscribeToChannel(
        topic,
        isPrivate: true,
        onBroadcast: (payload) {
          _handleDashboardEvent(payload);
        },
      );

      _isSubscribed = true;
      _logger.i('Subscribed to dashboard channel: $topic');
    } catch (e) {
      _logger.e('Error subscribing to dashboard updates: $e');
      _isSubscribed = false;
      rethrow;
    }
  }

  /// Handle dashboard events from realtime
  void _handleDashboardEvent(Map<String, dynamic> payload) {
    try {
      final event = payload['event'] as String?;

      if (event == 'dashboard.metrics.updated') {
        final metricsData = payload['metrics'] as Map<String, dynamic>?;
        if (metricsData != null) {
          final metrics = DashboardMetrics.fromMap(metricsData);
          _logger.i('Received dashboard metrics update');
          _metricsStreamController.add(metrics);
        }
      } else if (event == 'access_request.new') {
        if (payload.containsKey('request_id')) {
          final request = RequestAccessItem.fromMap(payload);
          _logger.i('Received new access request: ${request.id}');
          _accessRequestStreamController.add(request);
        }
      } else {
        _logger.d('Received dashboard event: $event');
      }
    } catch (e) {
      _logger.e('Error handling dashboard event: $e');
    }
  }

  /// Unsubscribe from dashboard updates
  Future<void> unsubscribe() async {
    if (!_isSubscribed) return;

    try {
      if (_dashboardChannel != null) {
        await _channelManager.unsubscribe('dashboard:admins');
        _logger.i('Unsubscribed from dashboard channel');
      }

      _dashboardChannel = null;
      _isSubscribed = false;
    } catch (e) {
      _logger.e('Error unsubscribing from dashboard updates: $e');
    }
  }

  /// Dispose the service
  void dispose() {
    unsubscribe();
    _metricsStreamController.close();
    _accessRequestStreamController.close();
  }
}

import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import '../utils/logger.dart';

/// Service to monitor network connectivity status
class ConnectivityService {
  static final ConnectivityService _instance = ConnectivityService._internal();
  factory ConnectivityService() => _instance;
  ConnectivityService._internal();

  final Logger _logger = Logger.getLogger('ConnectivityService');
  final Connectivity _connectivity = Connectivity();
  final StreamController<bool> _connectivityController =
      StreamController<bool>.broadcast();
  
  bool _isOnline = true;
  StreamSubscription<List<ConnectivityResult>>? _subscription;

  /// Stream of connectivity status changes
  Stream<bool> get connectivityStream => _connectivityController.stream;

  /// Current connectivity status
  bool get isOnline => _isOnline;

  /// Initialize connectivity monitoring
  Future<void> initialize() async {
    try {
      // Check initial status
      final result = await _connectivity.checkConnectivity();
      _isOnline = _hasInternetConnection(result);
      _connectivityController.add(_isOnline);
      _logger.i('Initial connectivity status: ${_isOnline ? "online" : "offline"}');

      // Listen for connectivity changes
      _subscription = _connectivity.onConnectivityChanged.listen(
        (List<ConnectivityResult> results) {
          final wasOnline = _isOnline;
          _isOnline = _hasInternetConnection(results);
          
          if (wasOnline != _isOnline) {
            _logger.i('Connectivity changed: ${_isOnline ? "online" : "offline"}');
            _connectivityController.add(_isOnline);
          }
        },
        onError: (Object error) {
          _logger.e('Connectivity monitoring error: $error');
          // Assume offline on error
          if (_isOnline) {
            _isOnline = false;
            _connectivityController.add(false);
          }
        },
      );
    } catch (e) {
      _logger.e('Error initializing connectivity service: $e');
      // Default to offline if initialization fails
      _isOnline = false;
      _connectivityController.add(false);
    }
  }

  /// Check if connectivity results indicate internet connection
  bool _hasInternetConnection(List<ConnectivityResult> results) {
    // Consider connected if any result is not none
    return results.any((result) => 
      result != ConnectivityResult.none
    );
  }

  /// Manually check connectivity status
  Future<bool> checkConnectivity() async {
    try {
      final result = await _connectivity.checkConnectivity();
      _isOnline = _hasInternetConnection(result);
      _connectivityController.add(_isOnline);
      return _isOnline;
    } catch (e) {
      _logger.e('Error checking connectivity: $e');
      _isOnline = false;
      _connectivityController.add(false);
      return false;
    }
  }

  /// Dispose resources
  void dispose() {
    _subscription?.cancel();
    _connectivityController.close();
  }
}


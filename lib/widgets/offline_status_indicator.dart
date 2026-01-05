import 'package:flutter/material.dart';
import '../services/connectivity_service.dart';
import '../services/offline_sync_service.dart';

/// Widget to display offline status and pending sync operations
class OfflineStatusIndicator extends StatefulWidget {
  const OfflineStatusIndicator({super.key});

  @override
  State<OfflineStatusIndicator> createState() =>
      _OfflineStatusIndicatorState();
}

class _OfflineStatusIndicatorState extends State<OfflineStatusIndicator> {
  final ConnectivityService _connectivityService = ConnectivityService();
  final OfflineSyncService _offlineSyncService = OfflineSyncService();
  int _pendingCount = 0;
  bool _isOnline = true;

  @override
  void initState() {
    super.initState();
    _loadStatus();
    _connectivityService.connectivityStream.listen((isOnline) {
      if (mounted) {
        setState(() {
          _isOnline = isOnline;
        });
        if (isOnline) {
          _loadPendingCount();
        }
      }
    });
  }

  Future<void> _loadStatus() async {
    await _connectivityService.initialize();
    if (mounted) {
      setState(() {
        _isOnline = _connectivityService.isOnline;
      });
    }
    await _loadPendingCount();
  }

  Future<void> _loadPendingCount() async {
    final count = await _offlineSyncService.getPendingSyncCount();
    if (mounted) {
      setState(() {
        _pendingCount = count;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isOnline && _pendingCount == 0) {
      return const SizedBox.shrink();
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: _isOnline ? Colors.orange : Colors.red,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            _isOnline ? Icons.cloud_sync : Icons.cloud_off,
            color: Colors.white,
            size: 16,
          ),
          const SizedBox(width: 8),
          Text(
            _isOnline
                ? '$_pendingCount pending sync'
                : 'Offline',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
          if (_isOnline && _pendingCount > 0) ...[
            const SizedBox(width: 8),
            GestureDetector(
              onTap: () async {
                await _offlineSyncService.syncPendingData();
                await _loadPendingCount();
              },
              child: const Icon(
                Icons.refresh,
                color: Colors.white,
                size: 16,
              ),
            ),
          ],
        ],
      ),
    );
  }
}


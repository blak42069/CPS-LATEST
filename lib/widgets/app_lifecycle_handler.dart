import 'package:flutter/widgets.dart';
import '../services/offline_sync_service.dart';
import '../utils/logger.dart';

/// Widget wrapper that handles app lifecycle and triggers sync when app resumes
class AppLifecycleSyncHandler extends StatefulWidget {
  final Widget child;

  const AppLifecycleSyncHandler({
    super.key,
    required this.child,
  });

  @override
  State<AppLifecycleSyncHandler> createState() => _AppLifecycleSyncHandlerState();
}

class _AppLifecycleSyncHandlerState extends State<AppLifecycleSyncHandler> with WidgetsBindingObserver {
  final Logger _logger = Logger.getLogger('AppLifecycleSyncHandler');
  final OfflineSyncService _syncService = OfflineSyncService();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    
    if (state == AppLifecycleState.resumed) {
      _logger.i('App resumed, checking for pending sync...');
      // Trigger sync when app comes to foreground
      _syncService.syncPendingData();
    }
  }

  @override
  Widget build(BuildContext context) {
    return widget.child;
  }
}


import 'package:flutter/material.dart';
import '../services/realtime_service.dart';
import '../utils/constants.dart';
import '../widgets/custom_card.dart';
import '../widgets/loading_indicator.dart';

class RealtimeDebugScreen extends StatefulWidget {
  const RealtimeDebugScreen({super.key});

  @override
  State<RealtimeDebugScreen> createState() => _RealtimeDebugScreenState();
}

class _RealtimeDebugScreenState extends State<RealtimeDebugScreen> {
  final RealtimeService _realtime = RealtimeService();
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    () async {
      await _realtime.initialize();
      if (mounted) {
        setState(() {
          _ready = true;
        });
      }
    }();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Realtime Debug')),
      body: Container(
        decoration: BoxDecoration(
          image: DecorationImage(
            image: AssetImage(AppConstants.coverPath),
            fit: BoxFit.cover,
            colorFilter: ColorFilter.mode(
              Colors.black.withAlpha(160),
              BlendMode.darken,
            ),
          ),
        ),
        child: !_ready
            ? const Center(child: LoadingIndicator(message: 'Starting realtime...'))
            : SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    _buildStreamCard(
                      title: 'Users',
                      stream: _realtime.usersStream(),
                    ),
                    const SizedBox(height: 16),
                    _buildStreamCard(
                      title: 'Items',
                      stream: _realtime.itemsStream(),
                    ),
                    const SizedBox(height: 16),
                    _buildStreamCard(
                      title: 'User Requests',
                      stream: _realtime.userRequestsStream(),
                    ),
                    const SizedBox(height: 16),
                    _buildStreamCard(
                      title: 'System Logs',
                      stream: _realtime.systemLogsStream(),
                    ),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _buildStreamCard({
    required String title,
    required Stream<List<Map<String, dynamic>>> stream,
  }) {
    return CustomCard(
      useGlassmorphism: true,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            StreamBuilder<List<Map<String, dynamic>>>(
              stream: stream,
              builder: (context, snapshot) {
                final data = snapshot.data ?? const [];
                return Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: AppConstants.primaryColor.withValues(alpha: 0.3),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        'Count: ${data.length}',
                        style: const TextStyle(color: Colors.white),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      snapshot.connectionState == ConnectionState.waiting
                          ? 'Connecting...'
                          : 'Live',
                      style: const TextStyle(color: Colors.white70),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

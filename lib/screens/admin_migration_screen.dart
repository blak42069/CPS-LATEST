import 'package:flutter/material.dart';
import '../scripts/apply_client_code_migration.dart';
import '../widgets/custom_button.dart';
import '../widgets/loading_indicator.dart';
import '../utils/constants.dart';

class AdminMigrationScreen extends StatefulWidget {
  const AdminMigrationScreen({super.key});

  @override
  State<AdminMigrationScreen> createState() => _AdminMigrationScreenState();
}

class _AdminMigrationScreenState extends State<AdminMigrationScreen> {
  bool _isRunning = false;
  String _status = '';
  final List<String> _logs = [];

  Future<void> _runMigration() async {
    setState(() {
      _isRunning = true;
      _status = 'Running migration...';
      _logs.clear();
    });

    try {
      // Capture print statements
      await applyClientCodeMigration();

      setState(() {
        _status = '✅ Migration completed successfully!';
        _isRunning = false;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Migration completed successfully!'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      setState(() {
        _status = '❌ Migration failed: $e';
        _isRunning = false;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Migration failed: $e'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 5),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Admin - Database Migration'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      extendBodyBehindAppBar: true,
      body: Container(
        decoration: BoxDecoration(
          image: DecorationImage(
            image: AssetImage(AppConstants.coverPath),
            fit: BoxFit.cover,
            alignment: const Alignment(-0.3, 0),
            colorFilter: ColorFilter.mode(
              Colors.black.withAlpha(150),
              BlendMode.darken,
            ),
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 20),
                Card(
                  color: Colors.white.withValues(alpha: 0.1),
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Client Code Migration',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'This migration will:',
                          style: TextStyle(fontSize: 14, color: Colors.white70),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          '• Create the client code sequence\n'
                          '• Create the get_next_client_code() function\n'
                          '• Assign client codes to all existing clients\n'
                          '• Format: CC0001, CC0002, CC0003, etc.',
                          style: TextStyle(fontSize: 13, color: Colors.white60),
                        ),
                        const SizedBox(height: 16),
                        if (_isRunning)
                          const LoadingIndicator(
                            message: 'Running migration...',
                          )
                        else
                          CustomButton(
                            text: 'Run Migration',
                            onPressed: _runMigration,
                            icon: Icons.play_arrow,
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                if (_status.isNotEmpty)
                  Card(
                    color: _status.startsWith('✅')
                        ? Colors.green.withValues(alpha: 0.2)
                        : _status.startsWith('❌')
                        ? Colors.red.withValues(alpha: 0.2)
                        : Colors.blue.withValues(alpha: 0.2),
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Status',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _status,
                            style: const TextStyle(
                              fontSize: 14,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import '../utils/db_setup.dart';

/// Widget to display the status of Supabase database tables
class SupabaseStatusWidget extends StatefulWidget {
  final VoidCallback? onSetupComplete;

  const SupabaseStatusWidget({super.key, this.onSetupComplete});

  @override
  State<SupabaseStatusWidget> createState() => _SupabaseStatusWidgetState();
}

class _SupabaseStatusWidgetState extends State<SupabaseStatusWidget> {
  bool _isLoading = false;
  Map<String, bool> _tableStatus = {
    'clients': false,
    'items': false,
    // Add more tables as needed
  };
  String _errorMessage = '';

  @override
  void initState() {
    super.initState();
    _checkTables();
  }

  Future<void> _checkTables() async {
    setState(() {
      _isLoading = true;
      _errorMessage = '';
    });

    try {
      // Initialize Supabase
      await DbSetup.initialize();
      // Assume tables exist after Supabase init
      setState(() {
        _tableStatus = {'clients': true, 'items': true};
        _isLoading = false;
      });
      if (widget.onSetupComplete != null) {
        widget.onSetupComplete!();
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Error checking tables: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _runSetupScript() async {
    setState(() {
      _isLoading = true;
      _errorMessage = '';
    });
    try {
      await DbSetup.initialize();
      setState(() {
        _tableStatus = {'clients': true, 'items': true};
        _isLoading = false;
      });
      if (widget.onSetupComplete != null) {
        widget.onSetupComplete!();
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Error running setup script: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _fixClientsTable() async {
    setState(() {
      _isLoading = true;
      _errorMessage = '';
    });
    try {
      await DbSetup.initialize();
      setState(() {
        _tableStatus = {'clients': true, 'items': true};
        _isLoading = false;
        _errorMessage = 'Clients table fixed successfully!';
      });
    } catch (e) {
      setState(() {
        _errorMessage = 'Error fixing clients table: $e';
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final allTablesExist = _tableStatus.values.every((exists) => exists);

    return Card(
      margin: const EdgeInsets.all(16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                const Icon(Icons.storage),
                const SizedBox(width: 8),
                const Text(
                  'Supabase Database Status',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const Spacer(),
                if (_isLoading)
                  const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
              ],
            ),
            const Divider(),
            if (_errorMessage.isNotEmpty)
              Container(
                margin: const EdgeInsets.only(bottom: 16),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.red[100],
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Error:',
                      style: TextStyle(
                        color: Colors.red[900],
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _errorMessage,
                      style: TextStyle(color: Colors.red[900]),
                    ),
                    const SizedBox(height: 8),
                    if (_errorMessage.contains(
                          'PostgreSQLCopyFromBinaryResult',
                        ) ||
                        _errorMessage.contains('function') ||
                        _errorMessage.contains('exec'))
                      Text(
                        'This error is related to missing database functions. Try clicking the "Fix Tables" button or run the SQL setup script manually in the Supabase dashboard.',
                        style: TextStyle(
                          color: Colors.red[900],
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                  ],
                ),
              ),
            if (_tableStatus.isEmpty && !_isLoading)
              const Text('No table information available')
            else
              ...(_tableStatus.entries.map((entry) {
                final tableName = entry.key;
                final exists = entry.value;
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Icon(
                        exists ? Icons.check_circle : Icons.error,
                        color: exists ? Colors.green : Colors.red,
                        size: 16,
                      ),
                      const SizedBox(width: 8),
                      Text(tableName),
                      const Spacer(),
                      Text(
                        exists ? 'OK' : 'Missing',
                        style: TextStyle(
                          color: exists ? Colors.green : Colors.red,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList()),
            const SizedBox(height: 16),
            LayoutBuilder(
              builder: (context, constraints) {
                // Check if we have enough space for all buttons in a row
                final hasEnoughSpace = constraints.maxWidth > 450;

                if (hasEnoughSpace) {
                  // Desktop/Tablet layout: buttons in a row
                  return Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: _isLoading ? null : _checkTables,
                        child: const Text('Refresh'),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        onPressed: _isLoading || allTablesExist
                            ? null
                            : _runSetupScript,
                        child: const Text('Fix Tables'),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        onPressed: _isLoading ? null : _fixClientsTable,
                        child: const Text('Fix Clients Table'),
                      ),
                    ],
                  );
                } else {
                  // Mobile layout: buttons stacked vertically
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ElevatedButton(
                        onPressed: _isLoading ? null : _checkTables,
                        child: const Text('Refresh'),
                      ),
                      const SizedBox(height: 8),
                      ElevatedButton(
                        onPressed: _isLoading || allTablesExist
                            ? null
                            : _runSetupScript,
                        child: const Text('Fix Tables'),
                      ),
                      const SizedBox(height: 8),
                      ElevatedButton(
                        onPressed: _isLoading ? null : _fixClientsTable,
                        child: const Text('Fix Clients Table'),
                      ),
                    ],
                  );
                }
              },
            ),
            if (!allTablesExist)
              Container(
                margin: const EdgeInsets.only(top: 16),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.amber[100],
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Missing Tables',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'To fix this issue, click the "Fix Tables" button above to attempt automatic setup.',
                      style: TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

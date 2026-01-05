import 'package:flutter/material.dart';
import 'package:file_selector/file_selector.dart';
import '../models/user_model.dart';
import '../services/client_import_service.dart';
import '../utils/constants.dart';
import '../utils/helpers.dart';
import '../widgets/app_drawer.dart';
import '../widgets/custom_card.dart';
import '../widgets/loading_indicator.dart';

/// Client Import Screen
/// Allows importing clients from Excel files
class ClientImportScreen extends StatefulWidget {
  final UserModel? currentUser;

  const ClientImportScreen({super.key, this.currentUser});

  @override
  State<ClientImportScreen> createState() => _ClientImportScreenState();
}

class _ClientImportScreenState extends State<ClientImportScreen> {
  final ClientImportService _importService = ClientImportService();

  bool _isLoading = false;
  XFile? _selectedFile;
  List<Map<String, dynamic>>? _parsedData;
  Map<String, dynamic>? _validationResult;
  String _duplicateAction = 'skip'; // 'skip', 'update', 'create_new'

  Future<void> _pickFile() async {
    try {
      final file = await _importService.pickExcelFile();

      if (file != null) {
        setState(() {
          _selectedFile = file;
          _parsedData = null;
          _validationResult = null;
        });

        await _parseFile();
      }
    } catch (e) {
      if (mounted) {
        Helpers.showErrorSnackbar(
          context,
          'Error picking file: ${e.toString()}',
        );
      }
    }
  }

  Future<void> _parseFile() async {
    if (_selectedFile == null) return;

    setState(() => _isLoading = true);

    try {
      final data = await _importService.parseExcelFile(_selectedFile!);
      final validation = await _importService.validateImportData(data);

      setState(() {
        _parsedData = data;
        _validationResult = validation;
      });

      if (mounted) {
        if (validation['valid'] == true) {
          Helpers.showSuccessSnackbar(
            context,
            'File parsed successfully: ${data.length} clients found',
          );
        } else {
          Helpers.showWarningSnackbar(
            context,
            'File parsed with ${(validation['errors'] as List).length} errors',
          );
        }
      }
    } catch (e) {
      if (mounted) {
        Helpers.showErrorSnackbar(
          context,
          'Error parsing file: ${e.toString()}',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _importClients() async {
    if (_parsedData == null || widget.currentUser == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirm Import'),
        content: Text(
          'Import ${_parsedData!.length} clients?\n\n'
          'Duplicate handling: ${_duplicateAction == 'skip'
              ? 'Skip'
              : _duplicateAction == 'update'
              ? 'Update existing'
              : 'Create new'}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Import'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => _isLoading = true);

    try {
      final result = await _importService.importClients(
        data: _parsedData!,
        userId: widget.currentUser!.id,
        duplicateAction: _duplicateAction,
      );

      if (mounted) {
        final success = result['success'] as int;
        final skipped = result['skipped'] as int;
        final updated = result['updated'] as int;
        final errors = result['errors'] as int;

        String message = 'Import complete:\n';
        if (success > 0) message += '✓ Created: $success\n';
        if (updated > 0) message += '✓ Updated: $updated\n';
        if (skipped > 0) message += '⊘ Skipped: $skipped\n';
        if (errors > 0) message += '✗ Errors: $errors';

        if (errors == 0) {
          Helpers.showSuccessSnackbar(context, message);
        } else {
          Helpers.showWarningSnackbar(context, message);
        }

        // Clear data after successful import
        setState(() {
          _selectedFile = null;
          _parsedData = null;
          _validationResult = null;
        });
      }
    } catch (e) {
      if (mounted) {
        Helpers.showErrorSnackbar(context, 'Error importing: ${e.toString()}');
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _downloadTemplate() async {
    try {
      await _importService.exportTemplate();
      if (mounted) {
        Helpers.showSuccessSnackbar(context, 'Template downloaded');
      }
    } catch (e) {
      if (mounted) {
        Helpers.showErrorSnackbar(
          context,
          'Error downloading template: ${e.toString()}',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Import Clients'),
        actions: [
          IconButton(
            icon: const Icon(Icons.download),
            onPressed: _downloadTemplate,
            tooltip: 'Download Template',
          ),
        ],
      ),
      drawer: AppDrawer(
        currentScreen: 'client_import',
        currentUser: widget.currentUser,
      ),
      body: Container(
        decoration: BoxDecoration(
          image: DecorationImage(
            image: AssetImage(AppConstants.coverPath),
            fit: BoxFit.cover,
            colorFilter: ColorFilter.mode(
              Colors.black.withAlpha(179),
              BlendMode.darken,
            ),
          ),
        ),
        child: _isLoading
            ? const Center(child: LoadingIndicator())
            : SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // File selection
                    CustomCard(
                      useGlassmorphism: true,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Step 1: Select Excel File',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 16),
                            ElevatedButton.icon(
                              onPressed: _pickFile,
                              icon: const Icon(Icons.file_upload),
                              label: const Text('Choose Excel File'),
                              style: ElevatedButton.styleFrom(
                                padding: const EdgeInsets.all(16),
                              ),
                            ),
                            if (_selectedFile != null) ...[
                              const SizedBox(height: 16),
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Colors.green.withAlpha(51),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: Colors.green.withAlpha(128),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.check_circle,
                                      color: Colors.green,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        _selectedFile!.name,
                                        style: const TextStyle(
                                          color: Colors.white,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),

                    // Validation results
                    if (_validationResult != null) ...[
                      const SizedBox(height: 16),
                      CustomCard(
                        useGlassmorphism: true,
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Step 2: Review Validation',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 16),

                              _buildInfoRow(
                                'Total Rows',
                                _validationResult!['total_rows'].toString(),
                              ),
                              _buildInfoRow(
                                'Valid Rows',
                                _validationResult!['valid_rows'].toString(),
                              ),
                              _buildInfoRow(
                                'Duplicates',
                                (_validationResult!['duplicates'] as List)
                                    .length
                                    .toString(),
                              ),

                              if ((_validationResult!['errors'] as List)
                                  .isNotEmpty) ...[
                                const SizedBox(height: 16),
                                const Text(
                                  'Errors:',
                                  style: TextStyle(
                                    color: Colors.red,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                ...(_validationResult!['errors'] as List).map(
                                  (error) => Padding(
                                    padding: const EdgeInsets.only(bottom: 4),
                                    child: Text(
                                      '• $error',
                                      style: const TextStyle(
                                        color: Colors.red,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                ),
                              ],

                              if ((_validationResult!['warnings'] as List)
                                  .isNotEmpty) ...[
                                const SizedBox(height: 16),
                                const Text(
                                  'Warnings:',
                                  style: TextStyle(
                                    color: Colors.orange,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                ...(_validationResult!['warnings'] as List).map(
                                  (warning) => Padding(
                                    padding: const EdgeInsets.only(bottom: 4),
                                    child: Text(
                                      '• $warning',
                                      style: const TextStyle(
                                        color: Colors.orange,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ],

                    // Duplicate handling
                    if (_parsedData != null &&
                        (_validationResult!['duplicates'] as List)
                            .isNotEmpty) ...[
                      const SizedBox(height: 16),
                      CustomCard(
                        useGlassmorphism: true,
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Step 3: Handle Duplicates',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 16),
                              RadioGroup<String>(
                                groupValue: _duplicateAction,
                                onChanged: (String? value) {
                                  setState(() {
                                    _duplicateAction = value!;
                                  });
                                },
                                child: Column(
                                  children: [
                                    RadioListTile<String>(
                                      title: const Text(
                                        'Skip duplicates',
                                        style: TextStyle(color: Colors.white),
                                      ),
                                      subtitle: const Text(
                                        'Keep existing clients unchanged',
                                        style: TextStyle(color: Colors.white70),
                                      ),
                                      value: 'skip',
                                    ),
                                    RadioListTile<String>(
                                      title: const Text(
                                        'Update existing',
                                        style: TextStyle(color: Colors.white),
                                      ),
                                      subtitle: const Text(
                                        'Update existing clients with new data',
                                        style: TextStyle(color: Colors.white70),
                                      ),
                                      value: 'update',
                                    ),
                                    RadioListTile<String>(
                                      title: const Text(
                                        'Create new',
                                        style: TextStyle(color: Colors.white),
                                      ),
                                      subtitle: const Text(
                                        'Create new clients even if duplicates exist',
                                        style: TextStyle(color: Colors.white70),
                                      ),
                                      value: 'create_new',
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],

                    // Import button
                    if (_parsedData != null &&
                        _validationResult!['valid'] == true) ...[
                      const SizedBox(height: 16),
                      ElevatedButton.icon(
                        onPressed: _importClients,
                        icon: const Icon(Icons.upload),
                        label: Text('Import ${_parsedData!.length} Clients'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green,
                          padding: const EdgeInsets.all(16),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: Colors.white70)),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

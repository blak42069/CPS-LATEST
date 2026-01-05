import 'package:flutter/material.dart';
import '../models/document_template_model.dart';
import '../models/user_model.dart';
import '../services/document_template_service.dart';
import '../services/special_access_service.dart';
import '../utils/constants.dart';
import '../utils/helpers.dart';
import '../widgets/app_drawer.dart';
import '../widgets/custom_card.dart';
import '../widgets/loading_indicator.dart';
import '../widgets/template_editor_dialog.dart';

/// Document Template Management Screen
/// Only accessible by Super Admins
class DocumentTemplateManagementScreen extends StatefulWidget {
  final UserModel? currentUser;

  const DocumentTemplateManagementScreen({super.key, this.currentUser});

  @override
  State<DocumentTemplateManagementScreen> createState() =>
      _DocumentTemplateManagementScreenState();
}

class _DocumentTemplateManagementScreenState
    extends State<DocumentTemplateManagementScreen>
    with SingleTickerProviderStateMixin {
  final DocumentTemplateService _templateService = DocumentTemplateService();
  final SpecialAccessService _accessService = SpecialAccessService();

  late TabController _tabController;
  bool _isLoading = true;
  List<DocumentTemplateModel> _quoteTemplates = [];
  List<DocumentTemplateModel> _invoiceTemplates = [];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _checkAccessAndLoadTemplates();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _checkAccessAndLoadTemplates() async {
    setState(() => _isLoading = true);

    try {
      final isSuperAdmin = await _accessService.isSuperAdmin();

      if (!isSuperAdmin) {
        if (mounted) {
          Helpers.showErrorSnackbar(context, 'Access denied: Super Admin only');
          Navigator.pop(context);
        }
        return;
      }

      await _loadTemplates();
    } catch (e) {
      if (mounted) {
        Helpers.showErrorSnackbar(context, 'Error: ${e.toString()}');
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _loadTemplates() async {
    try {
      final allTemplates = await _templateService.getAllTemplates();

      setState(() {
        _quoteTemplates = allTemplates
            .where((t) => t.templateType == 'quote')
            .toList();
        _invoiceTemplates = allTemplates
            .where((t) => t.templateType == 'invoice')
            .toList();
      });
    } catch (e) {
      if (mounted) {
        Helpers.showErrorSnackbar(
          context,
          'Error loading templates: ${e.toString()}',
        );
      }
    }
  }

  Future<void> _toggleTemplateStatus(DocumentTemplateModel template) async {
    try {
      await _templateService.toggleTemplateStatus(
        template.id,
        !template.isActive,
      );
      await _loadTemplates();
      if (mounted) {
        Helpers.showSuccessSnackbar(
          context,
          'Template ${template.isActive ? 'deactivated' : 'activated'}',
        );
      }
    } catch (e) {
      if (mounted) {
        Helpers.showErrorSnackbar(context, 'Error: ${e.toString()}');
      }
    }
  }

  Future<void> _deleteTemplate(DocumentTemplateModel template) async {
    if (template.isSystemTemplate) {
      Helpers.showErrorSnackbar(context, 'System templates cannot be deleted');
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Template'),
        content: Text('Are you sure you want to delete "${template.name}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await _templateService.deleteTemplate(template.id);
        await _loadTemplates();
        if (mounted) {
          Helpers.showSuccessSnackbar(context, 'Template deleted');
        }
      } catch (e) {
        if (mounted) {
          Helpers.showErrorSnackbar(context, 'Error: ${e.toString()}');
        }
      }
    }
  }

  void _createTemplate(String templateType) {
    _showTemplateEditor(null, templateType);
  }

  void _editTemplate(DocumentTemplateModel template) {
    if (template.isSystemTemplate) {
      Helpers.showErrorSnackbar(context, 'System templates cannot be edited');
      return;
    }
    _showTemplateEditor(template, template.templateType);
  }

  void _showTemplateEditor(
    DocumentTemplateModel? template,
    String templateType,
  ) {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => TemplateEditorDialog(
        template: template,
        templateType: templateType,
        currentUser: widget.currentUser!,
        onSave: () async {
          await _loadTemplates();
          if (mounted) {
            Helpers.showSuccessSnackbar(
              this.context,
              template == null ? 'Template created' : 'Template updated',
            );
          }
        },
      ),
    );
  }

  Future<void> _duplicateTemplate(DocumentTemplateModel template) async {
    final nameController = TextEditingController(
      text: '${template.name} (Copy)',
    );

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Duplicate Template'),
        content: TextField(
          controller: nameController,
          decoration: const InputDecoration(
            labelText: 'New Template Name',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Duplicate'),
          ),
        ],
      ),
    );

    if (confirmed == true && nameController.text.isNotEmpty) {
      try {
        await _templateService.duplicateTemplate(
          template.id,
          nameController.text,
          widget.currentUser!.id,
        );
        await _loadTemplates();
        if (mounted) {
          Helpers.showSuccessSnackbar(context, 'Template duplicated');
        }
      } catch (e) {
        if (mounted) {
          Helpers.showErrorSnackbar(context, 'Error: ${e.toString()}');
        }
      }
    }
  }

  void _showTemplateDetails(DocumentTemplateModel template) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(template.name),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildDetailRow('Type', template.templateType.toUpperCase()),
              _buildDetailRow(
                'Status',
                template.isActive ? 'Active' : 'Inactive',
              ),
              _buildDetailRow(
                'System Template',
                template.isSystemTemplate ? 'Yes' : 'No',
              ),
              if (template.description.isNotEmpty)
                _buildDetailRow('Description', template.description),
              if (template.termsAndConditions != null)
                _buildDetailRow(
                  'Terms & Conditions',
                  template.termsAndConditions!,
                ),
              if (template.notesSection != null)
                _buildDetailRow('Notes', template.notesSection!),
              _buildDetailRow(
                'Show Company Details',
                template.showCompanyDetails ? 'Yes' : 'No',
              ),
              _buildDetailRow(
                'Show Client Details',
                template.showClientDetails ? 'Yes' : 'No',
              ),
              _buildDetailRow(
                'Show Item Images',
                template.showItemImages ? 'Yes' : 'No',
              ),
              _buildDetailRow(
                'Show Item Codes',
                template.showItemCodes ? 'Yes' : 'No',
              ),
              if (template.logoPosition != null)
                _buildDetailRow(
                  'Logo Position',
                  template.logoPosition!.toUpperCase(),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 140,
            child: Text(
              '$label:',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }

  Widget _buildTemplateCard(DocumentTemplateModel template) {
    return CustomCard(
      useGlassmorphism: true,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              template.name,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (template.isSystemTemplate)
                            Container(
                              margin: const EdgeInsets.only(left: 8),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.blue,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: const Text(
                                'SYSTEM',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          Container(
                            margin: const EdgeInsets.only(left: 8),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: template.isActive
                                  ? Colors.green
                                  : Colors.grey,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              template.isActive ? 'ACTIVE' : 'INACTIVE',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (template.description.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          template.description,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 13,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ElevatedButton.icon(
                  onPressed: () => _showTemplateDetails(template),
                  icon: const Icon(Icons.visibility, size: 16),
                  label: const Text('View'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                  ),
                ),
                if (!template.isSystemTemplate)
                  ElevatedButton.icon(
                    onPressed: () => _editTemplate(template),
                    icon: const Icon(Icons.edit, size: 16),
                    label: const Text('Edit'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.purple,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                    ),
                  ),
                ElevatedButton.icon(
                  onPressed: () => _duplicateTemplate(template),
                  icon: const Icon(Icons.copy, size: 16),
                  label: const Text('Duplicate'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.orange,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: () => _toggleTemplateStatus(template),
                  icon: Icon(
                    template.isActive ? Icons.toggle_on : Icons.toggle_off,
                    size: 16,
                  ),
                  label: Text(template.isActive ? 'Deactivate' : 'Activate'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: template.isActive
                        ? Colors.amber
                        : Colors.green,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                  ),
                ),
                if (!template.isSystemTemplate)
                  ElevatedButton.icon(
                    onPressed: () => _deleteTemplate(template),
                    icon: const Icon(Icons.delete, size: 16),
                    label: const Text('Delete'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTemplateList(List<DocumentTemplateModel> templates) {
    if (templates.isEmpty) {
      return const Center(
        child: Text(
          'No templates found',
          style: TextStyle(color: Colors.white70, fontSize: 16),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: templates.length,
      itemBuilder: (context, index) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: _buildTemplateCard(templates[index]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Document Templates'),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Quote Templates'),
            Tab(text: 'Invoice Templates'),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: () => _createTemplate(
              _tabController.index == 0 ? 'quote' : 'invoice',
            ),
            tooltip: 'Create Template',
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadTemplates,
            tooltip: 'Refresh',
          ),
        ],
      ),
      drawer: AppDrawer(
        currentScreen: 'document_templates',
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
            : TabBarView(
                controller: _tabController,
                children: [
                  _buildTemplateList(_quoteTemplates),
                  _buildTemplateList(_invoiceTemplates),
                ],
              ),
      ),
    );
  }
}

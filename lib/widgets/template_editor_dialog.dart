import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../models/document_template_model.dart';
import '../models/user_model.dart';
import '../services/document_template_service.dart';
import '../utils/helpers.dart';

/// Template Editor Dialog for creating/editing document templates
class TemplateEditorDialog extends StatefulWidget {
  final DocumentTemplateModel? template;
  final String templateType;
  final UserModel currentUser;
  final VoidCallback onSave;

  const TemplateEditorDialog({
    super.key,
    this.template,
    required this.templateType,
    required this.currentUser,
    required this.onSave,
  });

  @override
  State<TemplateEditorDialog> createState() => _TemplateEditorDialogState();
}

class _TemplateEditorDialogState extends State<TemplateEditorDialog>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final DocumentTemplateService _templateService = DocumentTemplateService();

  late TabController _tabController;
  late TextEditingController _nameController;
  late TextEditingController _descriptionController;
  late TextEditingController _headerHtmlController;
  late TextEditingController _footerHtmlController;
  late TextEditingController _termsController;
  late TextEditingController _notesController;

  String _logoPosition = 'left';
  bool _showCompanyDetails = true;
  bool _showClientDetails = true;
  bool _showItemImages = false;
  bool _showItemCodes = true;
  bool _isActive = true;
  bool _isSaving = false;

  // Styling options
  Color _primaryColor = Colors.orange;
  Color _secondaryColor = Colors.blue;
  String _fontFamily = 'Helvetica';
  double _fontSize = 12.0;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _initializeControllers();
  }

  void _initializeControllers() {
    final template = widget.template;

    _nameController = TextEditingController(text: template?.name ?? '');
    _descriptionController = TextEditingController(
      text: template?.description ?? '',
    );
    _headerHtmlController = TextEditingController(
      text: template?.headerHtml ?? '',
    );
    _footerHtmlController = TextEditingController(
      text: template?.footerHtml ?? '',
    );
    _termsController = TextEditingController(
      text: template?.termsAndConditions ?? '',
    );
    _notesController = TextEditingController(
      text: template?.notesSection ?? '',
    );

    if (template != null) {
      _logoPosition = template.logoPosition ?? 'left';
      _showCompanyDetails = template.showCompanyDetails;
      _showClientDetails = template.showClientDetails;
      _showItemImages = template.showItemImages;
      _showItemCodes = template.showItemCodes;
      _isActive = template.isActive;

      // Load styling if available
      if (template.styling != null) {
        final styling = template.styling!;
        if (styling['primaryColor'] != null) {
          _primaryColor = Color(styling['primaryColor'] as int);
        }
        if (styling['secondaryColor'] != null) {
          _secondaryColor = Color(styling['secondaryColor'] as int);
        }
        if (styling['fontFamily'] != null) {
          _fontFamily = styling['fontFamily'] as String;
        }
        if (styling['fontSize'] != null) {
          _fontSize = (styling['fontSize'] as num).toDouble();
        }
      }
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    _nameController.dispose();
    _descriptionController.dispose();
    _headerHtmlController.dispose();
    _footerHtmlController.dispose();
    _termsController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _insertVariable(TextEditingController controller, String variable) {
    final text = controller.text;
    final selection = controller.selection;
    final newText = text.replaceRange(
      selection.start,
      selection.end,
      '{{$variable}}',
    );
    controller.text = newText;
    controller.selection = TextSelection.collapsed(
      offset: selection.start + variable.length + 4,
    );
  }

  void _showPreview() {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Template Preview'),
        content: SizedBox(
          width: 600,
          height: 500,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_headerHtmlController.text.isNotEmpty) ...[
                  const Text(
                    'Header Section:',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.grey[100],
                      border: Border.all(color: Colors.grey),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      _replaceVariablesWithSample(_headerHtmlController.text),
                      style: TextStyle(
                        fontFamily: _fontFamily,
                        fontSize: _fontSize,
                        color: _primaryColor,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                const Text(
                  'Document Body:',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.grey[100],
                    border: Border.all(color: Colors.grey),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_showCompanyDetails)
                        Text(
                          'Company: Canyon Protection Services',
                          style: TextStyle(fontSize: _fontSize),
                        ),
                      if (_showClientDetails)
                        Text(
                          'Client: Sample Client Ltd',
                          style: TextStyle(fontSize: _fontSize),
                        ),
                      const SizedBox(height: 8),
                      Text(
                        'Items will appear here',
                        style: TextStyle(
                          fontSize: _fontSize,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                if (_termsController.text.isNotEmpty) ...[
                  const Text(
                    'Terms & Conditions:',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.grey[100],
                      border: Border.all(color: Colors.grey),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      _replaceVariablesWithSample(_termsController.text),
                      style: TextStyle(fontSize: _fontSize),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                if (_notesController.text.isNotEmpty) ...[
                  const Text(
                    'Notes:',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.grey[100],
                      border: Border.all(color: Colors.grey),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      _replaceVariablesWithSample(_notesController.text),
                      style: TextStyle(fontSize: _fontSize),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                if (_footerHtmlController.text.isNotEmpty) ...[
                  const Text(
                    'Footer Section:',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.grey[100],
                      border: Border.all(color: Colors.grey),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      _replaceVariablesWithSample(_footerHtmlController.text),
                      style: TextStyle(
                        fontFamily: _fontFamily,
                        fontSize: _fontSize,
                        color: _secondaryColor,
                      ),
                    ),
                  ),
                ],
              ],
            ),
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

  String _replaceVariablesWithSample(String text) {
    return text
        .replaceAll('{{company_name}}', 'Canyon Protection Services (Pty) Ltd')
        .replaceAll('{{company_email}}', 'info@cprotections.co.za')
        .replaceAll('{{company_phone}}', '+27 11 123 4567')
        .replaceAll('{{company_address}}', '123 Business Street, Johannesburg')
        .replaceAll('{{company_registration}}', '2024/123456/07')
        .replaceAll('{{company_vat}}', '4123456789')
        .replaceAll('{{document_number}}', 'QT:0042-(15-11-25)_SA0003')
        .replaceAll('{{document_date}}', '15 November 2025')
        .replaceAll(
          '{{document_type}}',
          widget.templateType == 'quote' ? 'Quote' : 'Invoice',
        )
        .replaceAll('{{valid_until}}', '15 December 2025')
        .replaceAll('{{client_name}}', 'Sample Client Ltd')
        .replaceAll('{{client_email}}', 'client@example.com')
        .replaceAll('{{client_phone}}', '+27 11 987 6543')
        .replaceAll('{{client_address}}', '456 Client Avenue, Pretoria')
        .replaceAll('{{subtotal}}', 'R 10,000.00')
        .replaceAll('{{tax_amount}}', 'R 1,500.00')
        .replaceAll('{{total_amount}}', 'R 11,500.00');
  }

  Future<void> _saveTemplate() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);

    try {
      final styling = {
        'primaryColor': _primaryColor.toARGB32(),
        'secondaryColor': _secondaryColor.toARGB32(),
        'fontFamily': _fontFamily,
        'fontSize': _fontSize,
      };

      final template = DocumentTemplateModel(
        id: widget.template?.id ?? const Uuid().v4(),
        name: _nameController.text.trim(),
        description: _descriptionController.text.trim(),
        templateType: widget.templateType,
        isSystemTemplate: false,
        isActive: _isActive,
        headerHtml: _headerHtmlController.text.trim().isEmpty
            ? null
            : _headerHtmlController.text.trim(),
        footerHtml: _footerHtmlController.text.trim().isEmpty
            ? null
            : _footerHtmlController.text.trim(),
        termsAndConditions: _termsController.text.trim().isEmpty
            ? null
            : _termsController.text.trim(),
        notesSection: _notesController.text.trim().isEmpty
            ? null
            : _notesController.text.trim(),
        styling: styling,
        logoPosition: _logoPosition,
        showCompanyDetails: _showCompanyDetails,
        showClientDetails: _showClientDetails,
        showItemImages: _showItemImages,
        showItemCodes: _showItemCodes,
        createdBy: widget.template?.createdBy ?? widget.currentUser.id,
        createdAt: widget.template?.createdAt ?? DateTime.now(),
        updatedAt: DateTime.now(),
      );

      if (widget.template == null) {
        await _templateService.createTemplate(template);
      } else {
        await _templateService.updateTemplate(template);
      }

      widget.onSave();
      if (mounted) {
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        Helpers.showErrorSnackbar(
          context,
          'Error saving template: ${e.toString()}',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  Widget _buildBasicInfoTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextFormField(
            controller: _nameController,
            decoration: const InputDecoration(
              labelText: 'Template Name *',
              border: OutlineInputBorder(),
              filled: true,
            ),
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return 'Please enter a template name';
              }
              return null;
            },
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _descriptionController,
            decoration: const InputDecoration(
              labelText: 'Description',
              border: OutlineInputBorder(),
              filled: true,
            ),
            maxLines: 3,
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            initialValue: _logoPosition,
            decoration: const InputDecoration(
              labelText: 'Logo Position',
              border: OutlineInputBorder(),
              filled: true,
            ),
            items: const [
              DropdownMenuItem(value: 'left', child: Text('Left')),
              DropdownMenuItem(value: 'center', child: Text('Center')),
              DropdownMenuItem(value: 'right', child: Text('Right')),
            ],
            onChanged: (value) {
              if (value != null) {
                setState(() => _logoPosition = value);
              }
            },
          ),
          const SizedBox(height: 24),
          const Text(
            'Display Options',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            title: const Text('Show Company Details'),
            value: _showCompanyDetails,
            onChanged: (value) => setState(() => _showCompanyDetails = value),
          ),
          SwitchListTile(
            title: const Text('Show Client Details'),
            value: _showClientDetails,
            onChanged: (value) => setState(() => _showClientDetails = value),
          ),
          SwitchListTile(
            title: const Text('Show Item Images'),
            value: _showItemImages,
            onChanged: (value) => setState(() => _showItemImages = value),
          ),
          SwitchListTile(
            title: const Text('Show Item Codes'),
            value: _showItemCodes,
            onChanged: (value) => setState(() => _showItemCodes = value),
          ),
          SwitchListTile(
            title: const Text('Active'),
            value: _isActive,
            onChanged: (value) => setState(() => _isActive = value),
          ),
        ],
      ),
    );
  }

  Widget _buildHtmlEditorTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Header HTML',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.help_outline),
                onPressed: () => _showVariableHelper(_headerHtmlController),
                tooltip: 'Insert Variable',
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextFormField(
            controller: _headerHtmlController,
            decoration: const InputDecoration(
              hintText: 'Enter custom HTML for header section',
              border: OutlineInputBorder(),
              filled: true,
            ),
            maxLines: 8,
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Footer HTML',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.help_outline),
                onPressed: () => _showVariableHelper(_footerHtmlController),
                tooltip: 'Insert Variable',
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextFormField(
            controller: _footerHtmlController,
            decoration: const InputDecoration(
              hintText: 'Enter custom HTML for footer section',
              border: OutlineInputBorder(),
              filled: true,
            ),
            maxLines: 8,
          ),
        ],
      ),
    );
  }

  Widget _buildContentTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Terms & Conditions',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.help_outline),
                onPressed: () => _showVariableHelper(_termsController),
                tooltip: 'Insert Variable',
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextFormField(
            controller: _termsController,
            decoration: const InputDecoration(
              hintText: 'Enter terms and conditions',
              border: OutlineInputBorder(),
              filled: true,
            ),
            maxLines: 6,
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Notes Section',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.help_outline),
                onPressed: () => _showVariableHelper(_notesController),
                tooltip: 'Insert Variable',
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextFormField(
            controller: _notesController,
            decoration: const InputDecoration(
              hintText: 'Enter additional notes',
              border: OutlineInputBorder(),
              filled: true,
            ),
            maxLines: 6,
          ),
        ],
      ),
    );
  }

  Widget _buildStylingTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Colors',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          ListTile(
            title: const Text('Primary Color'),
            trailing: Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                color: _primaryColor,
                border: Border.all(color: Colors.grey),
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            onTap: () => _pickColor('primary'),
          ),
          const SizedBox(height: 8),
          ListTile(
            title: const Text('Secondary Color'),
            trailing: Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                color: _secondaryColor,
                border: Border.all(color: Colors.grey),
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            onTap: () => _pickColor('secondary'),
          ),
          const SizedBox(height: 24),
          const Text(
            'Typography',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            initialValue: _fontFamily,
            decoration: const InputDecoration(
              labelText: 'Font Family',
              border: OutlineInputBorder(),
              filled: true,
            ),
            items: const [
              DropdownMenuItem(value: 'Helvetica', child: Text('Helvetica')),
              DropdownMenuItem(
                value: 'Times-Roman',
                child: Text('Times Roman'),
              ),
              DropdownMenuItem(value: 'Courier', child: Text('Courier')),
            ],
            onChanged: (value) {
              if (value != null) {
                setState(() => _fontFamily = value);
              }
            },
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              const Text('Font Size: '),
              Expanded(
                child: Slider(
                  value: _fontSize,
                  min: 8,
                  max: 20,
                  divisions: 12,
                  label: _fontSize.toStringAsFixed(0),
                  onChanged: (value) => setState(() => _fontSize = value),
                ),
              ),
              Text(_fontSize.toStringAsFixed(0)),
            ],
          ),
        ],
      ),
    );
  }

  void _pickColor(String type) {
    final currentColor = type == 'primary' ? _primaryColor : _secondaryColor;

    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          'Select ${type == 'primary' ? 'Primary' : 'Secondary'} Color',
        ),
        content: SingleChildScrollView(
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children:
                [
                  Colors.orange,
                  Colors.blue,
                  Colors.red,
                  Colors.green,
                  Colors.purple,
                  Colors.teal,
                  Colors.amber,
                  Colors.indigo,
                  Colors.pink,
                  Colors.cyan,
                  Colors.lime,
                  Colors.brown,
                ].map((color) {
                  return InkWell(
                    onTap: () {
                      setState(() {
                        if (type == 'primary') {
                          _primaryColor = color;
                        } else {
                          _secondaryColor = color;
                        }
                      });
                      Navigator.pop(context);
                    },
                    child: Container(
                      width: 50,
                      height: 50,
                      decoration: BoxDecoration(
                        color: color,
                        border: Border.all(
                          color: color == currentColor
                              ? Colors.white
                              : Colors.grey,
                          width: color == currentColor ? 3 : 1,
                        ),
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  );
                }).toList(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
  }

  void _showVariableHelper(TextEditingController controller) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Available Variables'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Click a variable to insert it:',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              _buildVariableSection('Company Information', [
                {'var': 'company_name', 'desc': 'Company name'},
                {'var': 'company_email', 'desc': 'Company email'},
                {'var': 'company_phone', 'desc': 'Company phone'},
                {'var': 'company_address', 'desc': 'Company address'},
                {'var': 'company_registration', 'desc': 'Registration number'},
                {'var': 'company_vat', 'desc': 'VAT number'},
              ], controller),
              const Divider(),
              _buildVariableSection('Document Information', [
                {'var': 'document_number', 'desc': 'Document number'},
                {'var': 'document_date', 'desc': 'Document date'},
                {'var': 'document_type', 'desc': 'Quote or Invoice'},
                {'var': 'valid_until', 'desc': 'Valid until date'},
              ], controller),
              const Divider(),
              _buildVariableSection('Client Information', [
                {'var': 'client_name', 'desc': 'Client name'},
                {'var': 'client_email', 'desc': 'Client email'},
                {'var': 'client_phone', 'desc': 'Client phone'},
                {'var': 'client_address', 'desc': 'Client address'},
              ], controller),
              const Divider(),
              _buildVariableSection('Totals', [
                {'var': 'subtotal', 'desc': 'Subtotal amount'},
                {'var': 'tax_amount', 'desc': 'Tax amount'},
                {'var': 'total_amount', 'desc': 'Total amount'},
              ], controller),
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

  Widget _buildVariableSection(
    String title,
    List<Map<String, String>> variables,
    TextEditingController controller,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
        ),
        const SizedBox(height: 8),
        ...variables.map((v) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: InkWell(
              onTap: () {
                _insertVariable(controller, v['var']!);
                Navigator.pop(context);
              },
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.grey[200],
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '{{${v['var']}}}',
                            style: const TextStyle(
                              fontFamily: 'monospace',
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            v['desc']!,
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.grey,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.add_circle_outline, size: 20),
                  ],
                ),
              ),
            ),
          );
        }),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.grey[900],
      child: Container(
        width: 800,
        height: 700,
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              Row(
                children: [
                  Icon(Icons.description, color: Colors.orange, size: 28),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      widget.template == null
                          ? 'Create Template'
                          : 'Edit Template',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              TabBar(
                controller: _tabController,
                tabs: const [
                  Tab(text: 'Basic Info'),
                  Tab(text: 'HTML Editor'),
                  Tab(text: 'Content'),
                  Tab(text: 'Styling'),
                ],
              ),
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    _buildBasicInfoTab(),
                    _buildHtmlEditorTab(),
                    _buildContentTab(),
                    _buildStylingTab(),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: _isSaving ? null : () => Navigator.pop(context),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    onPressed: _isSaving ? null : _showPreview,
                    icon: const Icon(Icons.preview),
                    label: const Text('Preview'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 12,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    onPressed: _isSaving ? null : _saveTemplate,
                    icon: _isSaving
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.save),
                    label: Text(_isSaving ? 'Saving...' : 'Save Template'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.orange,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

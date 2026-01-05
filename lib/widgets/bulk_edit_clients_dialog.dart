import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/bulk_edit_service.dart';
import '../utils/helpers.dart';

/// Dialog for bulk editing clients
class BulkEditClientsDialog extends StatefulWidget {
  final List<String> clientIds;

  const BulkEditClientsDialog({super.key, required this.clientIds});

  @override
  State<BulkEditClientsDialog> createState() => _BulkEditClientsDialogState();
}

class _BulkEditClientsDialogState extends State<BulkEditClientsDialog> {
  final BulkEditService _bulkEditService = BulkEditService();
  final _formKey = GlobalKey<FormState>();

  final TextEditingController _contactPersonController =
      TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _addressController = TextEditingController();
  final TextEditingController _cityController = TextEditingController();
  final TextEditingController _provinceController = TextEditingController();
  final TextEditingController _postalCodeController = TextEditingController();
  final TextEditingController _creditLimitController = TextEditingController();

  bool? _isActive;
  bool? _creditLimitEnabled;
  bool _isLoading = false;

  @override
  void dispose() {
    _contactPersonController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _cityController.dispose();
    _provinceController.dispose();
    _postalCodeController.dispose();
    _creditLimitController.dispose();
    super.dispose();
  }

  Future<void> _applyBulkEdit() async {
    if (!_formKey.currentState!.validate()) return;

    // Check if any changes were made
    if (_contactPersonController.text.isEmpty &&
        _emailController.text.isEmpty &&
        _phoneController.text.isEmpty &&
        _addressController.text.isEmpty &&
        _cityController.text.isEmpty &&
        _provinceController.text.isEmpty &&
        _postalCodeController.text.isEmpty &&
        _creditLimitController.text.isEmpty &&
        _isActive == null &&
        _creditLimitEnabled == null) {
      Helpers.showErrorSnackbar(context, 'No changes selected');
      return;
    }

    setState(() => _isLoading = true);

    try {
      double? creditLimit;
      if (_creditLimitController.text.isNotEmpty) {
        creditLimit = double.tryParse(_creditLimitController.text);
        if (creditLimit == null) {
          Helpers.showErrorSnackbar(context, 'Invalid credit limit value');
          setState(() => _isLoading = false);
          return;
        }
      }

      final result = await _bulkEditService.bulkEditClients(
        clientIds: widget.clientIds,
        contactPerson: _contactPersonController.text.isEmpty
            ? null
            : _contactPersonController.text,
        email: _emailController.text.isEmpty ? null : _emailController.text,
        phone: _phoneController.text.isEmpty ? null : _phoneController.text,
        address: _addressController.text.isEmpty
            ? null
            : _addressController.text,
        city: _cityController.text.isEmpty ? null : _cityController.text,
        province: _provinceController.text.isEmpty
            ? null
            : _provinceController.text,
        postalCode: _postalCodeController.text.isEmpty
            ? null
            : _postalCodeController.text,
        creditLimit: creditLimit,
        creditLimitEnabled: _creditLimitEnabled,
        isActive: _isActive,
      );

      if (mounted) {
        final success = result['success'] as int;
        final failed = result['failed'] as int;

        if (failed == 0) {
          Helpers.showSuccessSnackbar(
            context,
            'Successfully updated $success clients',
          );
        } else {
          Helpers.showWarningSnackbar(
            context,
            'Updated $success clients, $failed failed',
          );
        }

        Navigator.pop(context, true);
      }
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

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Bulk Edit ${widget.clientIds.length} Clients'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Leave fields empty to keep existing values',
                style: TextStyle(fontSize: 12, fontStyle: FontStyle.italic),
              ),
              const SizedBox(height: 16),

              TextFormField(
                controller: _contactPersonController,
                decoration: const InputDecoration(
                  labelText: 'Contact Person',
                  border: OutlineInputBorder(),
                  hintText: 'Leave empty to keep current',
                ),
              ),
              const SizedBox(height: 16),

              TextFormField(
                controller: _emailController,
                decoration: const InputDecoration(
                  labelText: 'Email',
                  border: OutlineInputBorder(),
                  hintText: 'Leave empty to keep current',
                ),
                keyboardType: TextInputType.emailAddress,
              ),
              const SizedBox(height: 16),

              TextFormField(
                controller: _phoneController,
                decoration: const InputDecoration(
                  labelText: 'Phone',
                  border: OutlineInputBorder(),
                  hintText: 'Leave empty to keep current',
                ),
                keyboardType: TextInputType.phone,
              ),
              const SizedBox(height: 16),

              TextFormField(
                controller: _addressController,
                decoration: const InputDecoration(
                  labelText: 'Address',
                  border: OutlineInputBorder(),
                  hintText: 'Leave empty to keep current',
                ),
                maxLines: 2,
              ),
              const SizedBox(height: 16),

              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _cityController,
                      decoration: const InputDecoration(
                        labelText: 'City',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextFormField(
                      controller: _provinceController,
                      decoration: const InputDecoration(
                        labelText: 'Province',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              TextFormField(
                controller: _postalCodeController,
                decoration: const InputDecoration(
                  labelText: 'Postal Code',
                  border: OutlineInputBorder(),
                  hintText: 'Leave empty to keep current',
                ),
              ),
              const SizedBox(height: 16),

              const Divider(),
              const SizedBox(height: 8),
              const Text(
                'Credit Limit Settings:',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),

              TextFormField(
                controller: _creditLimitController,
                decoration: const InputDecoration(
                  labelText: 'Credit Limit',
                  border: OutlineInputBorder(),
                  prefixText: 'R ',
                  hintText: 'Leave empty to keep current',
                ),
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
                ],
              ),
              const SizedBox(height: 16),

              Row(
                children: [
                  const Text('Enable Credit Limit:'),
                  const SizedBox(width: 16),
                  DropdownButton<bool?>(
                    value: _creditLimitEnabled,
                    items: const [
                      DropdownMenuItem(value: null, child: Text('No Change')),
                      DropdownMenuItem(value: true, child: Text('Enabled')),
                      DropdownMenuItem(value: false, child: Text('Disabled')),
                    ],
                    onChanged: (value) =>
                        setState(() => _creditLimitEnabled = value),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              Row(
                children: [
                  const Text('Active Status:'),
                  const SizedBox(width: 16),
                  DropdownButton<bool?>(
                    value: _isActive,
                    items: const [
                      DropdownMenuItem(value: null, child: Text('No Change')),
                      DropdownMenuItem(value: true, child: Text('Active')),
                      DropdownMenuItem(value: false, child: Text('Inactive')),
                    ],
                    onChanged: (value) => setState(() => _isActive = value),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isLoading ? null : () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _isLoading ? null : _applyBulkEdit,
          child: _isLoading
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Apply Changes'),
        ),
      ],
    );
  }
}

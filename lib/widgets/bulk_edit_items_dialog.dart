import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/bulk_edit_service.dart';
import '../utils/helpers.dart';

/// Dialog for bulk editing items
class BulkEditItemsDialog extends StatefulWidget {
  final List<String> itemIds;

  const BulkEditItemsDialog({super.key, required this.itemIds});

  @override
  State<BulkEditItemsDialog> createState() => _BulkEditItemsDialogState();
}

class _BulkEditItemsDialogState extends State<BulkEditItemsDialog> {
  final BulkEditService _bulkEditService = BulkEditService();
  final _formKey = GlobalKey<FormState>();

  String? _categoryName;
  String? _subcategoryName;
  String? _supplierName;
  bool? _isActive;
  bool? _inStockWithSupplier;

  // Price adjustment options
  String _priceMode = 'none'; // 'none', 'set', 'adjust', 'multiply'
  final TextEditingController _priceController = TextEditingController();

  bool _isLoading = false;

  @override
  void dispose() {
    _priceController.dispose();
    super.dispose();
  }

  Future<void> _applyBulkEdit() async {
    if (!_formKey.currentState!.validate()) return;

    // Check if any changes were made
    if (_categoryName == null &&
        _subcategoryName == null &&
        _supplierName == null &&
        _isActive == null &&
        _inStockWithSupplier == null &&
        _priceMode == 'none') {
      Helpers.showErrorSnackbar(context, 'No changes selected');
      return;
    }

    setState(() => _isLoading = true);

    try {
      double? newPrice;
      double? priceAdjustment;
      double? priceMultiplier;

      if (_priceMode != 'none' && _priceController.text.isNotEmpty) {
        final value = double.tryParse(_priceController.text);
        if (value == null) {
          Helpers.showErrorSnackbar(context, 'Invalid price value');
          setState(() => _isLoading = false);
          return;
        }

        switch (_priceMode) {
          case 'set':
            newPrice = value;
            break;
          case 'adjust':
            priceAdjustment = value;
            break;
          case 'multiply':
            priceMultiplier = value;
            break;
        }
      }

      final result = await _bulkEditService.bulkEditItems(
        itemIds: widget.itemIds,
        categoryName: _categoryName,
        subcategoryName: _subcategoryName,
        supplierName: _supplierName,
        newPrice: newPrice,
        priceAdjustment: priceAdjustment,
        priceMultiplier: priceMultiplier,
        isActive: _isActive,
        inStockWithSupplier: _inStockWithSupplier,
      );

      if (mounted) {
        final success = result['success'] as int;
        final failed = result['failed'] as int;

        if (failed == 0) {
          Helpers.showSuccessSnackbar(
            context,
            'Successfully updated $success items',
          );
        } else {
          Helpers.showWarningSnackbar(
            context,
            'Updated $success items, $failed failed',
          );
        }

        Navigator.pop(
          context,
          true,
        ); // Return true to indicate changes were made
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
      title: Text('Bulk Edit ${widget.itemIds.length} Items'),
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

              // Category
              TextFormField(
                decoration: const InputDecoration(
                  labelText: 'Category Name',
                  border: OutlineInputBorder(),
                  hintText: 'Leave empty to keep current',
                ),
                onChanged: (value) =>
                    _categoryName = value.isEmpty ? null : value,
              ),
              const SizedBox(height: 16),

              // Subcategory
              TextFormField(
                decoration: const InputDecoration(
                  labelText: 'Subcategory Name',
                  border: OutlineInputBorder(),
                  hintText: 'Leave empty to keep current',
                ),
                onChanged: (value) =>
                    _subcategoryName = value.isEmpty ? null : value,
              ),
              const SizedBox(height: 16),

              // Supplier
              TextFormField(
                decoration: const InputDecoration(
                  labelText: 'Supplier Name',
                  border: OutlineInputBorder(),
                  hintText: 'Leave empty to keep current',
                ),
                onChanged: (value) =>
                    _supplierName = value.isEmpty ? null : value,
              ),
              const SizedBox(height: 16),

              // Price adjustment
              const Text(
                'Price Adjustment:',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: _priceMode,
                decoration: const InputDecoration(border: OutlineInputBorder()),
                items: const [
                  DropdownMenuItem(value: 'none', child: Text('No Change')),
                  DropdownMenuItem(
                    value: 'set',
                    child: Text('Set to Specific Price'),
                  ),
                  DropdownMenuItem(
                    value: 'adjust',
                    child: Text('Add/Subtract Amount'),
                  ),
                  DropdownMenuItem(
                    value: 'multiply',
                    child: Text('Multiply by Factor'),
                  ),
                ],
                onChanged: (value) {
                  setState(() {
                    _priceMode = value!;
                    _priceController.clear();
                  });
                },
              ),

              if (_priceMode != 'none') ...[
                const SizedBox(height: 8),
                TextFormField(
                  controller: _priceController,
                  decoration: InputDecoration(
                    labelText: _priceMode == 'set'
                        ? 'New Price'
                        : _priceMode == 'adjust'
                        ? 'Amount to Add/Subtract (use - for subtract)'
                        : 'Multiplier (e.g., 1.1 for 10% increase)',
                    border: const OutlineInputBorder(),
                    prefixText: _priceMode == 'multiply' ? '' : 'R ',
                  ),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'^\-?\d*\.?\d*')),
                  ],
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Please enter a value';
                    }
                    final num = double.tryParse(value);
                    if (num == null) {
                      return 'Please enter a valid number';
                    }
                    if (_priceMode == 'multiply' && num <= 0) {
                      return 'Multiplier must be greater than 0';
                    }
                    return null;
                  },
                ),
              ],
              const SizedBox(height: 16),

              // Active status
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
              const SizedBox(height: 16),

              // In Stock With Supplier
              Row(
                children: [
                  const Text('In Stock With Supplier:'),
                  const SizedBox(width: 16),
                  DropdownButton<bool?>(
                    value: _inStockWithSupplier,
                    items: const [
                      DropdownMenuItem(value: null, child: Text('No Change')),
                      DropdownMenuItem(value: true, child: Text('Yes')),
                      DropdownMenuItem(value: false, child: Text('No')),
                    ],
                    onChanged: (value) =>
                        setState(() => _inStockWithSupplier = value),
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

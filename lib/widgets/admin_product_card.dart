import 'package:flutter/material.dart';
import '../models/item_model.dart';
import '../utils/helpers.dart';
import 'lazy_image.dart';

class AdminProductCard extends StatelessWidget {
  final ItemModel product;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final bool isMultiSelectMode;
  final bool isSelected;
  final VoidCallback? onToggleSelection;

  const AdminProductCard({
    super.key,
    required this.product,
    required this.onEdit,
    required this.onDelete,
    this.isMultiSelectMode = false,
    this.isSelected = false,
    this.onToggleSelection,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: isMultiSelectMode ? onToggleSelection : null,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        width: 300, // Fixed width for better display
        height: 230, // Fixed height to prevent overflow
        decoration: BoxDecoration(
          color: Colors.black,
          borderRadius: BorderRadius.circular(12),
          border: isMultiSelectMode && isSelected
              ? Border.all(color: const Color(0xFFEF6C00), width: 3)
              : null,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withAlpha(76),
              blurRadius: 8,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                // Header with product name and delete button
                Container(
                  color: Colors.black,
                  padding: const EdgeInsets.symmetric(
                    vertical: 8,
                    horizontal: 12,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          product.description.split(',').first,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                          textAlign: TextAlign.left,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      // Delete button integrated in the header (hide in multi-select mode)
                      if (!isMultiSelectMode)
                        Container(
                          decoration: BoxDecoration(
                            color: Colors.red,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: IconButton(
                            icon: const Icon(
                              Icons.delete,
                              color: Colors.white,
                              size: 18,
                            ),
                            onPressed: onDelete,
                            tooltip: 'Delete Item',
                            padding: const EdgeInsets.all(4),
                            constraints: const BoxConstraints(),
                            iconSize: 18,
                          ),
                        ),
                    ],
                  ),
                ),

                // Two-column layout for image and details
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Product Image
                      SizedBox(
                        width: 150,
                        height: 150,
                        child: _buildProductImage(),
                      ),

                      // Product Details
                      Expanded(
                        child: Container(
                          color: Colors.black,
                          padding: const EdgeInsets.all(8.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Price
                              Text(
                                Helpers.formatCurrency(product.unitPrice),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 18,
                                ),
                              ),
                              const SizedBox(height: 4),

                              // Supplier Name
                              Text(
                                'Supplier Name: ${product.supplierName}',
                                style: TextStyle(
                                  color: Colors.grey[400],
                                  fontSize: 14,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 4),

                              // Supplier Code
                              Text(
                                'Supplier Code: ${product.supplierCode}',
                                style: TextStyle(
                                  color: Colors.grey[400],
                                  fontSize: 14,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              // Model Number (if applicable)
                              if (product.modelNumber != null &&
                                  product.modelNumber!.isNotEmpty &&
                                  !product.noModelNumber) ...[
                                const SizedBox(height: 4),
                                Text(
                                  'Model: ${product.modelNumber}',
                                  style: TextStyle(
                                    color: Colors.grey[400],
                                    fontSize: 14,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],

                              // Full description (multiline)
                              const SizedBox(height: 4),
                              Expanded(
                                child: SingleChildScrollView(
                                  child: Text(
                                    product.description,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              ),

                              // Action Buttons - Wrapped to prevent overflow
                              if (!isMultiSelectMode)
                                Wrap(
                                  spacing: 4,
                                  runSpacing: 4,
                                  alignment: WrapAlignment.end,
                                  children: [
                                    _buildActionButton(
                                      icon: Icons.edit,
                                      label: 'Edit',
                                      onPressed: onEdit,
                                    ),
                                  ],
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            // Selection checkbox overlay
            if (isMultiSelectMode)
              Positioned(
                top: 8,
                right: 8,
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.7),
                    shape: BoxShape.circle,
                  ),
                  child: Checkbox(
                    value: isSelected,
                    onChanged: (_) => onToggleSelection?.call(),
                    activeColor: const Color(0xFFEF6C00),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildProductImage() {
    return product.images != null && product.images!.isNotEmpty
        ? LazyImage(
            imageUrl: product.images!.first,
            fit: BoxFit.contain,
            backgroundColor: Colors.black,
            errorWidget: _buildPlaceholderImage(),
          )
        : _buildPlaceholderImage();
  }

  Widget _buildPlaceholderImage() {
    return Container(
      color: Colors.black,
      child: const Center(
        child: Icon(Icons.camera_alt, size: 48, color: Colors.grey),
      ),
    );
  }

  Widget _buildActionButton({
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
  }) {
    return TextButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, color: Colors.white, size: 14),
      label: Text(
        label,
        style: const TextStyle(color: Colors.white, fontSize: 10),
        overflow: TextOverflow.ellipsis,
      ),
      style: TextButton.styleFrom(
        backgroundColor: Colors.grey[900],
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
        minimumSize: Size.zero, // Allow the button to be smaller
        tapTargetSize:
            MaterialTapTargetSize.shrinkWrap, // Reduce tap target size
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
      ),
    );
  }
}

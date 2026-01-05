import 'package:flutter/material.dart';
import '../models/item_model.dart';
import '../utils/helpers.dart';
import '../utils/constants.dart';
import 'lazy_image.dart';

class ProductCard extends StatelessWidget {
  final ItemModel product;
  final VoidCallback onTap;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final bool showActions;
  final double width;
  final double height;

  const ProductCard({
    super.key,
    required this.product,
    required this.onTap,
    this.onEdit,
    this.onDelete,
    this.showActions = false,
    this.width = 300.0, // Fixed width for consistent sizing
    this.height = 320.0, // Fixed height for consistent sizing
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      margin: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: Colors.black.withValues(
          alpha: 102,
        ), // Semi-transparent background
        border: Border.all(
          color: Colors.white.withValues(alpha: 51), // ~0.2 opacity
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 77), // ~0.3 opacity
            blurRadius: 10,
            spreadRadius: 1,
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Product image or placeholder
                Expanded(
                  flex: 3,
                  child: Center(
                    child: product.images != null && product.images!.isNotEmpty
                        ? LazyImage(
                            imageUrl: product.images!.first,
                            fit: BoxFit.cover,
                            width: double.infinity,
                            height: double.infinity,
                            borderRadius: BorderRadius.circular(12),
                            errorWidget: _buildPlaceholderImage(),
                          )
                        : _buildPlaceholderImage(),
                  ),
                ),
                const SizedBox(height: 12),

                // Product details
                Expanded(
                  flex: 2,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Product name
                      Text(
                        product.description,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),

                      // Supplier info
                      Text(
                        'Supplier: ${product.supplierName}',
                        style: TextStyle(
                          color: Colors.white.withValues(
                            alpha: 179,
                          ), // 0.7 opacity
                          fontSize: 14,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),

                      // Code
                      Text(
                        'Code: ${product.supplierCode}',
                        style: TextStyle(
                          color: Colors.white.withValues(
                            alpha: 179,
                          ), // 0.7 opacity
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
                            color: Colors.white.withValues(
                              alpha: 179,
                            ), // 0.7 opacity
                            fontSize: 14,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                      const SizedBox(height: 8),

                      // Price
                      Text(
                        Helpers.formatCurrency(product.unitPrice),
                        style: TextStyle(
                          color: AppConstants.accentColor,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),

                // Action buttons
                if (showActions) ...[
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      if (onEdit != null)
                        IconButton(
                          icon: const Icon(Icons.edit, color: Colors.white),
                          onPressed: onEdit,
                          tooltip: 'Edit',
                          constraints: const BoxConstraints(),
                          padding: const EdgeInsets.all(8),
                        ),
                      if (onDelete != null) ...[
                        const SizedBox(width: 8),
                        IconButton(
                          icon: Icon(
                            Icons.delete,
                            color: AppConstants.errorColor,
                          ),
                          onPressed: onDelete,
                          tooltip: 'Delete',
                          constraints: const BoxConstraints(),
                          padding: const EdgeInsets.all(8),
                        ),
                      ],
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPlaceholderImage() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 51), // 0.2 opacity
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Colors.white.withValues(alpha: 26), // 0.1 opacity
          width: 1,
        ),
      ),
      child: Center(
        child: Icon(
          Icons.camera_alt,
          size: 48,
          color: Colors.white.withValues(alpha: 102), // 0.4 opacity
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import '../models/item_model.dart';
import 'product_card.dart';

/// A responsive grid layout for product display
class ResponsiveProductGrid extends StatelessWidget {
  final List<ItemModel> products;
  final void Function(ItemModel) onProductTap;
  final void Function(ItemModel)? onProductEdit;
  final void Function(ItemModel)? onProductDelete;
  final bool showActions;
  final bool isLoading;
  final String emptyMessage;

  const ResponsiveProductGrid({
    super.key,
    required this.products,
    required this.onProductTap,
    this.onProductEdit,
    this.onProductDelete,
    this.showActions = false,
    this.isLoading = false,
    this.emptyMessage = 'No products found',
  });

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (products.isEmpty) {
      return Center(
        child: Text(
          emptyMessage,
          style: const TextStyle(color: Colors.white, fontSize: 18),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        // Calculate responsive card width and columns based on screen size
        final screenWidth = constraints.maxWidth;
        double cardWidth;
        int columns;
        
        if (screenWidth < 400) {
          // Very small screens: single column, full width minus padding
          cardWidth = screenWidth - 32; // 16px padding on each side
          columns = 1;
        } else if (screenWidth < 600) {
          // Small screens: single column with fixed width
          cardWidth = 300.0;
          columns = 1;
        } else if (screenWidth < 900) {
          // Medium screens: 2 columns
          cardWidth = 300.0;
          columns = 2;
        } else if (screenWidth < 1200) {
          // Large screens: 3 columns
          cardWidth = 300.0;
          columns = 3;
        } else {
          // Very large screens: 4+ columns
          cardWidth = 300.0;
          columns = (screenWidth / cardWidth).floor().clamp(4, 6);
        }

        // Center the grid if there's extra space
        final double availableWidth = constraints.maxWidth;
        final double totalCardWidth = cardWidth * columns;
        final double horizontalPadding = (availableWidth - totalCardWidth) / 2;

        return Padding(
          padding: EdgeInsets.symmetric(
            horizontal: horizontalPadding > 0 ? horizontalPadding : 0,
          ),
          child: GridView.builder(
            padding: const EdgeInsets.all(8),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              childAspectRatio: 300 / 320, // Width / Height ratio
              crossAxisSpacing: 16,
              mainAxisSpacing: 16,
            ),
            itemCount: products.length,
            itemBuilder: (context, index) {
              final product = products[index];
              return ProductCard(
                product: product,
                onTap: () => onProductTap(product),
                onEdit: onProductEdit != null
                    ? () => onProductEdit!(product)
                    : null,
                onDelete: onProductDelete != null
                    ? () => onProductDelete!(product)
                    : null,
                showActions: showActions,
              );
            },
          ),
        );
      },
    );
  }
}

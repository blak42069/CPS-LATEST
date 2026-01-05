import 'package:flutter/material.dart';
import '../models/category_model.dart';

/// A widget for selecting and managing categories and subcategories
class CategorySelector extends StatefulWidget {
  final CategoryModel? initialCategory;
  final SubcategoryModel? initialSubcategory;
  final List<CategoryModel> categories;
  final void Function(CategoryModel?) onCategorySelected;
  final void Function(SubcategoryModel?) onSubcategorySelected;
  final VoidCallback onAddCategory;
  final VoidCallback onAddSubcategory;
  final bool isLoading;

  const CategorySelector({
    super.key,
    this.initialCategory,
    this.initialSubcategory,
    required this.categories,
    required this.onCategorySelected,
    required this.onSubcategorySelected,
    required this.onAddCategory,
    required this.onAddSubcategory,
    this.isLoading = false,
  });

  @override
  State<CategorySelector> createState() => _CategorySelectorState();
}

class _CategorySelectorState extends State<CategorySelector> {
  CategoryModel? _selectedCategory;
  SubcategoryModel? _selectedSubcategory;
  List<SubcategoryModel> _subcategories = [];

  @override
  void initState() {
    super.initState();
    _selectedCategory = widget.initialCategory;
    _selectedSubcategory = widget.initialSubcategory;
    _updateSubcategories();
  }

  @override
  void didUpdateWidget(CategorySelector oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.categories != widget.categories ||
        oldWidget.initialCategory != widget.initialCategory ||
        oldWidget.initialSubcategory != widget.initialSubcategory) {
      _selectedCategory = widget.initialCategory;
      _selectedSubcategory = widget.initialSubcategory;
      _updateSubcategories();
    }
  }

  void _updateSubcategories() {
    if (_selectedCategory != null) {
      _subcategories = _selectedCategory!.subcategories;
    } else {
      _subcategories = [];
    }
  }

  void _selectCategory(CategoryModel? category) {
    setState(() {
      _selectedCategory = category;
      _selectedSubcategory = null;
      _updateSubcategories();
    });
    widget.onCategorySelected(category);
    widget.onSubcategorySelected(null);
  }

  void _selectSubcategory(SubcategoryModel? subcategory) {
    setState(() {
      _selectedSubcategory = subcategory;
    });
    widget.onSubcategorySelected(subcategory);
  }

  @override
  Widget build(BuildContext context) {
    // All categories are top-level in our model
    final topLevelCategories = widget.categories;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Category selection
        Row(
          children: [
            const Text(
              'Category',
              style: TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 77), // ~0.3 opacity
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 51), // ~0.2 opacity
                    width: 1,
                  ),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<CategoryModel?>(
                    value: _selectedCategory,
                    hint: Text(
                      'Select Category',
                      style: TextStyle(
                        color: Colors.white.withValues(
                          alpha: 179,
                        ), // 0.7 opacity
                      ),
                    ),
                    icon: const Icon(
                      Icons.arrow_drop_down,
                      color: Colors.white,
                    ),
                    isExpanded: true,
                    dropdownColor: Colors.black.withValues(
                      alpha: 230,
                    ), // ~0.9 opacity
                    items: [
                      const DropdownMenuItem<CategoryModel?>(
                        value: null,
                        child: Text(
                          'None',
                          style: TextStyle(color: Colors.white),
                        ),
                      ),
                      ...topLevelCategories.map((category) {
                        return DropdownMenuItem<CategoryModel>(
                          value: category,
                          child: Row(
                            children: [
                              Container(
                                width: 12,
                                height: 12,
                                decoration: BoxDecoration(
                                  color: const Color(
                                    0xFFFFD700,
                                  ), // Yellow for categories
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                category.name,
                                style: const TextStyle(color: Colors.white),
                              ),
                            ],
                          ),
                        );
                      }),
                    ],
                    onChanged: widget.isLoading
                        ? null
                        : (value) => _selectCategory(value),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              icon: const Icon(Icons.add_circle, color: Colors.white),
              onPressed: widget.isLoading ? null : widget.onAddCategory,
              tooltip: 'Add Category',
            ),
          ],
        ),
        const SizedBox(height: 16),

        // Subcategory selection
        Row(
          children: [
            const Text(
              'Subcategory',
              style: TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 77), // ~0.3 opacity
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 51), // ~0.2 opacity
                    width: 1,
                  ),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<SubcategoryModel?>(
                    value: _selectedSubcategory,
                    hint: Text(
                      _selectedCategory == null
                          ? 'Select a category first'
                          : 'Select Subcategory',
                      style: TextStyle(
                        color: Colors.white.withValues(
                          alpha: 179,
                        ), // 0.7 opacity
                      ),
                    ),
                    icon: const Icon(
                      Icons.arrow_drop_down,
                      color: Colors.white,
                    ),
                    isExpanded: true,
                    dropdownColor: Colors.black.withValues(
                      alpha: 230,
                    ), // ~0.9 opacity
                    items: _selectedCategory == null
                        ? []
                        : [
                            const DropdownMenuItem<SubcategoryModel?>(
                              value: null,
                              child: Text(
                                'None',
                                style: TextStyle(color: Colors.white),
                              ),
                            ),
                            ..._subcategories.map((subcategory) {
                              return DropdownMenuItem<SubcategoryModel>(
                                value: subcategory,
                                child: Row(
                                  children: [
                                    Container(
                                      width: 12,
                                      height: 12,
                                      decoration: BoxDecoration(
                                        color: const Color(
                                          0xFF00FF00,
                                        ), // Green for subcategories
                                        borderRadius: BorderRadius.circular(2),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      subcategory.name,
                                      style: const TextStyle(
                                        color: Colors.white,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }),
                          ],
                    onChanged: (widget.isLoading || _selectedCategory == null)
                        ? null
                        : (value) => _selectSubcategory(value),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              icon: const Icon(Icons.add_circle, color: Colors.white),
              onPressed: (widget.isLoading || _selectedCategory == null)
                  ? null
                  : widget.onAddSubcategory,
              tooltip: 'Add Subcategory',
            ),
          ],
        ),
      ],
    );
  }
}

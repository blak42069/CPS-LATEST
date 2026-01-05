import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../utils/constants.dart';

/// Date range filter widget
class DateRangeFilter extends StatelessWidget {
  final DateTime? startDate;
  final DateTime? endDate;
  final void Function(DateTime?, DateTime?) onDateRangeChanged;
  final String label;

  const DateRangeFilter({
    super.key,
    this.startDate,
    this.endDate,
    required this.onDateRangeChanged,
    this.label = 'Date Range',
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => _selectDateRange(context),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.grey[900],
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: (startDate != null || endDate != null)
                ? AppConstants.primaryColor
                : Colors.grey[700]!,
          ),
        ),
        child: Row(
          children: [
            Icon(
              Icons.date_range,
              color: (startDate != null || endDate != null)
                  ? AppConstants.primaryColor
                  : Colors.grey[400],
              size: 20,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                _getDateRangeText(),
                style: TextStyle(
                  color: (startDate != null || endDate != null)
                      ? Colors.white
                      : Colors.grey[400],
                  fontSize: 14,
                ),
              ),
            ),
            if (startDate != null || endDate != null)
              IconButton(
                icon: const Icon(Icons.clear, size: 18),
                color: Colors.grey[400],
                onPressed: () => onDateRangeChanged(null, null),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
              ),
          ],
        ),
      ),
    );
  }

  String _getDateRangeText() {
    if (startDate == null && endDate == null) {
      return label;
    }

    final formatter = DateFormat('MMM dd, yyyy');
    if (startDate != null && endDate != null) {
      return '${formatter.format(startDate!)} - ${formatter.format(endDate!)}';
    } else if (startDate != null) {
      return 'From ${formatter.format(startDate!)}';
    } else {
      return 'Until ${formatter.format(endDate!)}';
    }
  }

  Future<void> _selectDateRange(BuildContext context) async {
    final DateTimeRange? picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      initialDateRange: (startDate != null && endDate != null)
          ? DateTimeRange(start: startDate!, end: endDate!)
          : null,
      builder: (context, child) {
        return Theme(
          data: ThemeData.dark().copyWith(
            colorScheme: const ColorScheme.dark(
              primary: AppConstants.primaryColor,
              onPrimary: Colors.white,
              surface: Color(0xFF1E1E1E),
              onSurface: Colors.white,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      onDateRangeChanged(picked.start, picked.end);
    }
  }
}

/// Price range filter widget with slider
class PriceRangeFilter extends StatefulWidget {
  final double minPrice;
  final double maxPrice;
  final double currentMin;
  final double currentMax;
  final void Function(double, double) onPriceRangeChanged;

  const PriceRangeFilter({
    super.key,
    required this.minPrice,
    required this.maxPrice,
    required this.currentMin,
    required this.currentMax,
    required this.onPriceRangeChanged,
  });

  @override
  State<PriceRangeFilter> createState() => _PriceRangeFilterState();
}

class _PriceRangeFilterState extends State<PriceRangeFilter> {
  late RangeValues _currentRangeValues;

  @override
  void initState() {
    super.initState();
    _currentRangeValues = RangeValues(widget.currentMin, widget.currentMax);
  }

  @override
  void didUpdateWidget(PriceRangeFilter oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentMin != widget.currentMin ||
        oldWidget.currentMax != widget.currentMax) {
      _currentRangeValues = RangeValues(widget.currentMin, widget.currentMax);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey[900],
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey[700]!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Price Range',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                'R ${_currentRangeValues.start.toStringAsFixed(0)} - R ${_currentRangeValues.end.toStringAsFixed(0)}',
                style: TextStyle(
                  color: AppConstants.primaryColor,
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          RangeSlider(
            values: _currentRangeValues,
            min: widget.minPrice,
            max: widget.maxPrice,
            divisions: 100,
            activeColor: AppConstants.primaryColor,
            inactiveColor: Colors.grey[700],
            labels: RangeLabels(
              'R ${_currentRangeValues.start.toStringAsFixed(0)}',
              'R ${_currentRangeValues.end.toStringAsFixed(0)}',
            ),
            onChanged: (RangeValues values) {
              setState(() {
                _currentRangeValues = values;
              });
            },
            onChangeEnd: (RangeValues values) {
              widget.onPriceRangeChanged(values.start, values.end);
            },
          ),
        ],
      ),
    );
  }
}

/// Category filter dropdown
class CategoryFilter extends StatelessWidget {
  final String? selectedCategory;
  final List<String> categories;
  final void Function(String?) onCategoryChanged;
  final String label;

  const CategoryFilter({
    super.key,
    this.selectedCategory,
    required this.categories,
    required this.onCategoryChanged,
    this.label = 'Category',
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.grey[900],
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: selectedCategory != null
              ? AppConstants.primaryColor
              : Colors.grey[700]!,
        ),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: selectedCategory,
          hint: Text(
            label,
            style: TextStyle(color: Colors.grey[400], fontSize: 14),
          ),
          isExpanded: true,
          dropdownColor: Colors.grey[900],
          icon: Icon(
            Icons.arrow_drop_down,
            color: selectedCategory != null
                ? AppConstants.primaryColor
                : Colors.grey[400],
          ),
          style: const TextStyle(color: Colors.white, fontSize: 14),
          items: [
            DropdownMenuItem<String>(
              value: null,
              child: Text(
                'All Categories',
                style: TextStyle(color: Colors.grey[400]),
              ),
            ),
            ...categories.map((category) {
              return DropdownMenuItem<String>(
                value: category,
                child: Text(category),
              );
            }),
          ],
          onChanged: onCategoryChanged,
        ),
      ),
    );
  }
}

/// Filter chips to display active filters
class FilterChips extends StatelessWidget {
  final Map<String, String> activeFilters;
  final void Function(String) onRemoveFilter;

  const FilterChips({
    super.key,
    required this.activeFilters,
    required this.onRemoveFilter,
  });

  @override
  Widget build(BuildContext context) {
    if (activeFilters.isEmpty) {
      return const SizedBox.shrink();
    }

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: activeFilters.entries.map((entry) {
        return Chip(
          label: Text(
            '${entry.key}: ${entry.value}',
            style: const TextStyle(color: Colors.white, fontSize: 12),
          ),
          deleteIcon: const Icon(Icons.close, size: 16, color: Colors.white),
          onDeleted: () => onRemoveFilter(entry.key),
          backgroundColor: AppConstants.primaryColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        );
      }).toList(),
    );
  }
}

/// Clear all filters button
class ClearFiltersButton extends StatelessWidget {
  final VoidCallback onPressed;
  final bool hasActiveFilters;

  const ClearFiltersButton({
    super.key,
    required this.onPressed,
    required this.hasActiveFilters,
  });

  @override
  Widget build(BuildContext context) {
    if (!hasActiveFilters) {
      return const SizedBox.shrink();
    }

    return TextButton.icon(
      onPressed: onPressed,
      icon: const Icon(Icons.clear_all, size: 18),
      label: const Text('Clear All Filters'),
      style: TextButton.styleFrom(foregroundColor: AppConstants.errorColor),
    );
  }
}

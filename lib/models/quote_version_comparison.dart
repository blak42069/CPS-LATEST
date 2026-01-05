import 'quote_version_model.dart';
import 'quote_model.dart';

/// Represents a comparison between two quote versions
class QuoteVersionComparison {
  final QuoteVersionModel version1;
  final QuoteVersionModel version2;
  final List<FieldChange> changes;

  QuoteVersionComparison({
    required this.version1,
    required this.version2,
    required this.changes,
  });

  bool get hasChanges => changes.isNotEmpty;
  int get changeCount => changes.length;
}

/// Represents a change in a specific field between two versions
class FieldChange {
  final String fieldName;
  final String displayName;
  final dynamic oldValue;
  final dynamic newValue;
  final FieldChangeType type;

  FieldChange({
    required this.fieldName,
    required this.displayName,
    required this.oldValue,
    required this.newValue,
    required this.type,
  });

  bool get hasChange => oldValue != newValue;
}

/// Type of field change
enum FieldChangeType { text, number, date, boolean, items }

/// Represents a change in quote items
class ItemsChange {
  final List<QuoteItemModel> addedItems;
  final List<QuoteItemModel> removedItems;
  final List<ItemFieldChange> modifiedItems;

  ItemsChange({
    required this.addedItems,
    required this.removedItems,
    required this.modifiedItems,
  });

  bool get hasChanges =>
      addedItems.isNotEmpty ||
      removedItems.isNotEmpty ||
      modifiedItems.isNotEmpty;

  int get changeCount =>
      addedItems.length + removedItems.length + modifiedItems.length;
}

/// Represents a change in a specific item
class ItemFieldChange {
  final QuoteItemModel oldItem;
  final QuoteItemModel newItem;
  final List<String> changedFields;

  ItemFieldChange({
    required this.oldItem,
    required this.newItem,
    required this.changedFields,
  });

  bool get hasChanges => changedFields.isNotEmpty;
}

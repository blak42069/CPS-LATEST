import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Intent classes for keyboard shortcuts
class SaveIntent extends Intent {
  const SaveIntent();
}

class PrintIntent extends Intent {
  const PrintIntent();
}

class NewQuoteIntent extends Intent {
  const NewQuoteIntent();
}

class RefreshIntent extends Intent {
  const RefreshIntent();
}

class SearchIntent extends Intent {
  const SearchIntent();
}

/// Action classes for keyboard shortcuts
class SaveAction extends Action<SaveIntent> {
  final Function onSave;

  SaveAction(this.onSave);

  @override
  Object? invoke(SaveIntent intent) {
    return onSave();
  }
}

class PrintAction extends Action<PrintIntent> {
  final Function onPrint;

  PrintAction(this.onPrint);

  @override
  Object? invoke(PrintIntent intent) {
    return onPrint();
  }
}

class NewQuoteAction extends Action<NewQuoteIntent> {
  final Function onNewQuote;

  NewQuoteAction(this.onNewQuote);

  @override
  Object? invoke(NewQuoteIntent intent) {
    return onNewQuote();
  }
}

class RefreshAction extends Action<RefreshIntent> {
  final Function onRefresh;

  RefreshAction(this.onRefresh);

  @override
  Object? invoke(RefreshIntent intent) {
    return onRefresh();
  }
}

class SearchAction extends Action<SearchIntent> {
  final Function onSearch;

  SearchAction(this.onSearch);

  @override
  Object? invoke(SearchIntent intent) {
    return onSearch();
  }
}

/// Helper class to wrap a widget with keyboard shortcuts
class KeyboardShortcutHandler extends StatelessWidget {
  final Widget child;
  final Function? onSave;
  final Function? onPrint;
  final Function? onNewQuote;
  final Function? onRefresh;
  final Function? onSearch;

  const KeyboardShortcutHandler({
    super.key,
    required this.child,
    this.onSave,
    this.onPrint,
    this.onNewQuote,
    this.onRefresh,
    this.onSearch,
  });

  @override
  Widget build(BuildContext context) {
    // Create a map of shortcuts and their corresponding intents
    final Map<ShortcutActivator, Intent> shortcuts = {};

    // Create a map of intents and their corresponding actions
    final Map<Type, Action<Intent>> actions = {};

    // Add save shortcut (Ctrl+S)
    if (onSave != null) {
      shortcuts[LogicalKeySet(
            LogicalKeyboardKey.control,
            LogicalKeyboardKey.keyS,
          )] =
          const SaveIntent();
      actions[SaveIntent] = SaveAction(onSave!) as Action<Intent>;
    }

    // Add print shortcut (Ctrl+P)
    if (onPrint != null) {
      shortcuts[LogicalKeySet(
            LogicalKeyboardKey.control,
            LogicalKeyboardKey.keyP,
          )] =
          const PrintIntent();
      actions[PrintIntent] = PrintAction(onPrint!) as Action<Intent>;
    }

    // Add new quote shortcut (Ctrl+N)
    if (onNewQuote != null) {
      shortcuts[LogicalKeySet(
            LogicalKeyboardKey.control,
            LogicalKeyboardKey.keyN,
          )] =
          const NewQuoteIntent();
      actions[NewQuoteIntent] = NewQuoteAction(onNewQuote!) as Action<Intent>;
    }

    // Add refresh shortcut (F5)
    if (onRefresh != null) {
      shortcuts[LogicalKeySet(LogicalKeyboardKey.f5)] = const RefreshIntent();
      actions[RefreshIntent] = RefreshAction(onRefresh!) as Action<Intent>;
    }

    // Add search shortcut (Ctrl+F)
    if (onSearch != null) {
      shortcuts[LogicalKeySet(
            LogicalKeyboardKey.control,
            LogicalKeyboardKey.keyF,
          )] =
          const SearchIntent();
      actions[SearchIntent] = SearchAction(onSearch!) as Action<Intent>;
    }

    // If no shortcuts are defined, just return the child
    if (shortcuts.isEmpty) {
      return child;
    }

    // Wrap the child with Shortcuts and Actions widgets
    return Shortcuts(
      shortcuts: shortcuts,
      child: Actions(
        actions: actions,
        child: Focus(autofocus: true, child: child),
      ),
    );
  }
}

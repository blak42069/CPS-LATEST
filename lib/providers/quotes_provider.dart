import 'dart:async' show unawaited;
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/quote_model.dart';
import '../services/quote_service.dart';
import '../services/realtime_channel_manager.dart';

/// Provider for managing quotes and invoices with real-time updates
class QuotesProvider extends ChangeNotifier {
  final QuoteService _quoteService = QuoteService();
  final RealtimeChannelManager _channelManager = RealtimeChannelManager();
  RealtimeChannel? _quotesChannel;

  List<QuoteModel> _quotes = [];
  bool _isLoading = false;
  String? _error;

  List<QuoteModel> get quotes => _quotes;
  bool get isLoading => _isLoading;
  String? get error => _error;

  QuotesProvider() {
    _initializeRealtime();
    loadQuotes();
  }

  /// Initialize real-time subscriptions
  Future<void> _initializeRealtime() async {
    try {
      await _channelManager.initialize();
      await _subscribeToRealtime();
    } catch (e) {
      if (kDebugMode) {
        print('QuotesProvider: Error initializing realtime: $e');
      }
    }
  }

  /// Subscribe to real-time updates for quotes
  Future<void> _subscribeToRealtime() async {
    try {
      _quotesChannel = await _channelManager.subscribeToQuotesAll((
        eventType,
        newRecord,
        oldRecord,
      ) {
        if (kDebugMode) {
          print('QuotesProvider: Received real-time event: $eventType');
        }

        // Reload quotes when any change occurs
        loadQuotes();
      });
      if (kDebugMode) {
        print('QuotesProvider: Subscribed to real-time updates');
      }
    } catch (error) {
      if (kDebugMode) {
        print('QuotesProvider: Real-time subscription error: $error');
      }
    }
  }

  /// Load all quotes from the database
  Future<void> loadQuotes() async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final quotes = await _quoteService.getAllQuotes();
      _quotes = quotes;
      _error = null;
    } catch (e) {
      _error = e.toString();
      if (kDebugMode) {
        print('QuotesProvider: Error loading quotes: $e');
      }
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Get quotes filtered by document type
  List<QuoteModel> getQuotesByType(String documentType) {
    return _quotes
        .where(
          (q) => q.documentType.toLowerCase() == documentType.toLowerCase(),
        )
        .toList();
  }

  /// Get quotes for a specific client
  List<QuoteModel> getQuotesForClient(String clientName) {
    return _quotes
        .where((q) => q.clientName.toLowerCase() == clientName.toLowerCase())
        .toList();
  }

  /// Get a quote by ID
  QuoteModel? getQuoteById(String id) {
    try {
      return _quotes.firstWhere((q) => q.id == id);
    } catch (e) {
      return null;
    }
  }

  /// Refresh quotes (force reload)
  Future<void> refresh() async {
    await loadQuotes();
  }

  /// Subscribe to a specific quote's updates
  Future<void> subscribeToQuote(String quoteId) async {
    await _channelManager.subscribeToQuote(quoteId, (
      eventType,
      newRecord,
      oldRecord,
    ) {
      if (kDebugMode) {
        print('QuotesProvider: Quote $quoteId changed: $eventType');
      }
      // Reload quotes to get updated data
      loadQuotes();
    });
  }

  @override
  void dispose() {
    if (_quotesChannel != null) {
      // Fire-and-forget: unsubscribe is async but dispose must be synchronous
      // Using unawaited to explicitly document the intentional async operation
      unawaited(_channelManager.unsubscribe('quotes:all'));
      _quotesChannel = null;
    }
    super.dispose();
  }
}

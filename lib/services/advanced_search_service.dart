import '../models/item_model.dart';
import '../models/quote_model.dart';
import '../models/client_model.dart';
import '../models/filter_models.dart';
import '../utils/error_handler.dart';
import 'item_service.dart';
import 'quote_service.dart';
import 'client_service.dart';

/// Service for advanced search and filtering across all entities
class AdvancedSearchService {
  final ItemService _itemService = ItemService();
  final QuoteService _quoteService = QuoteService();
  final ClientService _clientService = ClientService();

  /// Filter items based on criteria
  Future<List<ItemModel>> filterItems(ItemFilterCriteria criteria) async {
    return await ErrorHandler.handleAsync<List<ItemModel>>(() async {
      // Get all items
      final allItems = await _itemService.getAllItems();

      // Apply filters
      var filteredItems = allItems.where((item) {
        // Search text filter
        if (criteria.searchText != null && criteria.searchText!.isNotEmpty) {
          final searchLower = criteria.searchText!.toLowerCase();
          final matchesSearch =
              item.description.toLowerCase().contains(searchLower) ||
              item.supplierCode.toLowerCase().contains(searchLower) ||
              item.supplierName.toLowerCase().contains(searchLower) ||
              (item.modelNumber?.toLowerCase().contains(searchLower) ?? false);

          if (!matchesSearch) return false;
        }

        // Price range filter
        if (criteria.minPrice != null && item.unitPrice < criteria.minPrice!) {
          return false;
        }
        if (criteria.maxPrice != null && item.unitPrice > criteria.maxPrice!) {
          return false;
        }

        // Category filter
        if (criteria.category != null &&
            item.categoryName != criteria.category) {
          return false;
        }

        // Subcategory filter
        if (criteria.subcategory != null &&
            item.subcategoryName != criteria.subcategory) {
          return false;
        }

        // Supplier name filter
        if (criteria.supplierName != null &&
            item.supplierName != criteria.supplierName) {
          return false;
        }

        // Has image filter
        if (criteria.hasImage != null) {
          final hasImage = item.images != null && item.images!.isNotEmpty;
          if (criteria.hasImage! != hasImage) {
            return false;
          }
        }

        return true;
      }).toList();

      return filteredItems;
    }, context: 'Failed to filter items');
  }

  /// Filter quotes based on criteria
  Future<List<QuoteModel>> filterQuotes(QuoteFilterCriteria criteria) async {
    return await ErrorHandler.handleAsync<List<QuoteModel>>(() async {
      // Get all quotes
      final allQuotes = await _quoteService.getAllQuotes();

      // Apply filters
      var filteredQuotes = allQuotes.where((quote) {
        // Search text filter
        if (criteria.searchText != null && criteria.searchText!.isNotEmpty) {
          final searchLower = criteria.searchText!.toLowerCase();
          final matchesSearch =
              quote.docNumber.toLowerCase().contains(searchLower) ||
              quote.clientName.toLowerCase().contains(searchLower) ||
              quote.custCode.toLowerCase().contains(searchLower) ||
              (quote.remarks.toLowerCase().contains(searchLower));

          if (!matchesSearch) return false;
        }

        // Date range filter
        if (criteria.startDate != null &&
            quote.date.isBefore(criteria.startDate!)) {
          return false;
        }
        if (criteria.endDate != null && quote.date.isAfter(criteria.endDate!)) {
          return false;
        }

        // Status filter
        if (criteria.status != null && quote.documentType != criteria.status) {
          return false;
        }

        // Client ID filter
        if (criteria.clientId != null && quote.custCode != criteria.clientId) {
          return false;
        }

        // Client name filter
        if (criteria.clientName != null &&
            !quote.clientName.toLowerCase().contains(
              criteria.clientName!.toLowerCase(),
            )) {
          return false;
        }

        // Amount range filter
        if (criteria.minAmount != null && quote.total < criteria.minAmount!) {
          return false;
        }
        if (criteria.maxAmount != null && quote.total > criteria.maxAmount!) {
          return false;
        }

        // Created by user filter - QuoteModel doesn't have createdByUserId
        // Skip this filter for now
        // if (criteria.createdByUserId != null && quote.createdByUserId != criteria.createdByUserId) {
        //   return false;
        // }

        return true;
      }).toList();

      return filteredQuotes;
    }, context: 'Failed to filter quotes');
  }

  /// Filter clients based on criteria
  Future<List<ClientModel>> filterClients(ClientFilterCriteria criteria) async {
    return await ErrorHandler.handleAsync<List<ClientModel>>(() async {
      // Get all clients
      final allClients = await _clientService.getAllClients();

      // Apply filters
      var filteredClients = allClients.where((client) {
        // Search text filter
        if (criteria.searchText != null && criteria.searchText!.isNotEmpty) {
          final searchLower = criteria.searchText!.toLowerCase();
          final matchesSearch =
              client.name.toLowerCase().contains(searchLower) ||
              client.address.toLowerCase().contains(searchLower) ||
              client.vatNumber.toLowerCase().contains(searchLower) ||
              client.contactFirstName.toLowerCase().contains(searchLower) ||
              client.contactLastName.toLowerCase().contains(searchLower) ||
              client.phone.toLowerCase().contains(searchLower) ||
              client.email.toLowerCase().contains(searchLower);

          if (!matchesSearch) return false;
        }

        // Has VAT number filter
        if (criteria.hasVatNumber != null) {
          final hasVat = client.vatNumber.isNotEmpty;
          if (criteria.hasVatNumber != hasVat) {
            return false;
          }
        }

        // Has email filter
        if (criteria.hasEmail != null) {
          final hasEmail = client.email.isNotEmpty;
          if (criteria.hasEmail != hasEmail) {
            return false;
          }
        }

        // Has phone filter
        if (criteria.hasPhone != null) {
          final hasPhone = client.phone.isNotEmpty;
          if (criteria.hasPhone != hasPhone) {
            return false;
          }
        }

        // Created after filter - ClientModel doesn't have createdAt
        // Skip this filter for now
        // if (criteria.createdAfter != null && client.createdAt != null) {
        //   if (client.createdAt!.isBefore(criteria.createdAfter!)) {
        //     return false;
        //   }
        // }

        // Created before filter - ClientModel doesn't have createdAt
        // Skip this filter for now
        // if (criteria.createdBefore != null && client.createdAt != null) {
        //   if (client.createdAt!.isAfter(criteria.createdBefore!)) {
        //     return false;
        //   }
        // }

        return true;
      }).toList();

      return filteredClients;
    }, context: 'Failed to filter clients');
  }

  /// Global search across all entities
  Future<Map<String, List<dynamic>>> globalSearch(String searchText) async {
    return await ErrorHandler.handleAsync<Map<String, List<dynamic>>>(() async {
      final results = <String, List<dynamic>>{};

      // Search items
      final itemCriteria = ItemFilterCriteria(searchText: searchText);
      final items = await filterItems(itemCriteria);
      results['items'] = items;

      // Search quotes
      final quoteCriteria = QuoteFilterCriteria(searchText: searchText);
      final quotes = await filterQuotes(quoteCriteria);
      results['quotes'] = quotes;

      // Search clients
      final clientCriteria = ClientFilterCriteria(searchText: searchText);
      final clients = await filterClients(clientCriteria);
      results['clients'] = clients;

      return results;
    }, context: 'Failed to perform global search');
  }

  /// Get unique categories from items
  Future<List<String>> getCategories() async {
    return await ErrorHandler.handleAsync<List<String>>(() async {
      final items = await _itemService.getAllItems();
      final categories = items
          .where((item) => item.categoryName != null)
          .map((item) => item.categoryName!)
          .toSet()
          .toList();
      categories.sort();
      return categories;
    }, context: 'Failed to get categories');
  }

  /// Get unique subcategories for a category
  Future<List<String>> getSubcategories(String category) async {
    return await ErrorHandler.handleAsync<List<String>>(() async {
      final items = await _itemService.getAllItems();
      final subcategories = items
          .where(
            (item) =>
                item.categoryName == category && item.subcategoryName != null,
          )
          .map((item) => item.subcategoryName!)
          .toSet()
          .toList();
      subcategories.sort();
      return subcategories;
    }, context: 'Failed to get subcategories');
  }

  /// Get unique supplier names
  Future<List<String>> getSupplierNames() async {
    return await ErrorHandler.handleAsync<List<String>>(() async {
      final items = await _itemService.getAllItems();
      final suppliers = items.map((item) => item.supplierName).toSet().toList();
      suppliers.sort();
      return suppliers;
    }, context: 'Failed to get supplier names');
  }

  /// Get price range for items
  Future<Map<String, double>> getPriceRange() async {
    return await ErrorHandler.handleAsync<Map<String, double>>(() async {
      final items = await _itemService.getAllItems();
      if (items.isEmpty) {
        return {'min': 0.0, 'max': 0.0};
      }

      final prices = items.map((item) => item.unitPrice).toList();
      return {
        'min': prices.reduce((a, b) => a < b ? a : b),
        'max': prices.reduce((a, b) => a > b ? a : b),
      };
    }, context: 'Failed to get price range');
  }
}

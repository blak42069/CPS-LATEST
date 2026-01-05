import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/category_model.dart';
import '../utils/logger.dart';

/// Service for managing categories and subcategories
class CategoryService {
  static final Logger _logger = Logger.getLogger('CategoryService');
  SupabaseClient? _supabase;

  static const String _categoriesTable = 'categories';
  static const String _subcategoriesTable = 'subcategories';

  SupabaseClient get _client {
    _supabase ??= Supabase.instance.client;
    return _supabase!;
  }

  /// Get all categories with their subcategories
  Future<List<CategoryModel>> getAllCategories() async {
    try {
      // Get all categories
      final categoriesData = await _client
          .from(_categoriesTable)
          .select()
          .order('name');

      // Get all subcategories
      final subcategoriesData = await _client
          .from(_subcategoriesTable)
          .select()
          .order('name');

      // Build category models with their subcategories
      final categories = <CategoryModel>[];

      for (final categoryData in categoriesData) {
        final categoryId = categoryData['id'] as String;

        // Find subcategories for this category
        final categorySubcategories = (subcategoriesData as List)
            .where((sub) => sub['category_id'] == categoryId)
            .map(
              (sub) => SubcategoryModel(
                id: sub['id'] as String,
                name: sub['name'] as String,
                description: sub['description'] as String?,
                categoryId: categoryId,
              ),
            )
            .toList();

        categories.add(
          CategoryModel(
            id: categoryId,
            name: categoryData['name'] as String,
            description: categoryData['description'] as String?,
            subcategories: categorySubcategories,
          ),
        );
      }

      _logger.i('Loaded ${categories.length} categories');
      return categories;
    } catch (e) {
      _logger.e('Error loading categories: $e');
      rethrow;
    }
  }

  /// Get a single category by ID
  Future<CategoryModel?> getCategoryById(String id) async {
    try {
      final categoryData = await _client
          .from(_categoriesTable)
          .select()
          .eq('id', id)
          .maybeSingle();
      if (categoryData == null) return null;

      // Get subcategories for this category
      final subcategoriesData = await _client
          .from(_subcategoriesTable)
          .select()
          .eq('category_id', id);

      final subcategories = (subcategoriesData as List)
          .map(
            (sub) => SubcategoryModel(
              id: sub['id'] as String,
              name: sub['name'] as String,
              description: sub['description'] as String?,
              categoryId: id,
            ),
          )
          .toList();

      return CategoryModel(
        id: id,
        name: categoryData['name'] as String,
        description: categoryData['description'] as String?,
        subcategories: subcategories,
      );
    } catch (e) {
      _logger.e('Error loading category $id: $e');
      rethrow;
    }
  }

  /// Create a new category
  Future<CategoryModel> createCategory({
    required String name,
    String? description,
  }) async {
    try {
      final category = CategoryModel(name: name, description: description);

      await _client.from(_categoriesTable).insert({
        'id': category.id,
        'name': category.name,
        'description': category.description,
        'created_at': DateTime.now().toIso8601String(),
      });

      _logger.i('Created category: ${category.name}');
      return category;
    } catch (e) {
      _logger.e('Error creating category: $e');
      rethrow;
    }
  }

  /// Update an existing category
  Future<void> updateCategory({
    required String id,
    required String name,
    String? description,
  }) async {
    try {
      await _client
          .from(_categoriesTable)
          .update({
            'name': name,
            'description': description,
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', id);

      _logger.i('Updated category: $name');
    } catch (e) {
      _logger.e('Error updating category: $e');
      rethrow;
    }
  }

  /// Delete a category and all its subcategories
  Future<void> deleteCategory(String id) async {
    try {
      // Delete all subcategories first
      await _client.from(_subcategoriesTable).delete().eq('category_id', id);

      // Delete the category
      await _client.from(_categoriesTable).delete().eq('id', id);

      _logger.i('Deleted category: $id');
    } catch (e) {
      _logger.e('Error deleting category: $e');
      rethrow;
    }
  }

  /// Create a new subcategory
  Future<SubcategoryModel> createSubcategory({
    required String categoryId,
    required String name,
    String? description,
  }) async {
    try {
      final subcategory = SubcategoryModel(
        name: name,
        description: description,
        categoryId: categoryId,
      );

      await _client.from(_subcategoriesTable).insert({
        'id': subcategory.id,
        'category_id': categoryId,
        'name': subcategory.name,
        'description': subcategory.description,
        'created_at': DateTime.now().toIso8601String(),
      });

      _logger.i('Created subcategory: ${subcategory.name}');
      return subcategory;
    } catch (e) {
      _logger.e('Error creating subcategory: $e');
      rethrow;
    }
  }

  /// Update an existing subcategory
  Future<void> updateSubcategory({
    required String id,
    required String name,
    String? description,
  }) async {
    try {
      await _client
          .from(_subcategoriesTable)
          .update({
            'name': name,
            'description': description,
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', id);

      _logger.i('Updated subcategory: $name');
    } catch (e) {
      _logger.e('Error updating subcategory: $e');
      rethrow;
    }
  }

  /// Delete a subcategory
  Future<void> deleteSubcategory(String id) async {
    try {
      await _client.from(_subcategoriesTable).delete().eq('id', id);

      _logger.i('Deleted subcategory: $id');
    } catch (e) {
      _logger.e('Error deleting subcategory: $e');
      rethrow;
    }
  }

  /// Get all subcategories for a category
  Future<List<SubcategoryModel>> getSubcategoriesByCategory(
    String categoryId,
  ) async {
    try {
      final subcategoriesData = await _client
          .from(_subcategoriesTable)
          .select()
          .eq('category_id', categoryId);

      return (subcategoriesData as List)
          .map(
            (sub) => SubcategoryModel(
              id: sub['id'] as String,
              name: sub['name'] as String,
              description: sub['description'] as String?,
              categoryId: categoryId,
            ),
          )
          .toList();
    } catch (e) {
      _logger.e('Error loading subcategories for category $categoryId: $e');
      rethrow;
    }
  }

  /// Check if a category name already exists
  Future<bool> categoryNameExists(String name, {String? excludeId}) async {
    try {
      final categories = await _client
          .from(_categoriesTable)
          .select()
          .ilike('name', name);

      if (excludeId != null) {
        return (categories as List).any((cat) => cat['id'] != excludeId);
      }

      return (categories as List).isNotEmpty;
    } catch (e) {
      _logger.e('Error checking category name: $e');
      return false;
    }
  }

  /// Check if a subcategory name already exists within a category
  Future<bool> subcategoryNameExists(
    String categoryId,
    String name, {
    String? excludeId,
  }) async {
    try {
      final subcategories = await _client
          .from(_subcategoriesTable)
          .select()
          .eq('category_id', categoryId)
          .ilike('name', name);

      if (excludeId != null) {
        return (subcategories as List).any((sub) => sub['id'] != excludeId);
      }

      return (subcategories as List).isNotEmpty;
    } catch (e) {
      _logger.e('Error checking subcategory name: $e');
      return false;
    }
  }

  /// Get count of items in a category
  Future<int> getItemCountForCategory(String categoryId) async {
    try {
      final items = await _client
          .from('items')
          .select()
          .eq('category', categoryId);

      return (items as List).length;
    } catch (e) {
      _logger.e('Error getting item count for category: $e');
      return 0;
    }
  }

  /// Get count of items in a subcategory
  Future<int> getItemCountForSubcategory(String subcategoryId) async {
    try {
      final items = await _client
          .from('items')
          .select()
          .eq('subcategory', subcategoryId);

      return (items as List).length;
    } catch (e) {
      _logger.e('Error getting item count for subcategory: $e');
      return 0;
    }
  }
}

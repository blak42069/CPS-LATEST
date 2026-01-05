import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/category_model.dart';
import '../models/user_model.dart';
import '../services/category_service.dart';
import '../services/permission_service.dart';
import '../services/auth_service.dart';
import '../models/permission_model_v2.dart';
import '../widgets/custom_text_field.dart';
import '../widgets/loading_indicator.dart';
import '../widgets/custom_button.dart';
import '../widgets/custom_card.dart';
import '../widgets/app_drawer.dart';
import '../utils/constants.dart';
import '../utils/helpers.dart';

/// Category Management Screen - Updated with Phase 11 UI/UX Polish
/// Demonstrates permission indicators, enhanced feedback, and loading states
class CategoryManagementScreen extends StatefulWidget {
  const CategoryManagementScreen({super.key});

  @override
  State<CategoryManagementScreen> createState() =>
      _CategoryManagementScreenState();
}

class _CategoryManagementScreenState extends State<CategoryManagementScreen> {
  final CategoryService _categoryService = CategoryService();
  final PermissionService _permissionService = PermissionService();

  bool _isLoading = true;
  List<CategoryModel> _categories = [];
  String? _errorMessage;
  UserModel? _currentUser;

  @override
  void initState() {
    super.initState();
    _checkPermissionsAndLoadData();
  }

  Future<void> _checkPermissionsAndLoadData() async {
    setState(() {
      _isLoading = true;
    });

    try {
      // Get current user
      final authService = Provider.of<AuthService>(context, listen: false);
      _currentUser = await authService.getCurrentUser();

      // Check if user has permission to view categories
      final hasPermission = await _permissionService.hasPermission(
        Permission.viewCategory,
      );

      if (!hasPermission) {
        if (mounted) {
          Helpers.showErrorSnackbar(
            context,
            'You do not have permission to manage categories',
          );
          Navigator.pop(context);
        }
        return;
      }

      await _loadCategories();
    } catch (e) {
      setState(() {
        _errorMessage = 'Error checking permissions: ${e.toString()}';
        _isLoading = false;
      });
    }
  }

  Future<void> _loadCategories() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final categories = await _categoryService.getAllCategories();

      setState(() {
        _categories = categories;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage = 'Error loading categories: ${e.toString()}';
        _isLoading = false;
      });
    }
  }

  Future<void> _showCreateCategoryDialog() async {
    final hasPermission = await _permissionService.hasPermission(
      Permission.createCategory,
    );

    if (!mounted) return;

    if (!hasPermission) {
      Helpers.showErrorSnackbar(
        context,
        'You do not have permission to create categories',
      );
      return;
    }

    final nameController = TextEditingController();
    final descriptionController = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.grey[900],
        title: const Text(
          'Create Category',
          style: TextStyle(color: Colors.white),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CustomTextField(
                label: 'Category Name',
                hint: 'Enter category name',
                controller: nameController,
              ),
              const SizedBox(height: 16),
              CustomTextField(
                label: 'Description (Optional)',
                hint: 'Enter description',
                controller: descriptionController,
                maxLines: 3,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppConstants.primaryColor,
            ),
            child: const Text('Create'),
          ),
        ],
      ),
    );

    if (confirmed == true && nameController.text.trim().isNotEmpty) {
      try {
        // Check if name already exists
        final nameExists = await _categoryService.categoryNameExists(
          nameController.text.trim(),
        );
        if (nameExists) {
          if (mounted) {
            Helpers.showErrorSnackbar(
              context,
              'A category with this name already exists',
            );
          }
          return;
        }

        await _categoryService.createCategory(
          name: nameController.text.trim(),
          description: descriptionController.text.trim().isEmpty
              ? null
              : descriptionController.text.trim(),
        );

        await _loadCategories();

        if (mounted) {
          Helpers.showSuccessSnackbar(context, 'Category created successfully');
        }
      } catch (e) {
        if (mounted) {
          Helpers.showErrorSnackbar(
            context,
            'Error creating category: ${e.toString()}',
          );
        }
      }
    }
  }

  Future<void> _showEditCategoryDialog(CategoryModel category) async {
    final hasPermission = await _permissionService.hasPermission(
      Permission.editCategory,
    );

    if (!mounted) return;

    if (!hasPermission) {
      Helpers.showErrorSnackbar(
        context,
        'You do not have permission to edit categories',
      );
      return;
    }

    final nameController = TextEditingController(text: category.name);
    final descriptionController = TextEditingController(
      text: category.description ?? '',
    );

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.grey[900],
        title: const Text(
          'Edit Category',
          style: TextStyle(color: Colors.white),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CustomTextField(
                label: 'Category Name',
                hint: 'Enter category name',
                controller: nameController,
              ),
              const SizedBox(height: 16),
              CustomTextField(
                label: 'Description (Optional)',
                hint: 'Enter description',
                controller: descriptionController,
                maxLines: 3,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppConstants.primaryColor,
            ),
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (confirmed == true && nameController.text.trim().isNotEmpty) {
      try {
        // Check if name already exists (excluding current category)
        final nameExists = await _categoryService.categoryNameExists(
          nameController.text.trim(),
          excludeId: category.id,
        );
        if (nameExists) {
          if (mounted) {
            Helpers.showErrorSnackbar(
              context,
              'A category with this name already exists',
            );
          }
          return;
        }

        await _categoryService.updateCategory(
          id: category.id,
          name: nameController.text.trim(),
          description: descriptionController.text.trim().isEmpty
              ? null
              : descriptionController.text.trim(),
        );

        await _loadCategories();

        if (mounted) {
          Helpers.showSuccessSnackbar(context, 'Category updated successfully');
        }
      } catch (e) {
        if (mounted) {
          Helpers.showErrorSnackbar(
            context,
            'Error updating category: ${e.toString()}',
          );
        }
      }
    }
  }

  Future<void> _deleteCategory(CategoryModel category) async {
    final hasPermission = await _permissionService.hasPermission(
      Permission.deleteCategory,
    );

    if (!mounted) return;

    if (!hasPermission) {
      Helpers.showErrorSnackbar(
        context,
        'You do not have permission to delete categories',
      );
      return;
    }

    // Check if category has items
    final itemCount = await _categoryService.getItemCountForCategory(
      category.id,
    );

    if (!mounted) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.grey[900],
        title: const Row(
          children: [
            Icon(Icons.warning, color: Colors.orange),
            SizedBox(width: 12),
            Text('Delete Category', style: TextStyle(color: Colors.white)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Are you sure you want to delete "${category.name}"?',
              style: const TextStyle(color: Colors.white),
            ),
            const SizedBox(height: 16),
            if (category.subcategories.isNotEmpty)
              Text(
                'This will also delete ${category.subcategories.length} subcategory(ies).',
                style: const TextStyle(color: Colors.orange),
              ),
            if (itemCount > 0)
              Text(
                'Warning: $itemCount item(s) are assigned to this category.',
                style: const TextStyle(
                  color: Colors.red,
                  fontWeight: FontWeight.bold,
                ),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await _categoryService.deleteCategory(category.id);
        await _loadCategories();

        if (mounted) {
          Helpers.showSuccessSnackbar(context, 'Category deleted successfully');
        }
      } catch (e) {
        if (mounted) {
          Helpers.showErrorSnackbar(
            context,
            'Error deleting category: ${e.toString()}',
          );
        }
      }
    }
  }

  Future<void> _showCreateSubcategoryDialog(CategoryModel category) async {
    final hasPermission = await _permissionService.hasPermission(
      Permission.createSubcategory,
    );

    if (!mounted) return;

    if (!hasPermission) {
      Helpers.showErrorSnackbar(
        context,
        'You do not have permission to create subcategories',
      );
      return;
    }

    final nameController = TextEditingController();
    final descriptionController = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.grey[900],
        title: Text(
          'Create Subcategory in "${category.name}"',
          style: const TextStyle(color: Colors.white),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CustomTextField(
                label: 'Subcategory Name',
                hint: 'Enter subcategory name',
                controller: nameController,
              ),
              const SizedBox(height: 16),
              CustomTextField(
                label: 'Description (Optional)',
                hint: 'Enter description',
                controller: descriptionController,
                maxLines: 3,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppConstants.primaryColor,
            ),
            child: const Text('Create'),
          ),
        ],
      ),
    );

    if (confirmed == true && nameController.text.trim().isNotEmpty) {
      try {
        // Check if name already exists in this category
        final nameExists = await _categoryService.subcategoryNameExists(
          category.id,
          nameController.text.trim(),
        );
        if (nameExists) {
          if (mounted) {
            Helpers.showErrorSnackbar(
              context,
              'A subcategory with this name already exists in this category',
            );
          }
          return;
        }

        await _categoryService.createSubcategory(
          categoryId: category.id,
          name: nameController.text.trim(),
          description: descriptionController.text.trim().isEmpty
              ? null
              : descriptionController.text.trim(),
        );

        await _loadCategories();

        if (mounted) {
          Helpers.showSuccessSnackbar(
            context,
            'Subcategory created successfully',
          );
        }
      } catch (e) {
        if (mounted) {
          Helpers.showErrorSnackbar(
            context,
            'Error creating subcategory: ${e.toString()}',
          );
        }
      }
    }
  }

  Future<void> _showEditSubcategoryDialog(
    CategoryModel category,
    SubcategoryModel subcategory,
  ) async {
    final hasPermission = await _permissionService.hasPermission(
      Permission.editSubcategory,
    );

    if (!mounted) return;

    if (!hasPermission) {
      Helpers.showErrorSnackbar(
        context,
        'You do not have permission to edit subcategories',
      );
      return;
    }

    final nameController = TextEditingController(text: subcategory.name);
    final descriptionController = TextEditingController(
      text: subcategory.description ?? '',
    );

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.grey[900],
        title: const Text(
          'Edit Subcategory',
          style: TextStyle(color: Colors.white),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CustomTextField(
                label: 'Subcategory Name',
                hint: 'Enter subcategory name',
                controller: nameController,
              ),
              const SizedBox(height: 16),
              CustomTextField(
                label: 'Description (Optional)',
                hint: 'Enter description',
                controller: descriptionController,
                maxLines: 3,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppConstants.primaryColor,
            ),
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (confirmed == true && nameController.text.trim().isNotEmpty) {
      try {
        // Check if name already exists (excluding current subcategory)
        final nameExists = await _categoryService.subcategoryNameExists(
          category.id,
          nameController.text.trim(),
          excludeId: subcategory.id,
        );
        if (nameExists) {
          if (mounted) {
            Helpers.showErrorSnackbar(
              context,
              'A subcategory with this name already exists in this category',
            );
          }
          return;
        }

        await _categoryService.updateSubcategory(
          id: subcategory.id,
          name: nameController.text.trim(),
          description: descriptionController.text.trim().isEmpty
              ? null
              : descriptionController.text.trim(),
        );

        await _loadCategories();

        if (mounted) {
          Helpers.showSuccessSnackbar(
            context,
            'Subcategory updated successfully',
          );
        }
      } catch (e) {
        if (mounted) {
          Helpers.showErrorSnackbar(
            context,
            'Error updating subcategory: ${e.toString()}',
          );
        }
      }
    }
  }

  Future<void> _deleteSubcategory(SubcategoryModel subcategory) async {
    final hasPermission = await _permissionService.hasPermission(
      Permission.deleteSubcategory,
    );

    if (!mounted) return;

    if (!hasPermission) {
      Helpers.showErrorSnackbar(
        context,
        'You do not have permission to delete subcategories',
      );
      return;
    }

    // Check if subcategory has items
    final itemCount = await _categoryService.getItemCountForSubcategory(
      subcategory.id,
    );

    if (!mounted) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.grey[900],
        title: const Row(
          children: [
            Icon(Icons.warning, color: Colors.orange),
            SizedBox(width: 12),
            Text('Delete Subcategory', style: TextStyle(color: Colors.white)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Are you sure you want to delete "${subcategory.name}"?',
              style: const TextStyle(color: Colors.white),
            ),
            const SizedBox(height: 16),
            if (itemCount > 0)
              Text(
                'Warning: $itemCount item(s) are assigned to this subcategory.',
                style: const TextStyle(
                  color: Colors.red,
                  fontWeight: FontWeight.bold,
                ),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await _categoryService.deleteSubcategory(subcategory.id);
        await _loadCategories();

        if (mounted) {
          Helpers.showSuccessSnackbar(
            context,
            'Subcategory deleted successfully',
          );
        }
      } catch (e) {
        if (mounted) {
          Helpers.showErrorSnackbar(
            context,
            'Error deleting subcategory: ${e.toString()}',
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Category Management')),
        drawer: AppDrawer(
          currentUser: _currentUser,
          currentScreen: 'category_management',
        ),
        body: const Center(
          child: LoadingIndicator(message: 'Loading categories...'),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Category Management'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadCategories,
            tooltip: 'Refresh',
          ),
        ],
      ),
      drawer: AppDrawer(
        currentUser: _currentUser,
        currentScreen: 'category_management',
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showCreateCategoryDialog,
        icon: const Icon(Icons.add),
        label: const Text('New Category'),
        backgroundColor: AppConstants.primaryColor,
      ),
      body: Container(
        decoration: BoxDecoration(
          image: DecorationImage(
            image: AssetImage(AppConstants.coverPath),
            fit: BoxFit.cover,
            colorFilter: ColorFilter.mode(
              Colors.black.withValues(alpha: 150),
              BlendMode.darken,
            ),
          ),
        ),
        child: _errorMessage != null
            ? Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.error, color: Colors.red, size: 64),
                    const SizedBox(height: 16),
                    Text(
                      _errorMessage!,
                      style: const TextStyle(color: Colors.white, fontSize: 16),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),
                    CustomButton(
                      text: 'Retry',
                      onPressed: _loadCategories,
                      icon: Icons.refresh,
                    ),
                  ],
                ),
              )
            : _categories.isEmpty
            ? Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.category, color: Colors.grey[600], size: 64),
                    const SizedBox(height: 16),
                    const Text(
                      'No categories yet',
                      style: TextStyle(color: Colors.white, fontSize: 18),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Create your first category to get started',
                      style: TextStyle(color: Colors.white70, fontSize: 14),
                    ),
                  ],
                ),
              )
            : ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: _categories.length,
                itemBuilder: (context, index) {
                  final category = _categories[index];
                  return _buildCategoryCard(category);
                },
              ),
      ),
    );
  }

  Widget _buildCategoryCard(CategoryModel category) {
    return CustomCard(
      useGlassmorphism: true,
      margin: const EdgeInsets.only(bottom: 16),
      child: ExpansionTile(
        leading: Icon(Icons.folder, color: AppConstants.primaryColor, size: 32),
        title: Text(
          category.name,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        subtitle: category.description != null
            ? Text(
                category.description!,
                style: const TextStyle(color: Colors.white70, fontSize: 14),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              )
            : null,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (category.subcategories.isNotEmpty)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.blue.withValues(alpha: 0.3 * 255),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${category.subcategories.length} sub',
                  style: const TextStyle(color: Colors.white, fontSize: 12),
                ),
              ),
            const SizedBox(width: 8),
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert, color: Colors.white),
              onSelected: (value) {
                switch (value) {
                  case 'edit':
                    _showEditCategoryDialog(category);
                    break;
                  case 'add_sub':
                    _showCreateSubcategoryDialog(category);
                    break;
                  case 'delete':
                    _deleteCategory(category);
                    break;
                }
              },
              itemBuilder: (context) => [
                const PopupMenuItem(
                  value: 'edit',
                  child: Row(
                    children: [
                      Icon(Icons.edit, size: 20),
                      SizedBox(width: 12),
                      Text('Edit Category'),
                    ],
                  ),
                ),
                const PopupMenuItem(
                  value: 'add_sub',
                  child: Row(
                    children: [
                      Icon(Icons.add, size: 20),
                      SizedBox(width: 12),
                      Text('Add Subcategory'),
                    ],
                  ),
                ),
                const PopupMenuItem(
                  value: 'delete',
                  child: Row(
                    children: [
                      Icon(Icons.delete, color: Colors.red, size: 20),
                      SizedBox(width: 12),
                      Text(
                        'Delete Category',
                        style: TextStyle(color: Colors.red),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
        children: [
          if (category.subcategories.isEmpty)
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Center(
                child: Column(
                  children: [
                    Icon(
                      Icons.subdirectory_arrow_right,
                      color: Colors.grey[600],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'No subcategories',
                      style: TextStyle(color: Colors.grey[400], fontSize: 14),
                    ),
                    const SizedBox(height: 8),
                    TextButton.icon(
                      onPressed: () => _showCreateSubcategoryDialog(category),
                      icon: const Icon(Icons.add, size: 16),
                      label: const Text('Add Subcategory'),
                    ),
                  ],
                ),
              ),
            )
          else
            ...category.subcategories.map((subcategory) {
              return ListTile(
                leading: Icon(
                  Icons.subdirectory_arrow_right,
                  color: Colors.blue[300],
                ),
                title: Text(
                  subcategory.name,
                  style: const TextStyle(color: Colors.white),
                ),
                subtitle: subcategory.description != null
                    ? Text(
                        subcategory.description!,
                        style: const TextStyle(
                          color: Colors.white60,
                          fontSize: 12,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      )
                    : null,
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(
                        Icons.edit,
                        color: Colors.orange,
                        size: 20,
                      ),
                      onPressed: () =>
                          _showEditSubcategoryDialog(category, subcategory),
                      tooltip: 'Edit',
                    ),
                    IconButton(
                      icon: const Icon(
                        Icons.delete,
                        color: Colors.red,
                        size: 20,
                      ),
                      onPressed: () => _deleteSubcategory(subcategory),
                      tooltip: 'Delete',
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../models/user_model.dart';
import '../services/cache_service.dart';
import '../services/permission_service.dart';
import '../services/category_database_setup.dart';
import '../services/settings_database_setup.dart';
import '../services/database_backup_service.dart';
import '../services/quote_approval_workflow_service.dart';
import '../services/auth_service.dart';
import '../models/permission_model_v2.dart';
import '../utils/constants.dart';
import '../utils/supabase_config.dart';
import '../utils/helpers.dart';
import '../utils/logger.dart';
import '../widgets/app_drawer.dart';
import '../widgets/custom_card.dart';
import '../widgets/loading_indicator.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// System Administration Screen
/// Only accessible by Super Admins
/// Provides system-wide management tools including cache clearing
class SystemAdminScreen extends StatefulWidget {
  final UserModel? currentUser;

  const SystemAdminScreen({super.key, this.currentUser});

  @override
  State<SystemAdminScreen> createState() => _SystemAdminScreenState();
}

class _SystemAdminScreenState extends State<SystemAdminScreen> {
  final CacheService _cacheService = CacheService();
  final PermissionService _permissionService = PermissionService();
  final DatabaseBackupService _backupService = DatabaseBackupService();
  final QuoteApprovalWorkflowService _workflowService = QuoteApprovalWorkflowService();
  final AuthService _authService = AuthService();

  bool _isLoading = true;
  bool _isSuperAdmin = false;
  
  // Workflow settings state
  bool _workflowEnabled = false;
  List<String> _approverUserIds = [];
  List<UserModel> _allAdmins = [];
  bool _isLoadingWorkflowSettings = false;
  bool _isSavingWorkflowSettings = false;
  bool _canViewDatabaseStats = false;
  bool _canBackupDatabase = false;
  bool _canRestoreDatabase = false;
  bool _isClearingCache = false;
  bool _isSettingUpCategories = false;
  bool _categoryTablesExist = false;
  bool _isSettingUpSettings = false;
  bool _settingsTablesExist = false;
  bool _isExportingDatabase = false;
  bool _isImportingDatabase = false;
  bool _isRunningBackup = false;
  bool _isRunningMaintenance = false;
  bool _canRunMaintenance = false;
  Map<String, dynamic>? _cacheStats;
  Map<String, int>? _cacheBreakdown;
  Map<String, int>? _databaseStats;
  static final Logger _logger = Logger.getLogger('SystemAdminScreen');

  @override
  void initState() {
    super.initState();
    _checkAccess();
  }

  Future<void> _checkAccess() async {
    setState(() {
      _isLoading = true;
    });

    try {
      // Check if user has any system admin permissions
      final canAccessSystemAdmin = await _permissionService.hasAnyPermission([
        Permission.clearCache,
        Permission.runSystemMaintenance,
        Permission.backupDatabase,
        Permission.restoreDatabase,
        Permission.viewDatabaseStats,
      ]);

      if (!canAccessSystemAdmin) {
        // Not authorized - show error and navigate back
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Access Denied: You do not have permission to access System Administration',
              ),
              backgroundColor: Colors.red,
              duration: Duration(seconds: 3),
            ),
          );
          Navigator.of(context).pop();
        }
        return;
      }

      // Check specific permissions for database operations
      final canViewStats = await _permissionService.hasPermission(
        Permission.viewDatabaseStats,
      );
      final canBackup = await _permissionService.hasPermission(
        Permission.backupDatabase,
      );
      final canRestore = await _permissionService.hasPermission(
        Permission.restoreDatabase,
      );
      final canRunMaintenance = await _permissionService.hasPermission(
        Permission.runSystemMaintenance,
      );

      // Check if user is super admin
      final isSuperAdmin = await _permissionService.isSuperAdmin();
      
      // Load cache statistics
      final stats = _cacheService.getStats();
      final breakdown = _cacheService.getCacheBreakdown();

      // Load workflow settings if super admin
      if (isSuperAdmin) {
        await _loadWorkflowSettings();
        await _loadAllAdmins();
      }

      // Check if category tables exist
      await _checkCategoryTables();

      // Check if settings tables exist
      await _checkSettingsTables();

      // Load database statistics (permission-based)
      Map<String, int>? dbStats;
      if (canViewStats) {
        try {
          dbStats = await _backupService.getDatabaseStats();
        } catch (e) {
          // Silently fail if can't get stats
        }
      }

      setState(() {
        _isSuperAdmin = isSuperAdmin;
        _canViewDatabaseStats = canViewStats;
        _canBackupDatabase = canBackup;
        _canRestoreDatabase = canRestore;
        _canRunMaintenance = canRunMaintenance;
        _cacheStats = stats;
        _cacheBreakdown = breakdown;
        _databaseStats = dbStats;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error checking access: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
        Navigator.of(context).pop();
      }
    }
  }

  Future<void> _refreshStats() async {
    final stats = _cacheService.getStats();
    final breakdown = _cacheService.getCacheBreakdown();

    setState(() {
      _cacheStats = stats;
      _cacheBreakdown = breakdown;
    });
  }

  Future<void> _clearAllCache() async {
    // Show confirmation dialog
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.warning, color: Colors.orange),
            SizedBox(width: 12),
            Text('Clear All Cache?'),
          ],
        ),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'This will clear cache for ALL users system-wide.',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 16),
            Text('This action will:'),
            SizedBox(height: 8),
            Text('• Clear all user preferences'),
            Text('• Clear all cached data'),
            Text('• Clear all search history'),
            Text('• Force all users to fetch fresh data'),
            SizedBox(height: 16),
            Text(
              'Use this after database migrations, bulk imports, or system-wide sync issues.',
              style: TextStyle(fontSize: 12, fontStyle: FontStyle.italic),
            ),
            SizedBox(height: 16),
            Text(
              'Are you sure you want to continue?',
              style: TextStyle(fontWeight: FontWeight.bold, color: Colors.red),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Clear All Cache'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() {
      _isClearingCache = true;
    });

    try {
      // Clear all cache
      final entriesCleared = _cacheService.clearAllCache();

      // Refresh stats
      await _refreshStats();

      setState(() {
        _isClearingCache = false;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'System-wide cache cleared successfully! ($entriesCleared entries removed)',
            ),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 4),
          ),
        );
      }
    } catch (e) {
      setState(() {
        _isClearingCache = false;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error clearing cache: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _setupCategoryTables() async {
    setState(() {
      _isSettingUpCategories = true;
    });

    try {
      // Get Supabase configuration
      final supabaseUrl = SupabaseConfig.supabaseUrl;
      final supabaseServiceKey = SupabaseConfig.supabaseServiceRoleKey;
      final supabaseAnonKey = SupabaseConfig.supabaseAnonKey;

      if (supabaseUrl.isEmpty ||
          supabaseServiceKey == null ||
          supabaseServiceKey.isEmpty ||
          supabaseAnonKey.isEmpty) {
        throw Exception(
          'Supabase configuration is missing. Please check storage_config_service.dart',
        );
      }

      // Setup category tables
      await CategoryDatabaseSetup.setupCategoryTables(
        supabaseUrl: supabaseUrl,
        supabaseServiceRoleKey: supabaseServiceKey,
        supabaseAnonKey: supabaseAnonKey,
      );

      setState(() {
        _categoryTablesExist = true;
        _isSettingUpCategories = false;
      });

      if (mounted) {
        Helpers.showSuccessSnackbar(
          context,
          'Category tables created successfully! You can now use Category Management.',
        );
      }
    } catch (e) {
      setState(() {
        _isSettingUpCategories = false;
      });

      if (mounted) {
        Helpers.showErrorSnackbar(
          context,
          'Error setting up category tables: ${e.toString()}',
        );
      }
    }
  }

  Future<void> _checkCategoryTables() async {
    try {
      final supabaseUrl = SupabaseConfig.supabaseUrl;
      final supabaseAnonKey = SupabaseConfig.supabaseAnonKey;

      if (supabaseUrl.isEmpty || supabaseAnonKey.isEmpty) {
        return;
      }

      final exists = await CategoryDatabaseSetup.verifyCategoryTables(
        supabaseUrl: supabaseUrl,
        supabaseAnonKey: supabaseAnonKey,
      );

      setState(() {
        _categoryTablesExist = exists;
      });
    } catch (e) {
      // Silently fail - tables probably don't exist yet
      setState(() {
        _categoryTablesExist = false;
      });
    }
  }

  Future<void> _checkSettingsTables() async {
    try {
      final supabaseUrl = SupabaseConfig.supabaseUrl;
      final supabaseAnonKey = SupabaseConfig.supabaseAnonKey;

      if (supabaseUrl.isEmpty || supabaseAnonKey.isEmpty) {
        return;
      }

      final exists = await SettingsDatabaseSetup.verifySettingsTables(
        supabaseUrl: supabaseUrl,
        supabaseAnonKey: supabaseAnonKey,
      );

      setState(() {
        _settingsTablesExist = exists;
      });
    } catch (e) {
      // Silently fail - tables probably don't exist yet
      setState(() {
        _settingsTablesExist = false;
      });
    }
  }

  Future<void> _setupSettingsTables() async {
    setState(() {
      _isSettingUpSettings = true;
    });

    try {
      // Get Supabase configuration
      final supabaseUrl = SupabaseConfig.supabaseUrl;
      final supabaseServiceKey = SupabaseConfig.supabaseServiceRoleKey;
      final supabaseAnonKey = SupabaseConfig.supabaseAnonKey;

      if (supabaseUrl.isEmpty ||
          supabaseServiceKey == null ||
          supabaseServiceKey.isEmpty ||
          supabaseAnonKey.isEmpty) {
        throw Exception(
          'Supabase configuration is missing. Please check storage_config_service.dart',
        );
      }

      // Setup settings tables
      await SettingsDatabaseSetup.setupSettingsTables(
        supabaseUrl: supabaseUrl,
        supabaseServiceRoleKey: supabaseServiceKey,
        supabaseAnonKey: supabaseAnonKey,
      );

      setState(() {
        _settingsTablesExist = true;
        _isSettingUpSettings = false;
      });

      if (mounted) {
        Helpers.showSuccessSnackbar(
          context,
          'Settings tables created successfully! You can now use System Settings.',
        );
      }
    } catch (e) {
      setState(() {
        _isSettingUpSettings = false;
      });

      if (mounted) {
        Helpers.showErrorSnackbar(
          context,
          'Error setting up settings tables: ${e.toString()}',
        );
      }
    }
  }

  Future<void> _exportDatabase() async {
    setState(() {
      _isExportingDatabase = true;
    });

    try {
      await _backupService.exportDatabase();

      setState(() {
        _isExportingDatabase = false;
      });

      if (mounted) {
        Helpers.showSuccessSnackbar(context, 'Database exported successfully!');
      }
    } catch (e) {
      setState(() {
        _isExportingDatabase = false;
      });

      if (mounted) {
        Helpers.showErrorSnackbar(
          context,
          'Error exporting database: ${e.toString()}',
        );
      }
    }
  }

  /// Call backup-database edge function
  Future<void> _runBackup() async {
    // Check permission
    final canBackup = await _permissionService.hasPermission(
      Permission.backupDatabase,
    );
    if (!canBackup) {
      if (mounted) {
        Helpers.showErrorSnackbar(context, 'No permission to backup database');
      }
      return;
    }

    if (!mounted) return;

    // Show confirmation dialog
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.grey[900],
        title: const Row(
          children: [
            Icon(Icons.backup, color: Colors.blue),
            SizedBox(width: 12),
            Text('Run Database Backup?', style: TextStyle(color: Colors.white)),
          ],
        ),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'This will create a backup of critical database tables.',
              style: TextStyle(color: Colors.white),
            ),
            SizedBox(height: 16),
            Text(
              'The backup will be:',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            Text(
              '• Compressed and stored in Supabase Storage',
              style: TextStyle(color: Colors.white70),
            ),
            Text(
              '• Uploaded to Microsoft OneDrive (if configured)',
              style: TextStyle(color: Colors.white70),
            ),
            Text(
              '• Kept for 30 days (automatic rotation)',
              style: TextStyle(color: Colors.white70),
            ),
            SizedBox(height: 16),
            Text(
              'This may take a few minutes. Continue?',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.blue),
            child: const Text('Run Backup'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() {
      _isRunningBackup = true;
    });

    try {
      _logger.i('Calling backup-database edge function');

      final response = await http
          .post(
            Uri.parse(
              '${SupabaseConfig.supabaseUrl}/functions/v1/backup-database',
            ),
            headers: {
              'Content-Type': 'application/json',
              'Authorization':
                  'Bearer ${SupabaseConfig.supabaseServiceRoleKey}',
            },
            body: jsonEncode({}),
          )
          .timeout(const Duration(minutes: 5));

      if (response.statusCode == 200) {
        final result = jsonDecode(response.body);
        _logger.i('Backup completed: $result');

        if (mounted) {
          Helpers.showSuccessSnackbar(
            context,
            'Database backup completed successfully! Backup saved to storage.',
          );
        }
      } else {
        throw Exception(
          'Backup failed: ${response.statusCode} - ${response.body}',
        );
      }
    } catch (e) {
      _logger.e('Error running backup: $e');
      if (mounted) {
        Helpers.showErrorSnackbar(
          context,
          'Error running backup: ${e.toString()}',
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isRunningBackup = false;
        });
      }
    }
  }

  /// Call data-cleanup edge function (run system maintenance)
  Future<void> _runMaintenance() async {
    // Check permission
    final canRunMaintenance = await _permissionService.hasPermission(
      Permission.runSystemMaintenance,
    );
    if (!canRunMaintenance) {
      if (mounted) {
        Helpers.showErrorSnackbar(
          context,
          'No permission to run system maintenance',
        );
      }
      return;
    }

    if (!mounted) return;

    // Show confirmation dialog
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.grey[900],
        title: const Row(
          children: [
            Icon(Icons.build, color: Colors.orange),
            SizedBox(width: 12),
            Text(
              'Run System Maintenance?',
              style: TextStyle(color: Colors.white),
            ),
          ],
        ),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'This will perform automated data cleanup and maintenance.',
              style: TextStyle(color: Colors.white),
            ),
            SizedBox(height: 16),
            Text(
              'Maintenance tasks:',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            Text(
              '• Archive old audit logs (>1 year)',
              style: TextStyle(color: Colors.white70),
            ),
            Text(
              '• Delete old read notifications (>90 days)',
              style: TextStyle(color: Colors.white70),
            ),
            Text(
              '• Clean up old PIN reset requests (>7 days)',
              style: TextStyle(color: Colors.white70),
            ),
            SizedBox(height: 16),
            Text(
              'Note: System logs deletion requires manual execution.',
              style: TextStyle(
                fontSize: 12,
                fontStyle: FontStyle.italic,
                color: Colors.white70,
              ),
            ),
            SizedBox(height: 16),
            Text(
              'Continue?',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
            child: const Text('Run Maintenance'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() {
      _isRunningMaintenance = true;
    });

    try {
      _logger.i('Calling data-cleanup edge function');

      final response = await http
          .post(
            Uri.parse(
              '${SupabaseConfig.supabaseUrl}/functions/v1/data-cleanup',
            ),
            headers: {
              'Content-Type': 'application/json',
              'Authorization':
                  'Bearer ${SupabaseConfig.supabaseServiceRoleKey}',
            },
            body: jsonEncode({}),
          )
          .timeout(const Duration(minutes: 5));

      if (response.statusCode == 200) {
        final result = jsonDecode(response.body);
        _logger.i('Maintenance completed: $result');

        if (mounted) {
          Helpers.showSuccessSnackbar(
            context,
            'System maintenance completed successfully!',
          );
        }
      } else {
        throw Exception(
          'Maintenance failed: ${response.statusCode} - ${response.body}',
        );
      }
    } catch (e) {
      _logger.e('Error running maintenance: $e');
      if (mounted) {
        Helpers.showErrorSnackbar(
          context,
          'Error running maintenance: ${e.toString()}',
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isRunningMaintenance = false;
        });
      }
    }
  }

  Future<void> _importDatabase() async {
    // Show confirmation dialog
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.grey[900],
        title: const Row(
          children: [
            Icon(Icons.warning, color: Colors.orange),
            SizedBox(width: 12),
            Text('Import Database?', style: TextStyle(color: Colors.white)),
          ],
        ),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'This will import data from a backup file.',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            SizedBox(height: 16),
            Text(
              '⚠️ Existing records will be updated',
              style: TextStyle(color: Colors.white70),
            ),
            Text(
              '⚠️ New records will be added',
              style: TextStyle(color: Colors.white70),
            ),
            Text(
              '⚠️ This action cannot be undone',
              style: TextStyle(color: Colors.white70),
            ),
            SizedBox(height: 16),
            Text(
              'Are you sure you want to continue?',
              style: TextStyle(fontWeight: FontWeight.bold, color: Colors.red),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
            child: const Text('Import Database'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() {
      _isImportingDatabase = true;
    });

    try {
      final results = await _backupService.importDatabase();

      setState(() {
        _isImportingDatabase = false;
      });

      if (mounted) {
        final totalRecords = results.values.fold<int>(
          0,
          (sum, count) => sum + count,
        );
        Helpers.showSuccessSnackbar(
          context,
          'Database imported successfully! $totalRecords records imported.',
        );
      }
    } catch (e) {
      setState(() {
        _isImportingDatabase = false;
      });

      if (mounted) {
        Helpers.showErrorSnackbar(
          context,
          'Error importing database: ${e.toString()}',
        );
      }
    }
  }

  Future<void> _loadWorkflowSettings() async {
    setState(() {
      _isLoadingWorkflowSettings = true;
    });

    try {
      final settings = await _workflowService.getSettings();
      if (settings != null) {
        setState(() {
          _workflowEnabled = settings.isEnabled;
          _approverUserIds = settings.approverUserIds;
        });
      }
    } catch (e) {
      _logger.e('Error loading workflow settings: $e');
    } finally {
      setState(() {
        _isLoadingWorkflowSettings = false;
      });
    }
  }

  Future<void> _loadAllAdmins() async {
    try {
      final supabase = Supabase.instance.client;
      final response = await supabase
          .from('users')
          .select('id, first_name, last_name, email, is_admin')
          .eq('is_admin', true)
          .order('first_name');

      setState(() {
        _allAdmins = (response as List)
            .map((u) => UserModel(
                  id: u['id'] as String,
                  firstName: u['first_name'] as String? ?? '',
                  lastName: u['last_name'] as String? ?? '',
                  email: u['email'] as String?,
                  pin: '', // PIN not needed for display
                  isAdmin: u['is_admin'] as bool? ?? false,
                ))
            .toList();
      });
    } catch (e) {
      _logger.e('Error loading admins: $e');
    }
  }

  Future<void> _saveWorkflowSettings() async {
    setState(() {
      _isSavingWorkflowSettings = true;
    });

    try {
      final currentUser = await _authService.getCurrentUser();
      if (currentUser == null) {
        throw Exception('User not authenticated');
      }

      await _workflowService.updateSettings(
        isEnabled: _workflowEnabled,
        approverUserIds: _approverUserIds,
        updatedByUserId: currentUser.id,
      );

      if (mounted) {
        Helpers.showSuccessSnackbar(
          context,
          'Workflow settings saved successfully',
        );
      }
    } catch (e) {
      if (mounted) {
        Helpers.showErrorSnackbar(
          context,
          'Error saving workflow settings: ${e.toString()}',
        );
      }
    } finally {
      setState(() {
        _isSavingWorkflowSettings = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(title: const Text('System Administration')),
        drawer: AppDrawer(
          currentUser: widget.currentUser,
          currentScreen: 'system_admin',
        ),
        body: const Center(
          child: LoadingIndicator(message: 'Checking access...'),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('System Administration'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _refreshStats,
            tooltip: 'Refresh Statistics',
          ),
        ],
      ),
      drawer: AppDrawer(
        currentUser: widget.currentUser,
        currentScreen: 'system_admin',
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
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16.0),
          child: Center(
            child: Container(
              constraints: const BoxConstraints(maxWidth: 800),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header
                  Row(
                    children: [
                      Icon(
                        Icons.admin_panel_settings,
                        color: Colors.red[300],
                        size: 32,
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'System Administration',
                              style: TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                            Text(
                              'Super Admin Only',
                              style: TextStyle(
                                fontSize: 14,
                                color: Colors.red,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),

                  // Cache Statistics Card
                  const Text(
                    'Cache Statistics',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 8),
                  CustomCard(
                    useGlassmorphism: true,
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        children: [
                          _buildStatRow(
                            'Total Entries',
                            '${_cacheStats?['size'] ?? 0}',
                          ),
                          const Divider(color: Colors.white24),
                          _buildStatRow(
                            'Cache Hits',
                            '${_cacheStats?['hits'] ?? 0}',
                          ),
                          const Divider(color: Colors.white24),
                          _buildStatRow(
                            'Cache Misses',
                            '${_cacheStats?['misses'] ?? 0}',
                          ),
                          const Divider(color: Colors.white24),
                          _buildStatRow(
                            'Hit Rate',
                            '${_cacheStats?['hit_rate'] ?? '0.00%'}',
                          ),
                          const Divider(color: Colors.white24),
                          _buildStatRow(
                            'Evictions',
                            '${_cacheStats?['evictions'] ?? 0}',
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Cache Breakdown Card
                  const Text(
                    'Cache Breakdown by Type',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 8),
                  CustomCard(
                    useGlassmorphism: true,
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        children: [
                          _buildBreakdownRow(
                            'Users',
                            _cacheBreakdown?['users'] ?? 0,
                            Icons.person,
                          ),
                          const Divider(color: Colors.white24),
                          _buildBreakdownRow(
                            'Quotes',
                            _cacheBreakdown?['quotes'] ?? 0,
                            Icons.description,
                          ),
                          const Divider(color: Colors.white24),
                          _buildBreakdownRow(
                            'Clients',
                            _cacheBreakdown?['clients'] ?? 0,
                            Icons.business,
                          ),
                          const Divider(color: Colors.white24),
                          _buildBreakdownRow(
                            'Items',
                            _cacheBreakdown?['items'] ?? 0,
                            Icons.inventory,
                          ),
                          const Divider(color: Colors.white24),
                          _buildBreakdownRow(
                            'Preferences',
                            _cacheBreakdown?['preferences'] ?? 0,
                            Icons.settings,
                          ),
                          const Divider(color: Colors.white24),
                          _buildBreakdownRow(
                            'Search History',
                            _cacheBreakdown?['search'] ?? 0,
                            Icons.search,
                          ),
                          const Divider(color: Colors.white24),
                          _buildBreakdownRow(
                            'Sessions',
                            _cacheBreakdown?['session'] ?? 0,
                            Icons.login,
                          ),
                          const Divider(color: Colors.white24),
                          _buildBreakdownRow(
                            'Other',
                            _cacheBreakdown?['other'] ?? 0,
                            Icons.more_horiz,
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 24),

                  // System-Wide Cache Clearing
                  const Text(
                    'System-Wide Cache Management',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 8),
                  CustomCard(
                    useGlassmorphism: true,
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.warning,
                                color: Colors.orange[300],
                                size: 32,
                              ),
                              const SizedBox(width: 12),
                              const Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Clear All Cache (System-Wide)',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: Colors.white,
                                        fontSize: 16,
                                      ),
                                    ),
                                    SizedBox(height: 4),
                                    Text(
                                      'This will clear cache for ALL users and force a system-wide refresh.',
                                      style: TextStyle(
                                        color: Colors.white70,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.orange.withValues(alpha: 0.2 * 255),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: Colors.orange.withValues(
                                  alpha: 0.5 * 255,
                                ),
                              ),
                            ),
                            child: const Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Use this after:',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                  ),
                                ),
                                SizedBox(height: 8),
                                Text(
                                  '• Database migrations',
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: 13,
                                  ),
                                ),
                                Text(
                                  '• Bulk data imports',
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: 13,
                                  ),
                                ),
                                Text(
                                  '• System-wide sync issues',
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: 13,
                                  ),
                                ),
                                Text(
                                  '• Major system updates',
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: _isClearingCache
                                  ? null
                                  : _clearAllCache,
                              icon: _isClearingCache
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        valueColor:
                                            AlwaysStoppedAnimation<Color>(
                                              Colors.white,
                                            ),
                                      ),
                                    )
                                  : const Icon(Icons.delete_forever),
                              label: Text(
                                _isClearingCache
                                    ? 'Clearing All Cache...'
                                    : 'Clear All Cache',
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.red,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 16,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 32),

                  // Category Database Setup
                  const Text(
                    'Database Setup',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 8),
                  CustomCard(
                    useGlassmorphism: true,
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                _categoryTablesExist
                                    ? Icons.check_circle
                                    : Icons.storage,
                                color: _categoryTablesExist
                                    ? Colors.green[300]
                                    : Colors.blue[300],
                                size: 32,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _categoryTablesExist
                                          ? 'Category Tables Ready'
                                          : 'Setup Category Tables',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: Colors.white,
                                        fontSize: 16,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      _categoryTablesExist
                                          ? 'Category Management is ready to use!'
                                          : 'Create database tables for Category Management feature.',
                                      style: const TextStyle(
                                        color: Colors.white70,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          if (!_categoryTablesExist) ...[
                            const SizedBox(height: 16),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Colors.blue.withValues(alpha: 0.2 * 255),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: Colors.blue.withValues(
                                    alpha: 0.5 * 255,
                                  ),
                                ),
                              ),
                              child: const Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'This will create:',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                    ),
                                  ),
                                  SizedBox(height: 8),
                                  Text(
                                    '• categories table',
                                    style: TextStyle(
                                      color: Colors.white70,
                                      fontSize: 13,
                                    ),
                                  ),
                                  Text(
                                    '• subcategories table',
                                    style: TextStyle(
                                      color: Colors.white70,
                                      fontSize: 13,
                                    ),
                                  ),
                                  Text(
                                    '• Indexes for performance',
                                    style: TextStyle(
                                      color: Colors.white70,
                                      fontSize: 13,
                                    ),
                                  ),
                                  Text(
                                    '• Row Level Security policies',
                                    style: TextStyle(
                                      color: Colors.white70,
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton.icon(
                                onPressed: _isSettingUpCategories
                                    ? null
                                    : _setupCategoryTables,
                                icon: _isSettingUpCategories
                                    ? const SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          valueColor:
                                              AlwaysStoppedAnimation<Color>(
                                                Colors.white,
                                              ),
                                        ),
                                      )
                                    : const Icon(Icons.add_circle),
                                label: Text(
                                  _isSettingUpCategories
                                      ? 'Creating Tables...'
                                      : 'Create Category Tables',
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.blue,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 16,
                                  ),
                                ),
                              ),
                            ),
                          ] else ...[
                            const SizedBox(height: 16),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Colors.green.withValues(
                                  alpha: 0.2 * 255,
                                ),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: Colors.green.withValues(
                                    alpha: 0.5 * 255,
                                  ),
                                ),
                              ),
                              child: const Row(
                                children: [
                                  Icon(
                                    Icons.check_circle,
                                    color: Colors.green,
                                    size: 20,
                                  ),
                                  SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      'Category Management is ready! Access it from the app drawer.',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 32),

                  // Settings Tables Setup
                  const Text(
                    'Settings Tables Setup',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 8),
                  CustomCard(
                    useGlassmorphism: true,
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                _settingsTablesExist
                                    ? Icons.check_circle
                                    : Icons.settings,
                                color: _settingsTablesExist
                                    ? Colors.green[300]
                                    : Colors.orange[300],
                                size: 32,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _settingsTablesExist
                                          ? 'Settings Tables Ready'
                                          : 'Setup Settings Tables',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: Colors.white,
                                        fontSize: 16,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      _settingsTablesExist
                                          ? 'System Settings is ready to use!'
                                          : 'Create database tables for Tax, Company, and Email settings.',
                                      style: const TextStyle(
                                        color: Colors.white70,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          if (!_settingsTablesExist) ...[
                            const SizedBox(height: 16),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Colors.orange.withValues(
                                  alpha: 0.2 * 255,
                                ),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: Colors.orange.withValues(
                                    alpha: 0.5 * 255,
                                  ),
                                ),
                              ),
                              child: const Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'This will create:',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                    ),
                                  ),
                                  SizedBox(height: 8),
                                  Text(
                                    '• tax_settings table',
                                    style: TextStyle(
                                      color: Colors.white70,
                                      fontSize: 13,
                                    ),
                                  ),
                                  Text(
                                    '• company_settings table',
                                    style: TextStyle(
                                      color: Colors.white70,
                                      fontSize: 13,
                                    ),
                                  ),
                                  Text(
                                    '• email_settings table',
                                    style: TextStyle(
                                      color: Colors.white70,
                                      fontSize: 13,
                                    ),
                                  ),
                                  Text(
                                    '• Row Level Security policies',
                                    style: TextStyle(
                                      color: Colors.white70,
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton.icon(
                                onPressed: _isSettingUpSettings
                                    ? null
                                    : _setupSettingsTables,
                                icon: _isSettingUpSettings
                                    ? const SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          valueColor:
                                              AlwaysStoppedAnimation<Color>(
                                                Colors.white,
                                              ),
                                        ),
                                      )
                                    : const Icon(Icons.add_circle),
                                label: Text(
                                  _isSettingUpSettings
                                      ? 'Creating Tables...'
                                      : 'Create Settings Tables',
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.orange,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 16,
                                  ),
                                ),
                              ),
                            ),
                          ] else ...[
                            const SizedBox(height: 16),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Colors.green.withValues(
                                  alpha: 0.2 * 255,
                                ),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: Colors.green.withValues(
                                    alpha: 0.5 * 255,
                                  ),
                                ),
                              ),
                              child: const Row(
                                children: [
                                  Icon(
                                    Icons.check_circle,
                                    color: Colors.green,
                                    size: 20,
                                  ),
                                  SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      'System Settings is ready! Access it from the app drawer.',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 32),

                  // Quote Approval Workflow Configuration (Super Admin Only)
                  if (_isSuperAdmin) ...[
                    const Text(
                      'Quote Approval Workflow Configuration',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 8),
                    CustomCard(
                      useGlassmorphism: true,
                      child: Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: _isLoadingWorkflowSettings
                            ? const Center(
                                child: Padding(
                                  padding: EdgeInsets.all(20.0),
                                  child: CircularProgressIndicator(),
                                ),
                              )
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // Enable/Disable Toggle
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            const Text(
                                              'Enable Quote Approval Workflow',
                                              style: TextStyle(
                                                fontWeight: FontWeight.bold,
                                                color: Colors.white,
                                                fontSize: 16,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              _workflowEnabled
                                                  ? 'Quotes require approval before download/conversion'
                                                  : 'Quotes can be downloaded/converted immediately',
                                              style: const TextStyle(
                                                color: Colors.white70,
                                                fontSize: 13,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Switch(
                                        value: _workflowEnabled,
                                        onChanged: (value) {
                                          setState(() {
                                            _workflowEnabled = value;
                                          });
                                        },
                                        activeThumbColor: Colors.green,
                                      ),
                                    ],
                                  ),
                                  if (_workflowEnabled) ...[
                                    const SizedBox(height: 24),
                                    const Divider(color: Colors.white24),
                                    const SizedBox(height: 16),
                                    const Text(
                                      'Select Approvers',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: Colors.white,
                                        fontSize: 16,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    const Text(
                                      'Select admins or super admins who can approve/reject quotes:',
                                      style: TextStyle(
                                        color: Colors.white70,
                                        fontSize: 13,
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    ..._allAdmins.map((admin) {
                                      final isSelected = _approverUserIds
                                          .contains(admin.id);
                                      return CheckboxListTile(
                                        title: Text(
                                          '${admin.firstName} ${admin.lastName}',
                                          style: const TextStyle(
                                            color: Colors.white,
                                          ),
                                        ),
                                        subtitle: Text(
                                          admin.email ?? '',
                                          style: const TextStyle(
                                            color: Colors.white70,
                                            fontSize: 12,
                                          ),
                                        ),
                                        value: isSelected,
                                        onChanged: (value) {
                                          setState(() {
                                            if (value == true) {
                                              _approverUserIds.add(admin.id);
                                            } else {
                                              _approverUserIds
                                                  .remove(admin.id);
                                            }
                                          });
                                        },
                                        activeColor: Colors.green,
                                        checkColor: Colors.white,
                                      );
                                    }),
                                    if (_allAdmins.isEmpty) ...[
                                      const Padding(
                                        padding: EdgeInsets.all(16.0),
                                        child: Text(
                                          'No admins found. Please ensure users have admin privileges.',
                                          style: TextStyle(
                                            color: Colors.white70,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                  const SizedBox(height: 24),
                                  SizedBox(
                                    width: double.infinity,
                                    child: ElevatedButton(
                                      onPressed: _isSavingWorkflowSettings
                                          ? null
                                          : _saveWorkflowSettings,
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: Colors.green,
                                        foregroundColor: Colors.white,
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 16,
                                        ),
                                      ),
                                      child: _isSavingWorkflowSettings
                                          ? const SizedBox(
                                              width: 20,
                                              height: 20,
                                              child:
                                                  CircularProgressIndicator(
                                                strokeWidth: 2,
                                                valueColor:
                                                    AlwaysStoppedAnimation<
                                                        Color>(
                                                  Colors.white,
                                                ),
                                              ),
                                            )
                                          : const Text('Save Settings'),
                                    ),
                                  ),
                                ],
                              ),
                      ),
                    ),
                  ] else ...[
                    // Show message for non-super admins
                    const Text(
                      'Quote Approval Workflow Configuration',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 8),
                    CustomCard(
                      useGlassmorphism: true,
                      child: Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.lock,
                              color: Colors.orange,
                              size: 32,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Super Admin Only',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white,
                                      fontSize: 16,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  const Text(
                                    'Quote approval workflow settings can only be changed by a super admin.\n\n'
                                    'If you need to change these settings, please contact support or ask your super admin.',
                                    style: TextStyle(
                                      color: Colors.white70,
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],

                  const SizedBox(height: 32),

                  // Database Backup & Restore (Permission-based)
                  if (_canBackupDatabase ||
                      _canRestoreDatabase ||
                      _canViewDatabaseStats) ...[
                    const Text(
                      'Database Management',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 8),
                    CustomCard(
                      useGlassmorphism: true,
                      child: Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.backup,
                                  color: Colors.purple[300],
                                  size: 32,
                                ),
                                const SizedBox(width: 12),
                                const Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Backup & Restore',
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          color: Colors.white,
                                          fontSize: 16,
                                        ),
                                      ),
                                      SizedBox(height: 4),
                                      Text(
                                        'Export and import database backups',
                                        style: TextStyle(
                                          color: Colors.white70,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            if (_canViewDatabaseStats &&
                                _databaseStats != null) ...[
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Colors.purple.withValues(
                                    alpha: 0.2 * 255,
                                  ),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: Colors.purple.withValues(
                                      alpha: 0.5 * 255,
                                    ),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Database Statistics:',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    ..._databaseStats!.entries.map(
                                      (entry) => Padding(
                                        padding: const EdgeInsets.only(
                                          bottom: 4,
                                        ),
                                        child: Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceBetween,
                                          children: [
                                            Text(
                                              '${entry.key}:',
                                              style: const TextStyle(
                                                color: Colors.white70,
                                                fontSize: 13,
                                              ),
                                            ),
                                            Text(
                                              '${entry.value} records',
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 13,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 16),
                            ],
                            Row(
                              children: [
                                if (_canBackupDatabase)
                                  Expanded(
                                    child: ElevatedButton.icon(
                                      onPressed: _isExportingDatabase
                                          ? null
                                          : _exportDatabase,
                                      icon: _isExportingDatabase
                                          ? const SizedBox(
                                              width: 20,
                                              height: 20,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                                valueColor:
                                                    AlwaysStoppedAnimation<
                                                      Color
                                                    >(Colors.white),
                                              ),
                                            )
                                          : const Icon(Icons.download),
                                      label: Text(
                                        _isExportingDatabase
                                            ? 'Exporting...'
                                            : 'Export Database',
                                      ),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: Colors.green,
                                        foregroundColor: Colors.white,
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 16,
                                        ),
                                      ),
                                    ),
                                  ),
                                if (_canBackupDatabase && _canRestoreDatabase)
                                  const SizedBox(width: 16),
                                if (_canRestoreDatabase)
                                  Expanded(
                                    child: ElevatedButton.icon(
                                      onPressed: _isImportingDatabase
                                          ? null
                                          : _importDatabase,
                                      icon: _isImportingDatabase
                                          ? const SizedBox(
                                              width: 20,
                                              height: 20,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                                valueColor:
                                                    AlwaysStoppedAnimation<
                                                      Color
                                                    >(Colors.white),
                                              ),
                                            )
                                          : const Icon(Icons.upload),
                                      label: Text(
                                        _isImportingDatabase
                                            ? 'Importing...'
                                            : 'Import Database',
                                      ),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: Colors.orange,
                                        foregroundColor: Colors.white,
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 16,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            if (_canBackupDatabase) ...[
                              const SizedBox(height: 16),
                              SizedBox(
                                width: double.infinity,
                                child: ElevatedButton.icon(
                                  onPressed: _isRunningBackup
                                      ? null
                                      : _runBackup,
                                  icon: _isRunningBackup
                                      ? const SizedBox(
                                          width: 20,
                                          height: 20,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            valueColor:
                                                AlwaysStoppedAnimation<Color>(
                                                  Colors.white,
                                                ),
                                          ),
                                        )
                                      : const Icon(Icons.cloud_download),
                                  label: Text(
                                    _isRunningBackup
                                        ? 'Running Backup...'
                                        : 'Run Cloud Backup (Edge Function)',
                                  ),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.blue,
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 16,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 32),
                  ],

                  // System Maintenance
                  if (_canRunMaintenance) ...[
                    const Text(
                      'System Maintenance',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 8),
                    CustomCard(
                      useGlassmorphism: true,
                      child: Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.build,
                                  color: Colors.orange[300],
                                  size: 32,
                                ),
                                const SizedBox(width: 12),
                                const Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Automated Data Cleanup',
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          color: Colors.white,
                                          fontSize: 16,
                                        ),
                                      ),
                                      SizedBox(height: 4),
                                      Text(
                                        'Run automated maintenance tasks',
                                        style: TextStyle(
                                          color: Colors.white70,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Colors.orange.withValues(
                                  alpha: 0.2 * 255,
                                ),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: Colors.orange.withValues(
                                    alpha: 0.5 * 255,
                                  ),
                                ),
                              ),
                              child: const Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Maintenance tasks:',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                    ),
                                  ),
                                  SizedBox(height: 8),
                                  Text(
                                    '• Archive old audit logs (>1 year)',
                                    style: TextStyle(
                                      color: Colors.white70,
                                      fontSize: 13,
                                    ),
                                  ),
                                  Text(
                                    '• Delete old read notifications (>90 days)',
                                    style: TextStyle(
                                      color: Colors.white70,
                                      fontSize: 13,
                                    ),
                                  ),
                                  Text(
                                    '• Clean up old PIN reset requests (>7 days)',
                                    style: TextStyle(
                                      color: Colors.white70,
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton.icon(
                                onPressed: _isRunningMaintenance
                                    ? null
                                    : _runMaintenance,
                                icon: _isRunningMaintenance
                                    ? const SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          valueColor:
                                              AlwaysStoppedAnimation<Color>(
                                                Colors.white,
                                              ),
                                        ),
                                      )
                                    : const Icon(Icons.build),
                                label: Text(
                                  _isRunningMaintenance
                                      ? 'Running Maintenance...'
                                      : 'Run System Maintenance',
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.orange,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 16,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 32),
                  ],

                  // Footer
                  Center(
                    child: Column(
                      children: [
                        const Divider(color: Colors.white24),
                        const SizedBox(height: 16),
                        Text(
                          'Logged in as: ${widget.currentUser?.fullName ?? 'Unknown'}',
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          widget.currentUser?.email ?? '',
                          style: const TextStyle(
                            color: Colors.white54,
                            fontSize: 11,
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStatRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(color: Colors.white70, fontSize: 14),
          ),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBreakdownRow(String label, int count, IconData icon) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        children: [
          Icon(icon, color: Colors.blue[300], size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(color: Colors.white70, fontSize: 14),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.blue.withValues(alpha: 0.2 * 255),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              count.toString(),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

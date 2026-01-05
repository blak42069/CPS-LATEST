import 'package:flutter/material.dart';
import '../services/storage_config_service.dart';
import '../services/storage/storage_provider_factory.dart';
import '../services/cache_service.dart';
import '../utils/constants.dart';
import '../widgets/app_drawer.dart';
import '../widgets/custom_button.dart';
import '../widgets/custom_card.dart';
import '../widgets/loading_indicator.dart';
import '../widgets/navigation_app_bar.dart';
import '../models/user_model.dart';

class SettingsScreen extends StatefulWidget {
  final UserModel? currentUser;

  const SettingsScreen({super.key, this.currentUser});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final StorageProviderFactory _providerFactory = StorageProviderFactory();
  final CacheService _cacheService = CacheService();

  bool _isLoading = true;
  bool _supabaseAvailable = false;
  String? _errorMessage;
  bool _isClearingCache = false;

  @override
  void initState() {
    super.initState();
    _checkSupabaseAvailability();
  }

  Future<void> _checkSupabaseAvailability() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      // Check if Supabase is available
      final supabaseProvider = await _providerFactory.getProvider(
        StorageConfigService.supabaseStorage,
      );
      final supabaseAvailable = await supabaseProvider.isAvailable();

      setState(() {
        _supabaseAvailable = supabaseAvailable;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage = 'Error checking Supabase availability: ${e.toString()}';
        _isLoading = false;
      });
    }
  }

  Future<void> _clearMyCache() async {
    if (widget.currentUser == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unable to clear cache: User not found'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() {
      _isClearingCache = true;
    });

    try {
      // Get cache count before clearing
      final cacheCount = _cacheService.getUserCacheCount(
        widget.currentUser!.id,
      );

      // Clear user-specific cache
      _cacheService.clearUserCache(widget.currentUser!.id);

      setState(() {
        _isClearingCache = false;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Cache cleared successfully! ($cacheCount entries removed)',
            ),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 3),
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

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        appBar: NavigationAppBar(title: 'Settings', currentScreen: 'settings'),
        drawer: AppDrawer(
          currentUser: widget.currentUser,
          currentScreen: 'settings',
        ),
        body: const Center(
          child: LoadingIndicator(message: 'Loading settings...'),
        ),
      );
    }

    return Scaffold(
      appBar: NavigationAppBar(title: 'Settings', currentScreen: 'settings'),
      drawer: AppDrawer(
        currentUser: widget.currentUser,
        currentScreen: 'settings',
      ),
      body: Stack(
        children: [
          SizedBox.expand(
            child: Container(
              decoration: BoxDecoration(
                image: DecorationImage(
                  image: AssetImage(AppConstants.coverPath),
                  fit: BoxFit.cover,
                  colorFilter: ColorFilter.mode(
                    Colors.black.withValues(
                      alpha: 150,
                    ), // Match login screen darkness
                    BlendMode.darken,
                  ),
                ),
              ),
            ),
          ),
          SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16.0, 60, 16.0, 16.0),
            child: Center(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final screenWidth = MediaQuery.of(context).size.width;
                  // Use responsive max width: fixed for large screens, percentage for small screens
                  final maxWidth = screenWidth > 600
                      ? 500.0
                      : (screenWidth * 0.95).clamp(280.0, 500.0);
                  
                  return Container(
                    constraints: BoxConstraints(
                      maxWidth: maxWidth,
                    ), // Responsive width similar to login card
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Application Settings',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Storage Settings
                    const Text(
                      'Storage Settings',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'This application uses Supabase cloud storage for all data.',
                      style: TextStyle(fontSize: 14, color: Colors.white70),
                    ),
                    const SizedBox(height: 16),

                    CustomCard(
                      useGlassmorphism: true,
                      child: Column(
                        children: [
                          // Supabase Status
                          ListTile(
                            leading: Icon(
                              _supabaseAvailable
                                  ? Icons.cloud_done
                                  : Icons.cloud_off,
                              color: _supabaseAvailable
                                  ? Colors.green
                                  : Colors.red,
                            ),
                            title: const Text(
                              'Cloud Storage',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                            subtitle: Text(
                              _supabaseAvailable
                                  ? 'Connected to cloud storage'
                                  : 'Cloud storage is not available. Check your internet connection.',
                              style: TextStyle(
                                color: _supabaseAvailable
                                    ? Colors.green
                                    : Colors.red,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 24),

                    // Error Message
                    if (_errorMessage != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16.0),
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.red.withValues(alpha: 0.2 * 255),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: Colors.red.withValues(alpha: 0.5 * 255),
                            ),
                          ),
                          child: Text(
                            _errorMessage!,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),

                    const SizedBox(height: 24),

                    // Cache Management Section
                    const Text(
                      'Cache Management',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Clear your cached data if you experience display issues or want to refresh your settings.',
                      style: TextStyle(fontSize: 14, color: Colors.white70),
                    ),
                    const SizedBox(height: 16),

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
                                  Icons.cleaning_services,
                                  color: Colors.blue[300],
                                  size: 24,
                                ),
                                const SizedBox(width: 12),
                                const Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Clear My Cache',
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          color: Colors.white,
                                          fontSize: 16,
                                        ),
                                      ),
                                      SizedBox(height: 4),
                                      Text(
                                        'Clears your preferences, search history, and cached data. Does not affect other users.',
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
                            SizedBox(
                              width: double.infinity,
                              child: CustomButton(
                                text: _isClearingCache
                                    ? 'Clearing Cache...'
                                    : 'Clear My Cache',
                                onPressed: _isClearingCache
                                    ? () {}
                                    : () {
                                        _clearMyCache();
                                      },
                                icon: Icons.delete_sweep,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 24),

                    // Refresh Button
                    CustomButton(
                      text: 'Refresh Connection Status',
                      onPressed: _checkSupabaseAvailability,
                      icon: Icons.refresh,
                    ),

                    const SizedBox(height: 32),

                    // App Version Information
                    Center(
                      child: Column(
                        children: [
                          const Divider(color: Colors.white24),
                          const SizedBox(height: 16),
                          Text(
                            AppConstants.companyName,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Version ${AppConstants.appVersion} (Build ${AppConstants.appBuildNumber})',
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
              );
            },
          ),
            ),
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart' show kIsWeb, kDebugMode;
import 'package:flutter_dotenv/flutter_dotenv.dart';

// Import for desktop window size
import 'package:window_size/window_size.dart'
    if (dart.library.html) 'web_window_size.dart';

// Import platform helper
import 'utils/platform_helper.dart';
import 'utils/platform_helper_web.dart';

// Import web window size registry
import 'web_window_size_registry.dart';

import 'utils/db_setup.dart';
import 'utils/supabase_config.dart';
import 'services/auth_service.dart';
import 'services/item_service.dart';
import 'services/quote_service.dart';
import 'services/pdf_service.dart';
import 'services/client_service.dart';
import 'services/storage_config_service.dart';
import 'services/data_migration_service.dart';
import 'services/user_request_service.dart';
import 'services/notification_service.dart';
import 'services/session_service.dart';
import 'services/realtime_manager.dart';
import 'services/realtime_channel_manager.dart';
import 'services/edge_function_service.dart';
import 'services/offline_sync_service.dart';
import 'services/cache_service.dart';
import 'utils/theme.dart';
import 'providers/theme_provider.dart';
import 'providers/quotes_provider.dart';
import 'providers/items_provider.dart';
import 'providers/clients_provider.dart';
import 'providers/notification_controller.dart';
import 'providers/dashboard_controller.dart';

import 'screens/modern_login_screen_new.dart';
import 'screens/supabase_setup_screen.dart';
import 'widgets/base_scaffold.dart';
import 'widgets/drawer_button.dart';
import 'widgets/notification_popup_handler.dart';
import 'widgets/global_chat_overlay.dart';
import 'widgets/app_lifecycle_handler.dart';
import 'widgets/session_restoration_widget.dart';
import 'utils/ensure_admin_user.dart';
import 'services/storage/storage_provider_factory.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Load environment variables
  try {
    await dotenv.load(fileName: ".env");
    if (kDebugMode) {
      print('Environment variables loaded successfully');
    }
  } catch (e) {
    if (kDebugMode) {
      print('Warning: Could not load .env file: $e');
      print('Using fallback configuration values');
    }
  }

  // Register platform implementations
  if (kIsWeb) {
    // Register web-specific implementations
    WebWindowSizeRegistry.register();
    PlatformHelperWeb.register();
  }

  try {
    // Set window properties for desktop platforms (not applicable for web, but safe to call)
    if (PlatformHelper.isDesktop) {
      setWindowTitle('CPS Smart Central');
      setWindowMinSize(const Size(1024, 768));
      setWindowMaxSize(Size.infinite);
    }

    // Set preferred orientations for mobile platforms only
    if (PlatformHelper.isMobile) {
      await SystemChrome.setPreferredOrientations([
        DeviceOrientation.portraitUp,
        DeviceOrientation.portraitDown,
      ]);
    }
  } catch (e) {
    // Ignore platform errors (especially on web where these may not be available)
    debugPrint('Platform detection error: $e');
  }

  // Initialize Supabase storage
  try {
    // Use our DbSetup utility to initialize Supabase and create required tables
    await DbSetup.initialize();

    if (kDebugMode) {
      debugPrint(
        'Supabase initialized with table status: ${DbSetup.getTableStatus()}',
      );

      // Verify Supabase connection
      final factory = StorageProviderFactory();
      final provider = await factory.getCurrentProvider();
      final isAvailable = await provider.isAvailable();
      if (isAvailable) {
        debugPrint('✓ Supabase connection verified successfully');
      } else {
        debugPrint('⚠ Warning: Supabase connection verification failed');
      }
    }

    // Initialize cache service for performance optimization
    final cacheService = CacheService();
    cacheService.initialize();
    if (kDebugMode) {
      debugPrint('Cache service initialized');
    }

    // Initialize session service to manage user sessions
    final sessionService = SessionService();
    await sessionService.initialize();
    if (kDebugMode) {
      debugPrint('Session service initialized');
    }

    // Initialize real-time data synchronization
    try {
      final realtimeManager = RealtimeManager();
      await realtimeManager.initialize();
      if (kDebugMode) {
        debugPrint('Real-time synchronization initialized');
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Warning: Failed to initialize real-time synchronization: $e');
      }
      // Don't crash the app - real-time is optional
    }

    // Initialize RealtimeChannelManager for broadcast channels
    final channelManager = RealtimeChannelManager();
    await channelManager.initialize();
    if (kDebugMode) {
      debugPrint('RealtimeChannelManager initialized');
    }

    // Initialize offline sync service for offline support
    try {
      final offlineSyncService = OfflineSyncService();
      await offlineSyncService.initialize();
      if (kDebugMode) {
        debugPrint('Offline sync service initialized');
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Warning: Failed to initialize offline sync service: $e');
      }
    }

    // Initialize Edge Function Service with HMAC secret
    final hmacSecret = SupabaseConfig.hmacSecret;
    if (hmacSecret != null && hmacSecret.isNotEmpty) {
      EdgeFunctionService().setHmacSecret(hmacSecret);
      if (kDebugMode) {
        debugPrint('✓ Edge Function Service initialized with HMAC secret');
      }
    } else {
      if (kDebugMode) {
        debugPrint('⚠ Warning: HMAC_SECRET not found in environment variables');
        debugPrint(
          '  Edge Function secure-broadcast will not work until HMAC_SECRET is set',
        );
      }
    }
  } catch (e, stackTrace) {
    if (kDebugMode) {
      debugPrint('Error initializing Supabase: $e');
      debugPrint('Stack trace: $stackTrace');
    }
    // Don't crash the app, but log the error
    // The app will show setup screen if needed
  }

  // Set initial screen based on database status
  Widget initialScreen;

  // Check if all required tables exist
  if (DbSetup.allTablesExist()) {
    // If all tables exist, show the login screen
    initialScreen = const ModernLoginScreen();
  } else {
    // If any tables are missing, show the setup screen
    initialScreen = SupabaseSetupScreen(
      onSetupComplete: () {
        // Navigate to login screen when setup is complete
        runApp(MyApp(initialScreen: const ModernLoginScreen()));
      },
    );
  }

  runApp(EnsureAdminUserWidget(child: MyApp(initialScreen: initialScreen)));
}

class MyApp extends StatelessWidget {
  final Widget initialScreen;

  const MyApp({super.key, required this.initialScreen});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<ThemeProvider>(create: (_) => ThemeProvider()),
        Provider<AuthService>(create: (_) => AuthService()),
        Provider<ItemService>(create: (_) => ItemService()),
        Provider<QuoteService>(create: (_) => QuoteService()),
        Provider<PdfService>(create: (_) => PdfService()),
        Provider<ClientService>(create: (_) => ClientService()),
        Provider<StorageConfigService>(create: (_) => StorageConfigService()),
        Provider<StorageProviderFactory>(
          create: (_) => StorageProviderFactory(),
        ),
        Provider<DataMigrationService>(create: (_) => DataMigrationService()),
        Provider<UserRequestService>(create: (_) => UserRequestService()),
        Provider<NotificationService>(create: (_) => NotificationService()),
        Provider<SessionService>(create: (_) => SessionService()),
        // Real-time data providers
        ChangeNotifierProvider<QuotesProvider>(create: (_) => QuotesProvider()),
        ChangeNotifierProvider<ItemsProvider>(create: (_) => ItemsProvider()),
        ChangeNotifierProvider<ClientsProvider>(
          create: (_) => ClientsProvider(),
        ),
        ChangeNotifierProvider<NotificationController>(
          create: (_) {
            final controller = NotificationController();
            // Pop-up callback will be set by NotificationPopupHandler widget
            return controller;
          },
        ),
        ChangeNotifierProvider<DashboardController>(
          create: (_) => DashboardController(),
        ),
      ],
      child: Consumer<ThemeProvider>(
        builder: (context, themeProvider, child) {
          return MaterialApp(
            title: 'CPS Smart Central',
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: themeProvider.themeMode,
            debugShowCheckedModeBanner: false,
            builder: (context, child) {
              return GlobalChatOverlay(
                child: child ?? const SizedBox(),
              );
            },
            home: SessionRestorationWidget(
              child: AppLifecycleSyncHandler(
                child: NotificationPopupHandler(
                  child: Builder(
                    builder: (context) {
                      // Only wrap non-login screens with the global scaffold
                      if (initialScreen is ModernLoginScreen) {
                        return initialScreen;
                      } else {
                        return Stack(
                          children: [
                            GlobalBaseScaffold(
                              title: 'CPS Smart Central',
                              body: initialScreen,
                              currentScreen: 'home',
                            ),
                            // Add a floating menu button that's always visible
                            const Positioned(
                              left: 0,
                              top: 100, // Position below the app bar
                              child: FloatingDrawerButton(
                                margin: EdgeInsets.zero,
                                size: 40,
                              ),
                            ),
                          ],
                        );
                      }
                    },
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

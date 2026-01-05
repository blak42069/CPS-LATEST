import 'package:flutter/material.dart';
import '../services/user_preferences_service.dart';
import '../services/appearance_settings_service.dart';
import '../models/appearance_settings_model.dart';
import '../utils/logger.dart';

/// Provider for managing app theme based on user preferences
class ThemeProvider extends ChangeNotifier {
  static final Logger _logger = Logger.getLogger('ThemeProvider');
  final UserPreferencesService _preferencesService = UserPreferencesService();
  final AppearanceSettingsService _appearanceService =
      AppearanceSettingsService();

  ThemeMode _themeMode = ThemeMode.dark; // Default to dark
  Color _primaryColor = Colors.orange;
  Color _accentColor = Colors.blue;
  double _fontSize = 14.0;
  LayoutDensity _layoutDensity = LayoutDensity.standard;
  String? _currentUserId;

  ThemeMode get themeMode => _themeMode;
  bool get isDarkMode => _themeMode == ThemeMode.dark;
  Color get primaryColor => _primaryColor;
  Color get accentColor => _accentColor;
  double get fontSize => _fontSize;
  LayoutDensity get layoutDensity => _layoutDensity;

  /// Initialize theme from user preferences
  Future<void> initializeTheme(String userId) async {
    try {
      _currentUserId = userId;

      // Load appearance settings
      final settings = await _appearanceService.getOrCreateSettings(userId);

      // Apply settings
      _themeMode = settings.themeMode;
      _primaryColor = settings.primaryColor;
      _accentColor = settings.accentColor;
      _fontSize = settings.fontSize;
      _layoutDensity = settings.layoutDensity;

      _logger.i('Theme initialized for user $userId: ${settings.themeMode}');
      notifyListeners();
    } catch (e) {
      _logger.e('Failed to initialize theme: $e');
      // Keep default settings on error
    }
  }

  /// Toggle between light and dark theme
  Future<void> toggleTheme() async {
    if (_currentUserId == null) {
      _logger.w('Cannot toggle theme: no user logged in');
      return;
    }

    try {
      final newTheme = _themeMode == ThemeMode.dark ? 'light' : 'dark';

      // Update preference in database
      await _preferencesService.updateTheme(_currentUserId!, newTheme);

      // Update local state
      _themeMode = newTheme == 'light' ? ThemeMode.light : ThemeMode.dark;

      _logger.i('Theme toggled to: $newTheme');
      notifyListeners();
    } catch (e) {
      _logger.e('Failed to toggle theme: $e');
    }
  }

  /// Set theme explicitly
  Future<void> setTheme(String theme) async {
    if (_currentUserId == null) {
      _logger.w('Cannot set theme: no user logged in');
      return;
    }

    if (theme != 'dark' && theme != 'light') {
      _logger.w('Invalid theme: $theme');
      return;
    }

    try {
      // Update preference in database
      await _preferencesService.updateTheme(_currentUserId!, theme);

      // Update local state
      _themeMode = theme == 'light' ? ThemeMode.light : ThemeMode.dark;

      _logger.i('Theme set to: $theme');
      notifyListeners();
    } catch (e) {
      _logger.e('Failed to set theme: $e');
    }
  }

  /// Reset theme to default (dark)
  void resetTheme() {
    _themeMode = ThemeMode.dark;
    _primaryColor = Colors.orange;
    _accentColor = Colors.blue;
    _fontSize = 14.0;
    _layoutDensity = LayoutDensity.standard;
    _currentUserId = null;
    notifyListeners();
  }

  /// Update appearance settings
  Future<void> updateAppearance(AppearanceSettings settings) async {
    if (_currentUserId == null) {
      _logger.w('Cannot update appearance: no user logged in');
      throw Exception('Cannot update appearance: no user logged in');
    }

    try {
      // Save to database
      final success = await _appearanceService.saveSettings(settings);

      if (!success) {
        _logger.e(
          'Failed to save appearance settings: saveSettings returned false',
        );
        throw Exception('Failed to save appearance settings to database');
      }

      // Update local state
      _themeMode = settings.themeMode;
      _primaryColor = settings.primaryColor;
      _accentColor = settings.accentColor;
      _fontSize = settings.fontSize;
      _layoutDensity = settings.layoutDensity;

      _logger.i('Appearance updated successfully');
      notifyListeners();
    } catch (e) {
      _logger.e('Failed to update appearance: $e');
      rethrow;
    }
  }

  /// Update theme mode only
  Future<void> updateThemeMode(ThemeMode mode) async {
    if (_currentUserId == null) return;

    try {
      final settings = await _appearanceService.getOrCreateSettings(
        _currentUserId!,
      );
      final updated = settings.copyWith(themeMode: mode);
      await updateAppearance(updated);
    } catch (e) {
      _logger.e('Failed to update theme mode: $e');
    }
  }

  /// Update primary color
  Future<void> updatePrimaryColor(Color color) async {
    if (_currentUserId == null) return;

    try {
      final settings = await _appearanceService.getOrCreateSettings(
        _currentUserId!,
      );
      final updated = settings.copyWith(primaryColor: color);
      await updateAppearance(updated);
    } catch (e) {
      _logger.e('Failed to update primary color: $e');
    }
  }

  /// Update accent color
  Future<void> updateAccentColor(Color color) async {
    if (_currentUserId == null) return;

    try {
      final settings = await _appearanceService.getOrCreateSettings(
        _currentUserId!,
      );
      final updated = settings.copyWith(accentColor: color);
      await updateAppearance(updated);
    } catch (e) {
      _logger.e('Failed to update accent color: $e');
    }
  }

  /// Update font size
  Future<void> updateFontSize(double size) async {
    if (_currentUserId == null) return;

    try {
      final settings = await _appearanceService.getOrCreateSettings(
        _currentUserId!,
      );
      final updated = settings.copyWith(fontSize: size);
      await updateAppearance(updated);
    } catch (e) {
      _logger.e('Failed to update font size: $e');
    }
  }

  /// Update layout density
  Future<void> updateLayoutDensity(LayoutDensity density) async {
    if (_currentUserId == null) return;

    try {
      final settings = await _appearanceService.getOrCreateSettings(
        _currentUserId!,
      );
      final updated = settings.copyWith(layoutDensity: density);
      await updateAppearance(updated);
    } catch (e) {
      _logger.e('Failed to update layout density: $e');
    }
  }

  /// Get current appearance settings
  Future<AppearanceSettings?> getCurrentSettings() async {
    if (_currentUserId == null) return null;
    return await _appearanceService.getOrCreateSettings(_currentUserId!);
  }

  /// Reset to default appearance
  Future<void> resetToDefault() async {
    if (_currentUserId == null) return;

    try {
      await _appearanceService.resetToDefault(_currentUserId!);
      await initializeTheme(_currentUserId!);
      _logger.i('Appearance reset to default');
    } catch (e) {
      _logger.e('Failed to reset appearance: $e');
    }
  }

  /// Build theme data based on current settings
  ThemeData buildThemeData(bool isDark) {
    final baseTheme = isDark ? ThemeData.dark() : ThemeData.light();

    return baseTheme.copyWith(
      primaryColor: _primaryColor,
      colorScheme: ColorScheme.fromSeed(
        seedColor: _primaryColor,
        secondary: _accentColor,
        brightness: isDark ? Brightness.dark : Brightness.light,
      ),
      textTheme: baseTheme.textTheme.apply(fontSizeFactor: _fontSize / 14.0),
      appBarTheme: AppBarTheme(
        backgroundColor: _primaryColor,
        foregroundColor: Colors.white,
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: _primaryColor,
      ),
    );
  }
}

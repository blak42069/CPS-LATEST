import 'package:flutter/material.dart';

/// Model for user appearance settings
class AppearanceSettings {
  final String id;
  final String userId;
  final ThemeMode themeMode;
  final Color primaryColor;
  final Color accentColor;
  final double fontSize;
  final LayoutDensity layoutDensity;
  final DateTime createdAt;
  final DateTime updatedAt;

  AppearanceSettings({
    required this.id,
    required this.userId,
    required this.themeMode,
    required this.primaryColor,
    required this.accentColor,
    required this.fontSize,
    required this.layoutDensity,
    required this.createdAt,
    required this.updatedAt,
  });

  /// Default appearance settings
  factory AppearanceSettings.defaultSettings(String userId) {
    final now = DateTime.now();
    return AppearanceSettings(
      id: '',
      userId: userId,
      themeMode: ThemeMode.dark,
      primaryColor: Colors.orange,
      accentColor: Colors.blue,
      fontSize: 14.0.clamp(8.0, 24.0), // Ensure valid range
      layoutDensity: LayoutDensity.standard,
      createdAt: now,
      updatedAt: now,
    );
  }

  /// Create from Supabase JSON
  factory AppearanceSettings.fromJson(Map<String, dynamic> json) {
    // Clamp font_size to valid range (8.0 - 24.0)
    final fontSize = ((json['font_size'] ?? 14.0) as num).toDouble().clamp(
      8.0,
      24.0,
    );

    return AppearanceSettings(
      id: (json['id'] as String?) ?? '',
      userId: (json['user_id'] as String?) ?? '',
      themeMode: _parseThemeMode(json['theme_mode'] as String?),
      primaryColor: _parseColor(json['primary_color'] as String?),
      accentColor: _parseColor(json['accent_color'] as String?),
      fontSize: fontSize,
      layoutDensity: _parseLayoutDensity(json['layout_density'] as String?),
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }

  /// Convert to Supabase JSON
  Map<String, dynamic> toJson() {
    return {
      'user_id': userId,
      'theme_mode': _themeModeToString(themeMode),
      'primary_color': _colorToHex(primaryColor),
      'accent_color': _colorToHex(accentColor),
      'font_size': fontSize.clamp(
        8.0,
        24.0,
      ), // Ensure valid range before saving
      'layout_density': _layoutDensityToString(layoutDensity),
      'updated_at': DateTime.now().toIso8601String(),
    };
  }

  /// Copy with modifications
  AppearanceSettings copyWith({
    String? id,
    String? userId,
    ThemeMode? themeMode,
    Color? primaryColor,
    Color? accentColor,
    double? fontSize,
    LayoutDensity? layoutDensity,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return AppearanceSettings(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      themeMode: themeMode ?? this.themeMode,
      primaryColor: primaryColor ?? this.primaryColor,
      accentColor: accentColor ?? this.accentColor,
      fontSize: fontSize ?? this.fontSize,
      layoutDensity: layoutDensity ?? this.layoutDensity,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  // Helper methods for parsing

  static ThemeMode _parseThemeMode(String? value) {
    switch (value?.toLowerCase()) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      case 'system':
        return ThemeMode.system;
      default:
        return ThemeMode.dark;
    }
  }

  static String _themeModeToString(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light:
        return 'light';
      case ThemeMode.dark:
        return 'dark';
      case ThemeMode.system:
        return 'system';
    }
  }

  static Color _parseColor(String? hex) {
    if (hex == null || hex.isEmpty) return Colors.orange;
    try {
      // Remove # if present
      final cleanHex = hex.replaceAll('#', '');
      // Add FF for full opacity if not present
      final colorHex = cleanHex.length == 6 ? 'FF$cleanHex' : cleanHex;
      return Color(int.parse(colorHex, radix: 16));
    } catch (e) {
      return Colors.orange;
    }
  }

  static String _colorToHex(Color color) {
    final argb = color.toARGB32();
    return '#${argb.toRadixString(16).substring(2).toUpperCase()}';
  }

  static LayoutDensity _parseLayoutDensity(String? value) {
    switch (value?.toLowerCase()) {
      case 'compact':
        return LayoutDensity.compact;
      case 'standard':
        return LayoutDensity.standard;
      case 'comfortable':
        return LayoutDensity.comfortable;
      default:
        return LayoutDensity.standard;
    }
  }

  static String _layoutDensityToString(LayoutDensity density) {
    if (density == LayoutDensity.compact) return 'compact';
    if (density == LayoutDensity.comfortable) return 'comfortable';
    return 'standard';
  }
}

/// Layout density options
class LayoutDensity {
  final String name;
  final double horizontalPadding;
  final double verticalPadding;
  final double cardSpacing;

  const LayoutDensity({
    required this.name,
    required this.horizontalPadding,
    required this.verticalPadding,
    required this.cardSpacing,
  });

  static const compact = LayoutDensity(
    name: 'Compact',
    horizontalPadding: 8.0,
    verticalPadding: 8.0,
    cardSpacing: 8.0,
  );

  static const standard = LayoutDensity(
    name: 'Standard',
    horizontalPadding: 16.0,
    verticalPadding: 16.0,
    cardSpacing: 16.0,
  );

  static const comfortable = LayoutDensity(
    name: 'Comfortable',
    horizontalPadding: 24.0,
    verticalPadding: 24.0,
    cardSpacing: 24.0,
  );

  static List<LayoutDensity> get values => [compact, standard, comfortable];

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is LayoutDensity && other.name == name;
  }

  @override
  int get hashCode => name.hashCode;
}

/// Predefined color palettes
class ColorPalette {
  final String name;
  final Color primary;
  final Color accent;

  const ColorPalette({
    required this.name,
    required this.primary,
    required this.accent,
  });

  static const defaultPalette = ColorPalette(
    name: 'Default (Orange & Blue)',
    primary: Colors.orange,
    accent: Colors.blue,
  );

  static const professional = ColorPalette(
    name: 'Professional (Navy & Teal)',
    primary: Color(0xFF1A237E),
    accent: Color(0xFF00BCD4),
  );

  static const modern = ColorPalette(
    name: 'Modern (Purple & Pink)',
    primary: Color(0xFF6A1B9A),
    accent: Color(0xFFE91E63),
  );

  static const nature = ColorPalette(
    name: 'Nature (Green & Brown)',
    primary: Color(0xFF2E7D32),
    accent: Color(0xFF795548),
  );

  static const sunset = ColorPalette(
    name: 'Sunset (Red & Orange)',
    primary: Color(0xFFD32F2F),
    accent: Color(0xFFFF6F00),
  );

  static const ocean = ColorPalette(
    name: 'Ocean (Blue & Cyan)',
    primary: Color(0xFF0277BD),
    accent: Color(0xFF00ACC1),
  );

  static const forest = ColorPalette(
    name: 'Forest (Dark Green & Lime)',
    primary: Color(0xFF1B5E20),
    accent: Color(0xFF9E9D24),
  );

  static const royal = ColorPalette(
    name: 'Royal (Indigo & Gold)',
    primary: Color(0xFF283593),
    accent: Color(0xFFFFB300),
  );

  static List<ColorPalette> get presets => [
    defaultPalette,
    professional,
    modern,
    nature,
    sunset,
    ocean,
    forest,
    royal,
  ];
}

import 'package:flutter/material.dart';
import 'constants.dart';

class AppTheme {
  // Dark theme colors
  static const Color darkBackgroundColor = Color(0xFF121212);
  static const Color darkCardColor = Color(0xFF1E1E1E);
  static const Color darkSurfaceColor = Color(0xFF242424);
  static const Color darkTextColor = Color(0xFFE0E0E0);
  static const Color darkSecondaryTextColor = Color(0xFFAAAAAA);
  static const Color darkDividerColor = Color(0xFF323232);

  static ThemeData get darkTheme {
    return ThemeData(
      useMaterial3: true, // Enable Material 3
      primaryColor: AppConstants.primaryColor,
      colorScheme: ColorScheme.dark(
        primary: AppConstants.primaryColor,
        secondary: AppConstants.accentColor,
        surface: darkSurfaceColor,
        error: AppConstants.errorColor,
        onPrimary: Colors.white,
        onSecondary: Colors.white,
        onSurface: darkTextColor,
        onError: Colors.white,
        brightness: Brightness.dark,
      ),
      scaffoldBackgroundColor: darkBackgroundColor,
      appBarTheme: AppBarTheme(
        backgroundColor: AppConstants.primaryColor,
        foregroundColor: Colors.white,
        elevation: 4,
        shadowColor: Colors.black.withValues(alpha: 0.5),
        titleTextStyle: const TextStyle(
          color: Colors.white,
          fontSize: 20,
          fontWeight: FontWeight.bold,
        ),
        iconTheme: const IconThemeData(color: Colors.white, size: 24),
      ),
      textTheme: TextTheme(
        displayLarge: TextStyle(
          color: darkTextColor,
          fontWeight: FontWeight.bold,
          fontSize: 32,
          letterSpacing: -0.5,
        ),
        displayMedium: TextStyle(
          color: darkTextColor,
          fontWeight: FontWeight.bold,
          fontSize: 28,
          letterSpacing: -0.5,
        ),
        displaySmall: TextStyle(
          color: darkTextColor,
          fontWeight: FontWeight.bold,
          fontSize: 24,
        ),
        headlineMedium: TextStyle(
          color: darkTextColor,
          fontWeight: FontWeight.w600,
          fontSize: 20,
        ),
        titleLarge: TextStyle(
          color: darkTextColor,
          fontWeight: FontWeight.w600,
          fontSize: 18,
        ),
        titleMedium: TextStyle(
          color: darkTextColor,
          fontWeight: FontWeight.w500,
          fontSize: 16,
        ),
        bodyLarge: TextStyle(color: darkTextColor, fontSize: 16, height: 1.5),
        bodyMedium: TextStyle(color: darkTextColor, fontSize: 14, height: 1.5),
        labelLarge: TextStyle(
          color: darkTextColor,
          fontWeight: FontWeight.w500,
          fontSize: 14,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor:
            Colors.transparent, // Transparent background for input fields
        hoverColor: Colors.grey.shade800.withValues(
          alpha: 77,
        ), // Semi-transparent hover color (0.3 * 255 = 77)
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(
            color: Colors.white.withValues(alpha: 77),
            width: 1.5,
          ), // 0.3 * 255 = 77
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(
            color: Colors.white.withValues(alpha: 77),
            width: 1.5,
          ), // 0.3 * 255 = 77
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: AppConstants.accentColor, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: AppConstants.errorColor, width: 1.5),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: AppConstants.errorColor, width: 2),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        labelStyle: TextStyle(
          color: Colors.white.withValues(
            alpha: 204,
          ), // Brighter label text (0.8 * 255 = 204)
          fontWeight: FontWeight.w500,
        ),
        hintStyle: TextStyle(
          color: Colors.white.withValues(
            alpha: 128,
          ), // Semi-transparent hint text (0.5 * 255 = 128)
        ),
        errorStyle: TextStyle(
          color: AppConstants.errorColor,
          fontWeight: FontWeight.w500,
        ),
        prefixIconColor: Colors.white.withValues(
          alpha: 179,
        ), // Brighter icon color (0.7 * 255 = 179)
        suffixIconColor: Colors.white.withValues(
          alpha: 179,
        ), // Brighter icon color (0.7 * 255 = 179)
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppConstants.primaryColor,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          elevation: 2,
          shadowColor: Colors.black.withValues(alpha: 0.5),
          textStyle: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.5,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppConstants.accentColor,
          side: BorderSide(color: AppConstants.accentColor, width: 2),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.5,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppConstants.accentColor,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          textStyle: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.5,
          ),
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 4,
        shadowColor: Colors.black.withValues(alpha: 0.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        color: darkCardColor,
        margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
      ),
      dividerTheme: DividerThemeData(
        color: darkDividerColor,
        thickness: 1.5,
        space: 24,
      ),
      iconTheme: IconThemeData(color: AppConstants.accentColor, size: 24),
      listTileTheme: ListTileThemeData(
        tileColor: Colors.transparent,
        selectedTileColor: AppConstants.primaryColor.withValues(alpha: 0.2),
        iconColor: AppConstants.accentColor,
        textColor: darkTextColor,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: darkCardColor,
        elevation: 8,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: Colors.white,
        unselectedLabelColor: Colors.white.withValues(alpha: 0.6),
        indicatorColor: AppConstants.accentColor,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith<Color>((Set<WidgetState> states) {
          // Change thumb to black on hover instead of orange
          if (states.contains(WidgetState.hovered)) {
            return Colors.black;
          }
          if (states.contains(WidgetState.selected)) {
            return Colors.white;
          }
          return Colors.grey.shade400;
        }),
        trackColor: WidgetStateProperty.resolveWith<Color>((Set<WidgetState> states) {
          if (states.contains(WidgetState.selected)) {
            return AppConstants.primaryColor;
          }
          return Colors.grey.shade700;
        }),
        overlayColor: WidgetStateProperty.resolveWith<Color>((Set<WidgetState> states) {
          // Use transparent overlay so thumb color change is visible
          return Colors.transparent;
        }),
      ),
      sliderTheme: SliderThemeData(
        // Active track color (from min to handle)
        activeTrackColor: AppConstants.primaryColor,
        // Inactive track color (from handle to max)
        inactiveTrackColor: Colors.grey.shade700,
        // Thumb/Handle color
        thumbColor: Colors.white,
        // Overlay color when dragging
        overlayColor: AppConstants.primaryColor.withValues(alpha: 0.1),
        // Value indicator (label) styling
        valueIndicatorColor: AppConstants.primaryColor,
        valueIndicatorTextStyle: TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
        // Show value indicator on drag (Material Design 3)
        showValueIndicator: ShowValueIndicator.onDrag,
        // Tick marks (stop indicators) styling
        tickMarkShape: const RoundSliderTickMarkShape(tickMarkRadius: 4),
        activeTickMarkColor: Colors.white.withValues(alpha: 0.5),
        inactiveTickMarkColor: Colors.grey.shade500,
        // Track shape
        trackShape: const RoundedRectSliderTrackShape(),
        // Thumb shape
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 12),
      ),
    );
  }

  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true, // Enable Material 3
      primaryColor: AppConstants.primaryColor,
      colorScheme: ColorScheme.light(
        primary: AppConstants.primaryColor,
        secondary: AppConstants.accentColor,
        surface: AppConstants.cardBackgroundColor,
        error: AppConstants.errorColor,
        onPrimary: Colors.white,
        onSecondary: Colors.white,
        onSurface: AppConstants.textColor,
        onError: Colors.white,
        brightness: Brightness.light,
      ),
      scaffoldBackgroundColor: AppConstants.backgroundColor,
      appBarTheme: AppBarTheme(
        backgroundColor: AppConstants.primaryColor,
        foregroundColor: Colors.white,
        elevation: 4, // Increased elevation for better visibility
        shadowColor: AppConstants.shadowColor,
        titleTextStyle: const TextStyle(
          color: Colors.white,
          fontSize: 20,
          fontWeight: FontWeight.bold,
        ),
        iconTheme: const IconThemeData(color: Colors.white, size: 24),
      ),
      textTheme: TextTheme(
        displayLarge: TextStyle(
          color: AppConstants.textColor,
          fontWeight: FontWeight.bold,
          fontSize: 32,
          letterSpacing: -0.5,
        ),
        displayMedium: TextStyle(
          color: AppConstants.textColor,
          fontWeight: FontWeight.bold,
          fontSize: 28,
          letterSpacing: -0.5,
        ),
        displaySmall: TextStyle(
          color: AppConstants.textColor,
          fontWeight: FontWeight.bold,
          fontSize: 24,
        ),
        headlineMedium: TextStyle(
          color: AppConstants.textColor,
          fontWeight: FontWeight.w600,
          fontSize: 20,
        ),
        titleLarge: TextStyle(
          color: AppConstants.textColor,
          fontWeight: FontWeight.w600,
          fontSize: 18,
        ),
        titleMedium: TextStyle(
          color: AppConstants.textColor,
          fontWeight: FontWeight.w500,
          fontSize: 16,
        ),
        bodyLarge: TextStyle(
          color: AppConstants.textColor,
          fontSize: 16,
          height: 1.5,
        ),
        bodyMedium: TextStyle(
          color: AppConstants.textColor,
          fontSize: 14,
          height: 1.5,
        ),
        labelLarge: TextStyle(
          color: AppConstants.textColor,
          fontWeight: FontWeight.w500,
          fontSize: 14,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppConstants.cardBackgroundColor,
        hoverColor: Colors.grey.shade100,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey.shade300, width: 1.5),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey.shade300, width: 1.5),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: AppConstants.accentColor, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: AppConstants.errorColor, width: 1.5),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: AppConstants.errorColor, width: 2),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        labelStyle: TextStyle(
          color: AppConstants.secondaryTextColor,
          fontWeight: FontWeight.w500,
        ),
        hintStyle: TextStyle(
          color: AppConstants.secondaryTextColor.withValues(
            alpha: 179,
          ), // ~0.7 opacity
        ),
        errorStyle: TextStyle(
          color: AppConstants.errorColor,
          fontWeight: FontWeight.w500,
        ),
        prefixIconColor: AppConstants.secondaryTextColor,
        suffixIconColor: AppConstants.secondaryTextColor,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppConstants.primaryColor,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          elevation: 2,
          shadowColor: AppConstants.shadowColor,
          textStyle: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.5,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppConstants.primaryColor,
          side: BorderSide(color: AppConstants.primaryColor, width: 2),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.5,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppConstants.primaryColor,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          textStyle: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.5,
          ),
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 4, // Increased elevation for better visibility
        shadowColor: AppConstants.shadowColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        color: AppConstants.cardBackgroundColor,
        margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
      ),
      dividerTheme: DividerThemeData(
        color: AppConstants.dividerColor,
        thickness: 1.5,
        space: 24,
      ),
      iconTheme: IconThemeData(color: AppConstants.primaryColor, size: 24),
      listTileTheme: ListTileThemeData(
        tileColor: Colors.transparent,
        selectedTileColor: AppConstants.primaryColor.withValues(
          alpha: 26,
        ), // ~0.1 opacity
        iconColor: AppConstants.primaryColor,
        textColor: AppConstants.textColor,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppConstants.cardBackgroundColor,
        elevation: 8,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith<Color>((Set<WidgetState> states) {
          // Change thumb to black on hover instead of orange
          if (states.contains(WidgetState.hovered)) {
            return Colors.black;
          }
          if (states.contains(WidgetState.selected)) {
            return Colors.white;
          }
          return Colors.grey.shade400;
        }),
        trackColor: WidgetStateProperty.resolveWith<Color>((Set<WidgetState> states) {
          if (states.contains(WidgetState.selected)) {
            return AppConstants.primaryColor;
          }
          return Colors.grey.shade300;
        }),
        overlayColor: WidgetStateProperty.resolveWith<Color>((Set<WidgetState> states) {
          // Use transparent overlay so thumb color change is visible
          return Colors.transparent;
        }),
      ),
      sliderTheme: SliderThemeData(
        // Active track color (from min to handle)
        activeTrackColor: AppConstants.primaryColor,
        // Inactive track color (from handle to max)
        inactiveTrackColor: Colors.grey.shade300,
        // Thumb/Handle color
        thumbColor: Colors.white,
        // Overlay color when dragging
        overlayColor: AppConstants.primaryColor.withValues(alpha: 0.1),
        // Value indicator (label) styling
        valueIndicatorColor: AppConstants.primaryColor,
        valueIndicatorTextStyle: TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
        // Show value indicator on drag (Material Design 3)
        showValueIndicator: ShowValueIndicator.onDrag,
        // Tick marks (stop indicators) styling
        tickMarkShape: const RoundSliderTickMarkShape(tickMarkRadius: 4),
        activeTickMarkColor: AppConstants.primaryColor.withValues(alpha: 0.7),
        inactiveTickMarkColor: Colors.grey.shade400,
        // Track shape
        trackShape: const RoundedRectSliderTrackShape(),
        // Thumb shape
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 12),
      ),
    );
  }
}

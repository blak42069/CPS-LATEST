import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/appearance_settings_model.dart';
import '../models/permission_model_v2.dart';
import '../providers/theme_provider.dart';
import '../services/permission_service.dart';
import '../services/auth_service.dart';
import '../widgets/cps_loading_screen.dart';

/// Screen for managing appearance settings
class AppearanceSettingsScreen extends StatefulWidget {
  const AppearanceSettingsScreen({super.key});

  @override
  State<AppearanceSettingsScreen> createState() =>
      _AppearanceSettingsScreenState();
}

class _AppearanceSettingsScreenState extends State<AppearanceSettingsScreen> {
  final PermissionService _permissionService = PermissionService();
  final AuthService _authService = AuthService();

  bool _isLoading = true;
  bool _hasViewPermission = false;
  bool _hasEditPermission = false;
  AppearanceSettings? _currentSettings;

  // Preview state
  ThemeMode _previewThemeMode = ThemeMode.dark;
  Color _previewPrimaryColor = Colors.orange;
  Color _previewAccentColor = Colors.blue;
  double _previewFontSize = 14.0;
  LayoutDensity _previewLayoutDensity = LayoutDensity.standard;

  @override
  void initState() {
    super.initState();
    _checkPermissionsAndLoad();
  }

  Future<void> _checkPermissionsAndLoad() async {
    try {
      final currentUser = await _authService.getCurrentUser();
      if (!mounted) return;

      if (currentUser == null) {
        _showError('No user logged in');
        Navigator.pop(context);
        return;
      }

      // Ensure theme provider is initialized with current user
      final themeProvider = Provider.of<ThemeProvider>(context, listen: false);
      await themeProvider.initializeTheme(currentUser.id);

      if (!mounted) return;

      // Check permissions
      _hasViewPermission = await _permissionService.hasPermission(
        Permission.viewAppearanceSettings,
      );

      if (!mounted) return;

      _hasEditPermission = await _permissionService.hasPermission(
        Permission.editAppearanceSettings,
      );

      if (!mounted) return;

      if (!_hasViewPermission) {
        _showError('You do not have permission to view appearance settings');
        Navigator.pop(context);
        return;
      }

      // Load current settings
      await _loadSettings();

      if (!mounted) return;
    } catch (e) {
      if (mounted) {
        _showError('Error checking permissions: $e');
      }
    }
  }

  Future<void> _loadSettings() async {
    setState(() => _isLoading = true);

    try {
      final themeProvider = Provider.of<ThemeProvider>(context, listen: false);
      final settings = await themeProvider.getCurrentSettings();

      if (settings != null) {
        setState(() {
          _currentSettings = settings;
          _previewThemeMode = settings.themeMode;
          _previewPrimaryColor = settings.primaryColor;
          _previewAccentColor = settings.accentColor;
          _previewFontSize = settings.fontSize;
          _previewLayoutDensity = settings.layoutDensity;
        });
      } else {
        // If no settings exist, use current ThemeProvider values as preview
        setState(() {
          _previewThemeMode = themeProvider.themeMode;
          _previewPrimaryColor = themeProvider.primaryColor;
          _previewAccentColor = themeProvider.accentColor;
          _previewFontSize = themeProvider.fontSize;
          _previewLayoutDensity = themeProvider.layoutDensity;
        });
      }
    } catch (e) {
      _showError('Error loading settings: $e');
      // On error, use ThemeProvider values as fallback
      if (mounted) {
        final themeProvider = Provider.of<ThemeProvider>(
          context,
          listen: false,
        );
        setState(() {
          _previewThemeMode = themeProvider.themeMode;
          _previewPrimaryColor = themeProvider.primaryColor;
          _previewAccentColor = themeProvider.accentColor;
          _previewFontSize = themeProvider.fontSize;
          _previewLayoutDensity = themeProvider.layoutDensity;
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _saveSettings() async {
    if (!_hasEditPermission) {
      _showError('You do not have permission to edit appearance settings');
      return;
    }

    if (!mounted) return;

    try {
      setState(() => _isLoading = true);

      final themeProvider = Provider.of<ThemeProvider>(context, listen: false);
      final currentUser = await _authService.getCurrentUser();
      if (currentUser == null) {
        if (mounted) {
          _showError('No user logged in');
        }
        return;
      }

      // Ensure theme provider has the current user ID
      // Initialize theme if not already initialized
      await themeProvider.initializeTheme(currentUser.id);

      final newSettings = AppearanceSettings(
        id: _currentSettings?.id ?? '',
        userId: currentUser.id,
        themeMode: _previewThemeMode,
        primaryColor: _previewPrimaryColor,
        accentColor: _previewAccentColor,
        fontSize: _previewFontSize.clamp(8.0, 24.0),
        layoutDensity: _previewLayoutDensity,
        createdAt: _currentSettings?.createdAt ?? DateTime.now(),
        updatedAt: DateTime.now(),
      );

      await themeProvider.updateAppearance(newSettings);

      if (mounted) {
        _showSuccess('Appearance settings saved successfully');
        await _loadSettings();
      }
    } catch (e) {
      if (mounted) {
        _showError('Error saving settings: $e');
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _resetToDefault() async {
    if (!_hasEditPermission) {
      _showError('You do not have permission to edit appearance settings');
      return;
    }

    if (!mounted) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Reset to Default'),
        content: const Text(
          'Are you sure you want to reset all appearance settings to default?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
            child: const Text('Reset'),
          ),
        ],
      ),
    );

    if (confirm == true && mounted) {
      try {
        setState(() => _isLoading = true);

        final themeProvider = Provider.of<ThemeProvider>(
          context,
          listen: false,
        );
        await themeProvider.resetToDefault();

        if (!mounted) return;
        _showSuccess('Appearance settings reset to default');
        await _loadSettings();
      } catch (e) {
        if (mounted) {
          _showError('Error resetting settings: $e');
        }
      } finally {
        if (mounted) {
          setState(() => _isLoading = false);
        }
      }
    }
  }

  void _applyPreset(ColorPalette palette) {
    setState(() {
      _previewPrimaryColor = palette.primary;
      _previewAccentColor = palette.accent;
    });
  }

  void _showError(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message), backgroundColor: Colors.red),
      );
    }
  }

  void _showSuccess(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message), backgroundColor: Colors.green),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Appearance Settings')),
        body: const CPSLoadingScreen(),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Appearance Settings'),
        actions: [
          if (_hasEditPermission) ...[
            IconButton(
              icon: const Icon(Icons.refresh),
              tooltip: 'Reset to Default',
              onPressed: _resetToDefault,
            ),
            IconButton(
              icon: const Icon(Icons.save),
              tooltip: 'Save Changes',
              onPressed: _saveSettings,
            ),
          ],
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Theme Mode Section
            _buildSectionCard(
              title: 'Theme Mode',
              icon: Icons.brightness_6,
              child: Column(
                children: [
                  _buildThemeModeOption(
                    ThemeMode.light,
                    'Light',
                    Icons.wb_sunny,
                  ),
                  _buildThemeModeOption(
                    ThemeMode.dark,
                    'Dark',
                    Icons.nights_stay,
                  ),
                  _buildThemeModeOption(
                    ThemeMode.system,
                    'System',
                    Icons.settings_system_daydream,
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Color Presets Section
            _buildSectionCard(
              title: 'Color Presets',
              icon: Icons.palette,
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: ColorPalette.presets.map((palette) {
                  final isSelected =
                      palette.primary == _previewPrimaryColor &&
                      palette.accent == _previewAccentColor;
                  return _buildPresetChip(palette, isSelected);
                }).toList(),
              ),
            ),

            const SizedBox(height: 16),

            // Custom Colors Section
            _buildSectionCard(
              title: 'Custom Colors',
              icon: Icons.color_lens,
              child: Column(
                children: [
                  _buildColorPicker(
                    'Primary Color',
                    _previewPrimaryColor,
                    (color) => setState(() => _previewPrimaryColor = color),
                  ),
                  const SizedBox(height: 16),
                  _buildColorPicker(
                    'Accent Color',
                    _previewAccentColor,
                    (color) => setState(() => _previewAccentColor = color),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Font Size Section
            _buildSectionCard(
              title: 'Font Size',
              icon: Icons.text_fields,
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Slider(
                          value: _previewFontSize.clamp(8.0, 24.0),
                          min: 8.0,
                          max: 24.0,
                          divisions: 16,
                          label: _previewFontSize
                              .clamp(8.0, 24.0)
                              .toStringAsFixed(0),
                          onChanged: _hasEditPermission
                              ? (value) => setState(
                                  () =>
                                      _previewFontSize = value.clamp(8.0, 24.0),
                                )
                              : null,
                        ),
                      ),
                      SizedBox(
                        width: 60,
                        child: Text(
                          '${_previewFontSize.toStringAsFixed(0)} pt',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Sample Text',
                    style: TextStyle(
                      fontSize: _previewFontSize.clamp(8.0, 24.0),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Layout Density Section
            _buildSectionCard(
              title: 'Layout Density',
              icon: Icons.view_compact,
              child: Column(
                children: LayoutDensity.values.map((density) {
                  return _buildLayoutDensityOption(density);
                }).toList(),
              ),
            ),

            const SizedBox(height: 16),

            // Preview Section
            _buildSectionCard(
              title: 'Preview',
              icon: Icons.preview,
              child: _buildPreview(),
            ),

            const SizedBox(height: 24),

            // Action Buttons
            if (_hasEditPermission)
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _resetToDefault,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Reset to Default'),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.all(16),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _saveSettings,
                      icon: const Icon(Icons.save),
                      label: const Text('Save Changes'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.orange,
                        padding: const EdgeInsets.all(16),
                      ),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionCard({
    required String title,
    required IconData icon,
    required Widget child,
  }) {
    return Card(
      elevation: 4,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: Colors.orange),
                const SizedBox(width: 8),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const Divider(),
            child,
          ],
        ),
      ),
    );
  }

  Widget _buildThemeModeOption(ThemeMode mode, String label, IconData icon) {
    final isSelected = _previewThemeMode == mode;

    return ListTile(
      leading: Icon(icon, color: isSelected ? Colors.orange : null),
      title: Text(label),
      trailing: isSelected
          ? const Icon(Icons.check, color: Colors.orange)
          : null,
      selected: isSelected,
      onTap: _hasEditPermission
          ? () => setState(() => _previewThemeMode = mode)
          : null,
    );
  }

  Widget _buildPresetChip(ColorPalette palette, bool isSelected) {
    return FilterChip(
      label: Text(palette.name),
      selected: isSelected,
      onSelected: _hasEditPermission ? (_) => _applyPreset(palette) : null,
      avatar: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: palette.primary,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 2),
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: palette.accent,
              shape: BoxShape.circle,
            ),
          ),
        ],
      ),
      selectedColor: Colors.orange.withValues(alpha: 0.3),
    );
  }

  Widget _buildColorPicker(
    String label,
    Color color,
    void Function(Color) onChanged,
  ) {
    final colors = [
      Colors.red,
      Colors.pink,
      Colors.purple,
      Colors.deepPurple,
      Colors.indigo,
      Colors.blue,
      Colors.lightBlue,
      Colors.cyan,
      Colors.teal,
      Colors.green,
      Colors.lightGreen,
      Colors.lime,
      Colors.yellow,
      Colors.amber,
      Colors.orange,
      Colors.deepOrange,
      Colors.brown,
      Colors.grey,
      Colors.blueGrey,
      Colors.black,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(width: 8),
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: color,
                border: Border.all(color: Colors.white, width: 2),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: colors.map((c) {
            final isSelected = c == color;
            return InkWell(
              onTap: _hasEditPermission ? () => onChanged(c) : null,
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: c,
                  border: Border.all(
                    color: isSelected ? Colors.white : Colors.transparent,
                    width: 3,
                  ),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: isSelected
                    ? const Icon(Icons.check, color: Colors.white)
                    : null,
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildLayoutDensityOption(LayoutDensity density) {
    final isSelected = _previewLayoutDensity == density;

    return ListTile(
      title: Text(density.name),
      subtitle: Text('Padding: ${density.horizontalPadding.toInt()}px'),
      trailing: isSelected
          ? const Icon(Icons.check, color: Colors.orange)
          : null,
      selected: isSelected,
      onTap: _hasEditPermission
          ? () => setState(() => _previewLayoutDensity = density)
          : null,
    );
  }

  Widget _buildPreview() {
    return Container(
      padding: EdgeInsets.all(_previewLayoutDensity.horizontalPadding),
      decoration: BoxDecoration(
        color: _previewThemeMode == ThemeMode.light
            ? Colors.grey[200]
            : Colors.grey[900],
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        children: [
          // App Bar Preview
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: _previewPrimaryColor,
              borderRadius: BorderRadius.circular(4),
            ),
            child: Row(
              children: [
                const Icon(Icons.menu, color: Colors.white),
                const SizedBox(width: 16),
                Text(
                  'App Preview',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: (_previewFontSize + 4).clamp(8.0, 28.0),
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),

          SizedBox(height: _previewLayoutDensity.cardSpacing),

          // Card Preview
          Container(
            padding: EdgeInsets.all(_previewLayoutDensity.horizontalPadding),
            decoration: BoxDecoration(
              color: _previewThemeMode == ThemeMode.light
                  ? Colors.white
                  : Colors.grey[850],
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Sample Card',
                  style: TextStyle(
                    fontSize: (_previewFontSize + 2).clamp(8.0, 26.0),
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(height: _previewLayoutDensity.verticalPadding / 2),
                Text(
                  'This is how your content will look with the selected settings.',
                  style: TextStyle(fontSize: _previewFontSize),
                ),
                SizedBox(height: _previewLayoutDensity.verticalPadding),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: null,
                      child: Text(
                        'Cancel',
                        style: TextStyle(fontSize: _previewFontSize),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      onPressed: null,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _previewAccentColor,
                      ),
                      child: Text(
                        'Action',
                        style: TextStyle(
                          fontSize: _previewFontSize,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

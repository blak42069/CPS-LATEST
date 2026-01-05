import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/user_model.dart';
import '../models/user_preferences_model.dart';
import '../services/user_preferences_service.dart';
import '../providers/theme_provider.dart';
import '../utils/constants.dart';
import '../utils/helpers.dart';
import '../widgets/app_drawer.dart';
import '../widgets/custom_card.dart';
import '../widgets/loading_indicator.dart';
import '../widgets/navigation_app_bar.dart';
import '../widgets/confirmation_dialog.dart';

class UserPreferencesScreen extends StatefulWidget {
  final UserModel currentUser;

  const UserPreferencesScreen({super.key, required this.currentUser});

  @override
  State<UserPreferencesScreen> createState() => _UserPreferencesScreenState();
}

class _UserPreferencesScreenState extends State<UserPreferencesScreen>
    with SingleTickerProviderStateMixin {
  final UserPreferencesService _preferencesService = UserPreferencesService();
  late TabController _tabController;
  late TextEditingController _defaultDiscountController;

  UserPreferencesModel? _preferences;
  bool _isLoading = true;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _defaultDiscountController = TextEditingController();
    _loadPreferences();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _defaultDiscountController.dispose();
    super.dispose();
  }

  Future<void> _loadPreferences() async {
    setState(() => _isLoading = true);

    try {
      final prefs = await _preferencesService.getOrCreatePreferences(
        widget.currentUser.id,
      );
      if (mounted) {
        setState(() {
          _preferences = prefs;
          _defaultDiscountController.text = prefs.defaultDiscount > 0
              ? prefs.defaultDiscount.toStringAsFixed(2)
              : '';
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        Helpers.showErrorSnackbar(context, 'Failed to load preferences: $e');
      }
    }
  }

  Future<void> _savePreferences() async {
    if (_preferences == null) return;

    setState(() => _isSaving = true);

    try {
      final oldTheme = _preferences!.theme;
      await _preferencesService.updatePreferences(_preferences!);

      // Update theme provider if theme changed
      if (mounted && oldTheme != _preferences!.theme) {
        final themeProvider = Provider.of<ThemeProvider>(
          context,
          listen: false,
        );
        await themeProvider.setTheme(_preferences!.theme);
      }

      if (mounted) {
        setState(() => _isSaving = false);
        Helpers.showSuccessSnackbar(context, 'Preferences saved successfully');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSaving = false);
        Helpers.showErrorSnackbar(context, 'Failed to save preferences: $e');
      }
    }
  }

  Future<void> _resetToDefaults() async {
    final confirmed = await ConfirmationDialog.show(
      context,
      title: 'Reset to Defaults',
      message:
          'Are you sure you want to reset all preferences to default values?',
      confirmText: 'Reset',
      cancelText: 'Cancel',
      isDangerous: true,
      icon: Icons.restore,
    );

    if (!confirmed) return;

    setState(() => _isSaving = true);

    try {
      final newPrefs = await _preferencesService.resetToDefaults(
        widget.currentUser.id,
      );
      if (mounted) {
        setState(() {
          _preferences = newPrefs;
          _isSaving = false;
        });
        Helpers.showSuccessSnackbar(context, 'Preferences reset to defaults');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSaving = false);
        Helpers.showErrorSnackbar(context, 'Failed to reset preferences: $e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        appBar: NavigationAppBar(
          title: 'User Preferences',
          currentScreen: 'preferences',
        ),
        drawer: AppDrawer(
          currentUser: widget.currentUser,
          currentScreen: 'preferences',
        ),
        body: const Center(
          child: LoadingIndicator(message: 'Loading preferences...'),
        ),
      );
    }

    if (_preferences == null) {
      return Scaffold(
        appBar: NavigationAppBar(
          title: 'User Preferences',
          currentScreen: 'preferences',
        ),
        drawer: AppDrawer(
          currentUser: widget.currentUser,
          currentScreen: 'preferences',
        ),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 64, color: Colors.red),
              const SizedBox(height: 16),
              const Text(
                'Failed to load preferences',
                style: TextStyle(fontSize: 18, color: Colors.white),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: _loadPreferences,
                icon: const Icon(Icons.refresh),
                label: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: NavigationAppBar(
        title: 'User Preferences',
        currentScreen: 'preferences',
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(icon: Icon(Icons.palette), text: 'Display'),
            Tab(icon: Icon(Icons.description), text: 'Quotes'),
            Tab(icon: Icon(Icons.bar_chart), text: 'Reports'),
            Tab(icon: Icon(Icons.notifications), text: 'Notifications'),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.restore, color: Colors.white),
            tooltip: 'Reset to Defaults',
            onPressed: _isSaving ? null : _resetToDefaults,
          ),
          IconButton(
            icon: const Icon(Icons.save, color: Colors.white),
            tooltip: 'Save Preferences',
            onPressed: _isSaving ? null : _savePreferences,
          ),
        ],
      ),
      drawer: AppDrawer(
        currentUser: widget.currentUser,
        currentScreen: 'preferences',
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
        child: _isSaving
            ? const Center(
                child: LoadingIndicator(message: 'Saving preferences...'),
              )
            : TabBarView(
                controller: _tabController,
                children: [
                  _buildDisplayTab(),
                  _buildQuotesTab(),
                  _buildReportsTab(),
                  _buildNotificationsTab(),
                ],
              ),
      ),
    );
  }

  Widget _buildDisplayTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 600),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Display Preferences',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 24),

              // Theme
              CustomCard(
                useGlassmorphism: true,
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.palette, color: Colors.white),
                      title: const Text(
                        'Theme',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      subtitle: const Text(
                        'Choose your preferred theme',
                        style: TextStyle(color: Colors.white70),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      child: SegmentedButton<String>(
                        segments: const [
                          ButtonSegment(
                            value: 'dark',
                            label: Text('Dark'),
                            icon: Icon(Icons.dark_mode),
                          ),
                          ButtonSegment(
                            value: 'light',
                            label: Text('Light'),
                            icon: Icon(Icons.light_mode),
                          ),
                        ],
                        selected: {_preferences!.theme},
                        onSelectionChanged: (Set<String> newSelection) {
                          setState(() {
                            _preferences = _preferences!.copyWith(
                              theme: newSelection.first,
                            );
                          });
                        },
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Items per page
              CustomCard(
                useGlassmorphism: true,
                child: ListTile(
                  leading: const Icon(Icons.view_list, color: Colors.white),
                  title: const Text(
                    'Items per Page',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  subtitle: Text(
                    '${_preferences!.itemsPerPage} items',
                    style: const TextStyle(color: Colors.white70),
                  ),
                  trailing: SizedBox(
                    width: 200,
                    child: Slider(
                      value: _preferences!.itemsPerPage.toDouble(),
                      min: 10,
                      max: 100,
                      divisions: 9,
                      label: _preferences!.itemsPerPage.toString(),
                      onChanged: (value) {
                        setState(() {
                          _preferences = _preferences!.copyWith(
                            itemsPerPage: value.toInt(),
                          );
                        });
                      },
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Default View
              CustomCard(
                useGlassmorphism: true,
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(
                        Icons.view_module,
                        color: Colors.white,
                      ),
                      title: const Text(
                        'Default View',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      subtitle: const Text(
                        'Choose default list view',
                        style: TextStyle(color: Colors.white70),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      child: SegmentedButton<String>(
                        segments: const [
                          ButtonSegment(
                            value: 'grid',
                            label: Text('Grid'),
                            icon: Icon(Icons.grid_view),
                          ),
                          ButtonSegment(
                            value: 'list',
                            label: Text('List'),
                            icon: Icon(Icons.list),
                          ),
                        ],
                        selected: {_preferences!.defaultView},
                        onSelectionChanged: (Set<String> newSelection) {
                          setState(() {
                            _preferences = _preferences!.copyWith(
                              defaultView: newSelection.first,
                            );
                          });
                        },
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Display Options
              CustomCard(
                useGlassmorphism: true,
                child: Column(
                  children: [
                    SwitchListTile(
                      secondary: const Icon(Icons.archive, color: Colors.white),
                      title: const Text(
                        'Show Archived Items',
                        style: TextStyle(color: Colors.white),
                      ),
                      subtitle: const Text(
                        'Display archived items in lists',
                        style: TextStyle(color: Colors.white70),
                      ),
                      value: _preferences!.showArchivedItems,
                      onChanged: (value) {
                        setState(() {
                          _preferences = _preferences!.copyWith(
                            showArchivedItems: value,
                          );
                        });
                      },
                    ),
                    const Divider(color: Colors.white24),
                    SwitchListTile(
                      secondary: const Icon(Icons.refresh, color: Colors.white),
                      title: const Text(
                        'Auto Refresh Data',
                        style: TextStyle(color: Colors.white),
                      ),
                      subtitle: const Text(
                        'Automatically refresh data periodically',
                        style: TextStyle(color: Colors.white70),
                      ),
                      value: _preferences!.autoRefreshData,
                      onChanged: (value) {
                        setState(() {
                          _preferences = _preferences!.copyWith(
                            autoRefreshData: value,
                          );
                        });
                      },
                    ),
                    const Divider(color: Colors.white24),
                    SwitchListTile(
                      secondary: const Icon(
                        Icons.compress,
                        color: Colors.white,
                      ),
                      title: const Text(
                        'Compact Mode',
                        style: TextStyle(color: Colors.white),
                      ),
                      subtitle: const Text(
                        'Use compact layout for lists',
                        style: TextStyle(color: Colors.white70),
                      ),
                      value: _preferences!.compactMode,
                      onChanged: (value) {
                        setState(() {
                          _preferences = _preferences!.copyWith(
                            compactMode: value,
                          );
                        });
                      },
                    ),
                    const Divider(color: Colors.white24),
                    SwitchListTile(
                      secondary: const Icon(
                        Icons.help_outline,
                        color: Colors.white,
                      ),
                      title: const Text(
                        'Show Tooltips',
                        style: TextStyle(color: Colors.white),
                      ),
                      subtitle: const Text(
                        'Display helpful tooltips for features based on your permissions',
                        style: TextStyle(color: Colors.white70),
                      ),
                      value: _preferences!.customPreferences['tooltips_enabled'] as bool? ?? true,
                      onChanged: (value) async {
                        try {
                          await _preferencesService.updateCustomPreference(
                            widget.currentUser.id,
                            'tooltips_enabled',
                            value,
                          );
                          setState(() {
                            final customPrefs = Map<String, dynamic>.from(
                              _preferences!.customPreferences,
                            );
                            customPrefs['tooltips_enabled'] = value;
                            _preferences = _preferences!.copyWith(
                              customPreferences: customPrefs,
                            );
                          });
                        } catch (e) {
                          if (mounted) {
                            Helpers.showErrorSnackbar(
                              context,
                              'Failed to update tooltip setting: $e',
                            );
                          }
                        }
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildQuotesTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 600),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Quote & Invoice Defaults',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 24),

              // Default Discount
              CustomCard(
                useGlassmorphism: true,
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.discount, color: Colors.white),
                          const SizedBox(width: 12),
                          const Text(
                            'Default Discount',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Default discount amount: ${Helpers.formatCurrency(_preferences!.defaultDiscount)}',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _defaultDiscountController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        style: const TextStyle(color: Colors.white),
                        decoration: InputDecoration(
                          labelText: 'Enter default discount amount',
                          labelStyle: const TextStyle(color: Colors.white70),
                          prefixText: 'R ',
                          prefixStyle: const TextStyle(color: Colors.white),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: const BorderSide(color: Colors.white54),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: const BorderSide(color: Colors.white54),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: const BorderSide(color: Colors.white),
                          ),
                        ),
                        onChanged: (value) {
                          final discountValue = double.tryParse(value) ?? 0.0;
                          if (discountValue >= 0) {
                            setState(() {
                              _preferences = _preferences!.copyWith(
                                defaultDiscount: discountValue,
                              );
                            });
                          }
                        },
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Default Terms and Conditions
              CustomCard(
                useGlassmorphism: true,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.description, color: Colors.white),
                          SizedBox(width: 12),
                          Text(
                            'Default Terms & Conditions',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: TextEditingController(
                          text: _preferences!.defaultTermsAndConditions,
                        ),
                        maxLines: 3,
                        style: const TextStyle(color: Colors.white),
                        decoration: const InputDecoration(
                          hintText: 'Enter default terms and conditions',
                          hintStyle: TextStyle(color: Colors.white38),
                          border: OutlineInputBorder(),
                          enabledBorder: OutlineInputBorder(
                            borderSide: BorderSide(color: Colors.white24),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderSide: BorderSide(color: Colors.white),
                          ),
                        ),
                        onChanged: (value) {
                          _preferences = _preferences!.copyWith(
                            defaultTermsAndConditions: value,
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Survey Options
              CustomCard(
                useGlassmorphism: true,
                child: Column(
                  children: [
                    SwitchListTile(
                      secondary: const Icon(
                        Icons.assignment,
                        color: Colors.white,
                      ),
                      title: const Text(
                        'Include Survey Section',
                        style: TextStyle(color: Colors.white),
                      ),
                      subtitle: const Text(
                        'Show survey section in quotes',
                        style: TextStyle(color: Colors.white70),
                      ),
                      value: _preferences!.includeSurveySection,
                      onChanged: (value) {
                        setState(() {
                          _preferences = _preferences!.copyWith(
                            includeSurveySection: value,
                          );
                        });
                      },
                    ),
                    const Divider(color: Colors.white24),
                    SwitchListTile(
                      secondary: const Icon(Icons.phone, color: Colors.white),
                      title: const Text(
                        'Include Survey Phone',
                        style: TextStyle(color: Colors.white),
                      ),
                      subtitle: const Text(
                        'Show phone in survey section',
                        style: TextStyle(color: Colors.white70),
                      ),
                      value: _preferences!.includeSurveyPhone,
                      onChanged: (value) {
                        setState(() {
                          _preferences = _preferences!.copyWith(
                            includeSurveyPhone: value,
                          );
                        });
                      },
                    ),
                    const Divider(color: Colors.white24),
                    SwitchListTile(
                      secondary: const Icon(Icons.phone, color: Colors.white),
                      title: const Text(
                        'Include Preparer Phone',
                        style: TextStyle(color: Colors.white),
                      ),
                      subtitle: const Text(
                        'Show preparer phone number',
                        style: TextStyle(color: Colors.white70),
                      ),
                      value: _preferences!.includePreparerPhone,
                      onChanged: (value) {
                        setState(() {
                          _preferences = _preferences!.copyWith(
                            includePreparerPhone: value,
                          );
                        });
                      },
                    ),
                    const Divider(color: Colors.white24),
                    SwitchListTile(
                      secondary: const Icon(Icons.person, color: Colors.white),
                      title: const Text(
                        'Survey Completed By Me',
                        style: TextStyle(color: Colors.white),
                      ),
                      subtitle: const Text(
                        'Default surveyor to current user',
                        style: TextStyle(color: Colors.white70),
                      ),
                      value: _preferences!.surveyCompletedByMe,
                      onChanged: (value) {
                        setState(() {
                          _preferences = _preferences!.copyWith(
                            surveyCompletedByMe: value,
                          );
                        });
                      },
                    ),
                    const Divider(color: Colors.white24),
                    SwitchListTile(
                      secondary: const Icon(
                        Icons.local_shipping,
                        color: Colors.white,
                      ),
                      title: const Text(
                        'Same Delivery as Invoice',
                        style: TextStyle(color: Colors.white),
                      ),
                      subtitle: const Text(
                        'Use invoice address for delivery',
                        style: TextStyle(color: Colors.white70),
                      ),
                      value: _preferences!.sameDeliveryAsInvoice,
                      onChanged: (value) {
                        setState(() {
                          _preferences = _preferences!.copyWith(
                            sameDeliveryAsInvoice: value,
                          );
                        });
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildReportsTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 600),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Report Preferences',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 24),

              // Default Report Period
              CustomCard(
                useGlassmorphism: true,
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(
                        Icons.calendar_today,
                        color: Colors.white,
                      ),
                      title: const Text(
                        'Default Report Period',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      subtitle: const Text(
                        'Default time period for reports',
                        style: TextStyle(color: Colors.white70),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      child: SegmentedButton<String>(
                        segments: const [
                          ButtonSegment(value: 'day', label: Text('Day')),
                          ButtonSegment(value: 'week', label: Text('Week')),
                          ButtonSegment(value: 'month', label: Text('Month')),
                        ],
                        selected: {_preferences!.defaultReportPeriod},
                        onSelectionChanged: (Set<String> newSelection) {
                          setState(() {
                            _preferences = _preferences!.copyWith(
                              defaultReportPeriod: newSelection.first,
                            );
                          });
                        },
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Default Sales Group By
              CustomCard(
                useGlassmorphism: true,
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(
                        Icons.group_work,
                        color: Colors.white,
                      ),
                      title: const Text(
                        'Default Sales Grouping',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      subtitle: const Text(
                        'How to group sales data',
                        style: TextStyle(color: Colors.white70),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          ChoiceChip(
                            label: const Text('Day'),
                            selected:
                                _preferences!.defaultSalesGroupBy == 'day',
                            onSelected: (selected) {
                              if (selected) {
                                setState(() {
                                  _preferences = _preferences!.copyWith(
                                    defaultSalesGroupBy: 'day',
                                  );
                                });
                              }
                            },
                          ),
                          ChoiceChip(
                            label: const Text('Week'),
                            selected:
                                _preferences!.defaultSalesGroupBy == 'week',
                            onSelected: (selected) {
                              if (selected) {
                                setState(() {
                                  _preferences = _preferences!.copyWith(
                                    defaultSalesGroupBy: 'week',
                                  );
                                });
                              }
                            },
                          ),
                          ChoiceChip(
                            label: const Text('Month'),
                            selected:
                                _preferences!.defaultSalesGroupBy == 'month',
                            onSelected: (selected) {
                              if (selected) {
                                setState(() {
                                  _preferences = _preferences!.copyWith(
                                    defaultSalesGroupBy: 'month',
                                  );
                                });
                              }
                            },
                          ),
                          ChoiceChip(
                            label: const Text('Client'),
                            selected:
                                _preferences!.defaultSalesGroupBy == 'client',
                            onSelected: (selected) {
                              if (selected) {
                                setState(() {
                                  _preferences = _preferences!.copyWith(
                                    defaultSalesGroupBy: 'client',
                                  );
                                });
                              }
                            },
                          ),
                          ChoiceChip(
                            label: const Text('User'),
                            selected:
                                _preferences!.defaultSalesGroupBy == 'user',
                            onSelected: (selected) {
                              if (selected) {
                                setState(() {
                                  _preferences = _preferences!.copyWith(
                                    defaultSalesGroupBy: 'user',
                                  );
                                });
                              }
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNotificationsTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 600),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Notification Preferences',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 24),

              CustomCard(
                useGlassmorphism: true,
                child: Column(
                  children: [
                    SwitchListTile(
                      secondary: const Icon(Icons.email, color: Colors.white),
                      title: const Text(
                        'Email Notifications',
                        style: TextStyle(color: Colors.white),
                      ),
                      subtitle: const Text(
                        'Receive notifications via email',
                        style: TextStyle(color: Colors.white70),
                      ),
                      value: _preferences!.emailNotifications,
                      onChanged: (value) {
                        setState(() {
                          _preferences = _preferences!.copyWith(
                            emailNotifications: value,
                          );
                        });
                      },
                    ),
                    const Divider(color: Colors.white24),
                    SwitchListTile(
                      secondary: const Icon(
                        Icons.notifications,
                        color: Colors.white,
                      ),
                      title: const Text(
                        'Push Notifications',
                        style: TextStyle(color: Colors.white),
                      ),
                      subtitle: const Text(
                        'Receive push notifications',
                        style: TextStyle(color: Colors.white70),
                      ),
                      value: _preferences!.pushNotifications,
                      onChanged: (value) {
                        setState(() {
                          _preferences = _preferences!.copyWith(
                            pushNotifications: value,
                          );
                        });
                      },
                    ),
                    const Divider(color: Colors.white24),
                    SwitchListTile(
                      secondary: const Icon(Icons.alarm, color: Colors.white),
                      title: const Text(
                        'Quote Reminders',
                        style: TextStyle(color: Colors.white),
                      ),
                      subtitle: const Text(
                        'Receive reminders for pending quotes',
                        style: TextStyle(color: Colors.white70),
                      ),
                      value: _preferences!.quoteReminders,
                      onChanged: (value) {
                        setState(() {
                          _preferences = _preferences!.copyWith(
                            quoteReminders: value,
                          );
                        });
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

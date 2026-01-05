import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../models/user_model.dart';
import '../models/tax_settings_model.dart';
import '../services/system_settings_service.dart';
import '../services/special_access_service.dart';
import '../services/permission_service.dart';
import '../models/permission_model_v2.dart';
import '../utils/constants.dart';
import '../utils/helpers.dart';
import '../widgets/app_drawer.dart';
import '../widgets/custom_card.dart';
import '../widgets/custom_text_field.dart';
import '../widgets/loading_indicator.dart';

/// System Settings Screen
/// Manages tax settings, company settings, and email settings
/// Only accessible by Super Admins
class SystemSettingsScreen extends StatefulWidget {
  final UserModel? currentUser;

  const SystemSettingsScreen({super.key, this.currentUser});

  @override
  State<SystemSettingsScreen> createState() => _SystemSettingsScreenState();
}

class _SystemSettingsScreenState extends State<SystemSettingsScreen>
    with SingleTickerProviderStateMixin {
  final SystemSettingsService _settingsService = SystemSettingsService();
  final SpecialAccessService _accessService = SpecialAccessService();

  late TabController _tabController;
  bool _isLoading = true;

  // Tax settings
  List<TaxSettingsModel> _taxSettings = [];

  // Company settings
  CompanySettingsModel? _companySettings;

  // Email settings
  Map<String, dynamic>? _emailSettings;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _checkAccessAndLoadData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _checkAccessAndLoadData() async {
    setState(() {
      _isLoading = true;
    });

    try {
      // Check both special access and permissions
      final isSuperAdmin = await _accessService.isSuperAdmin();
      final permissionService = PermissionService();
      final canViewSettings = await permissionService.hasPermission(
        Permission.viewSystemSettings,
      );

      if (!isSuperAdmin || !canViewSettings) {
        if (mounted) {
          Helpers.showErrorSnackbar(
            context,
            'Access Denied: Only Super Admins can access System Settings',
          );
          Navigator.of(context).pop();
        }
        return;
      }

      await _loadAllSettings();

      setState(() {
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
      if (mounted) {
        Helpers.showErrorSnackbar(
          context,
          'Error loading settings: ${e.toString()}',
        );
      }
    }
  }

  Future<void> _loadAllSettings() async {
    final taxSettings = await _settingsService.getAllTaxSettings();
    final companySettings = await _settingsService.getCompanySettings();
    final emailSettings = await _settingsService.getEmailSettings();

    setState(() {
      _taxSettings = taxSettings;
      _companySettings = companySettings;
      _emailSettings = emailSettings;
    });
  }

  // ============ TAX SETTINGS ============

  Future<void> _showTaxSettingDialog([TaxSettingsModel? existing]) async {
    final formKey = GlobalKey<FormState>();
    final nameController = TextEditingController(text: existing?.name);
    final rateController = TextEditingController(
      text: existing?.rate.toString(),
    );
    final descriptionController = TextEditingController(
      text: existing?.description,
    );
    bool isDefault = existing?.isDefault ?? false;
    bool isActive = existing?.isActive ?? true;

    final result = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: Colors.grey[900],
          title: Text(
            existing == null ? 'Add Tax Setting' : 'Edit Tax Setting',
            style: const TextStyle(color: Colors.white),
          ),
          content: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CustomTextField(
                    label: 'Tax Name',
                    hint: 'e.g., VAT, GST, Sales Tax',
                    controller: nameController,
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Please enter a tax name';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  CustomTextField(
                    label: 'Tax Rate (%)',
                    hint: 'e.g., 15',
                    controller: rateController,
                    keyboardType: TextInputType.number,
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Please enter a tax rate';
                      }
                      if (double.tryParse(value) == null) {
                        return 'Please enter a valid number';
                      }
                      final rate = double.parse(value);
                      if (rate < 0 || rate > 100) {
                        return 'Rate must be between 0 and 100';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  CustomTextField(
                    label: 'Description (Optional)',
                    hint: 'Additional details',
                    controller: descriptionController,
                    maxLines: 2,
                  ),
                  const SizedBox(height: 16),
                  CheckboxListTile(
                    title: const Text(
                      'Set as Default',
                      style: TextStyle(color: Colors.white),
                    ),
                    subtitle: const Text(
                      'Use this tax rate by default',
                      style: TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                    value: isDefault,
                    onChanged: (value) {
                      setDialogState(() {
                        isDefault = value ?? false;
                      });
                    },
                    activeColor: AppConstants.primaryColor,
                  ),
                  CheckboxListTile(
                    title: const Text(
                      'Active',
                      style: TextStyle(color: Colors.white),
                    ),
                    subtitle: const Text(
                      'Enable this tax setting',
                      style: TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                    value: isActive,
                    onChanged: (value) {
                      setDialogState(() {
                        isActive = value ?? true;
                      });
                    },
                    activeColor: AppConstants.primaryColor,
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () {
                if (formKey.currentState!.validate()) {
                  Navigator.pop(context, true);
                }
              },
              style: TextButton.styleFrom(
                backgroundColor: AppConstants.primaryColor,
              ),
              child: const Text('Save', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );

    if (result != true) return;

    try {
      final taxSetting = TaxSettingsModel(
        id: existing?.id ?? const Uuid().v4(),
        name: nameController.text.trim(),
        rate: double.parse(rateController.text.trim()),
        description: descriptionController.text.trim().isEmpty
            ? null
            : descriptionController.text.trim(),
        isDefault: isDefault,
        isActive: isActive,
        createdAt: existing?.createdAt ?? DateTime.now(),
        updatedAt: DateTime.now(),
      );

      if (existing == null) {
        await _settingsService.createTaxSetting(taxSetting);
        if (mounted) {
          Helpers.showSuccessSnackbar(
            context,
            'Tax setting created successfully',
          );
        }
      } else {
        await _settingsService.updateTaxSetting(taxSetting);
        if (mounted) {
          Helpers.showSuccessSnackbar(
            context,
            'Tax setting updated successfully',
          );
        }
      }

      await _loadAllSettings();
    } catch (e) {
      if (mounted) {
        Helpers.showErrorSnackbar(
          context,
          'Error saving tax setting: ${e.toString()}',
        );
      }
    }
  }

  Future<void> _deleteTaxSetting(TaxSettingsModel setting) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.grey[900],
        title: const Text(
          'Delete Tax Setting',
          style: TextStyle(color: Colors.white),
        ),
        content: Text(
          'Are you sure you want to delete "${setting.name}"?',
          style: const TextStyle(color: Colors.white),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await _settingsService.deleteTaxSetting(setting.id);
      await _loadAllSettings();
      if (mounted) {
        Helpers.showSuccessSnackbar(
          context,
          'Tax setting deleted successfully',
        );
      }
    } catch (e) {
      if (mounted) {
        Helpers.showErrorSnackbar(
          context,
          'Error deleting tax setting: ${e.toString()}',
        );
      }
    }
  }

  Widget _buildTaxSettingsTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Tax Settings',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              ElevatedButton.icon(
                onPressed: () => _showTaxSettingDialog(),
                icon: const Icon(Icons.add),
                label: const Text('Add Tax'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppConstants.primaryColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'Configure tax rates for quotes and invoices',
            style: TextStyle(color: Colors.white70, fontSize: 14),
          ),
          const SizedBox(height: 24),
          if (_taxSettings.isEmpty)
            Center(
              child: Column(
                children: [
                  const SizedBox(height: 48),
                  Icon(Icons.receipt_long, size: 64, color: Colors.grey[600]),
                  const SizedBox(height: 16),
                  Text(
                    'No tax settings configured',
                    style: TextStyle(color: Colors.grey[400], fontSize: 16),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Add your first tax setting to get started',
                    style: TextStyle(color: Colors.grey[500], fontSize: 14),
                  ),
                ],
              ),
            )
          else
            ...List.generate(_taxSettings.length, (index) {
              final setting = _taxSettings[index];
              return CustomCard(
                useGlassmorphism: true,
                margin: const EdgeInsets.only(bottom: 12),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: setting.isActive
                        ? AppConstants.primaryColor
                        : Colors.grey,
                    child: Text(
                      '${setting.rate.toStringAsFixed(0)}%',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  title: Row(
                    children: [
                      Text(
                        setting.name,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      if (setting.isDefault) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.green,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Text(
                            'DEFAULT',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                      if (!setting.isActive) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.grey,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Text(
                            'INACTIVE',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  subtitle: setting.description != null
                      ? Text(
                          setting.description!,
                          style: const TextStyle(color: Colors.white70),
                        )
                      : null,
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.edit, color: Colors.blue),
                        onPressed: () => _showTaxSettingDialog(setting),
                        tooltip: 'Edit',
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete, color: Colors.red),
                        onPressed: () => _deleteTaxSetting(setting),
                        tooltip: 'Delete',
                      ),
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }

  // ============ COMPANY SETTINGS ============

  final _companyFormKey = GlobalKey<FormState>();
  final _companyNameController = TextEditingController();
  final _companyAddressController = TextEditingController();
  final _companyPhoneController = TextEditingController();
  final _companyEmailController = TextEditingController();
  final _companyWebsiteController = TextEditingController();
  final _taxNumberController = TextEditingController();
  final _registrationNumberController = TextEditingController();
  final _bankNameController = TextEditingController();
  final _bankAccountController = TextEditingController();
  final _bankBranchController = TextEditingController();

  void _loadCompanySettingsToForm() {
    if (_companySettings != null) {
      _companyNameController.text = _companySettings!.companyName;
      _companyAddressController.text = _companySettings!.companyAddress ?? '';
      _companyPhoneController.text = _companySettings!.companyPhone ?? '';
      _companyEmailController.text = _companySettings!.companyEmail ?? '';
      _companyWebsiteController.text = _companySettings!.companyWebsite ?? '';
      _taxNumberController.text = _companySettings!.taxNumber ?? '';
      _registrationNumberController.text =
          _companySettings!.registrationNumber ?? '';
      _bankNameController.text = _companySettings!.bankName ?? '';
      _bankAccountController.text = _companySettings!.bankAccountNumber ?? '';
      _bankBranchController.text = _companySettings!.bankBranch ?? '';
    }
  }

  Future<void> _saveCompanySettings() async {
    if (!_companyFormKey.currentState!.validate()) return;

    try {
      final settings = CompanySettingsModel(
        id: _companySettings?.id ?? const Uuid().v4(),
        companyName: _companyNameController.text.trim(),
        companyAddress: _companyAddressController.text.trim().isEmpty
            ? null
            : _companyAddressController.text.trim(),
        companyPhone: _companyPhoneController.text.trim().isEmpty
            ? null
            : _companyPhoneController.text.trim(),
        companyEmail: _companyEmailController.text.trim().isEmpty
            ? null
            : _companyEmailController.text.trim(),
        companyWebsite: _companyWebsiteController.text.trim().isEmpty
            ? null
            : _companyWebsiteController.text.trim(),
        taxNumber: _taxNumberController.text.trim().isEmpty
            ? null
            : _taxNumberController.text.trim(),
        registrationNumber: _registrationNumberController.text.trim().isEmpty
            ? null
            : _registrationNumberController.text.trim(),
        bankName: _bankNameController.text.trim().isEmpty
            ? null
            : _bankNameController.text.trim(),
        bankAccountNumber: _bankAccountController.text.trim().isEmpty
            ? null
            : _bankAccountController.text.trim(),
        bankBranch: _bankBranchController.text.trim().isEmpty
            ? null
            : _bankBranchController.text.trim(),
        companyLogo: _companySettings?.companyLogo,
        updatedAt: DateTime.now(),
      );

      await _settingsService.saveCompanySettings(settings);
      await _loadAllSettings();

      if (mounted) {
        Helpers.showSuccessSnackbar(
          context,
          'Company settings saved successfully',
        );
      }
    } catch (e) {
      if (mounted) {
        Helpers.showErrorSnackbar(
          context,
          'Error saving company settings: ${e.toString()}',
        );
      }
    }
  }

  Widget _buildCompanySettingsTab() {
    // Load settings into form when first opened
    if (_companySettings != null && _companyNameController.text.isEmpty) {
      _loadCompanySettingsToForm();
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Form(
        key: _companyFormKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Company Settings',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: _saveCompanySettings,
                  icon: const Icon(Icons.save),
                  label: const Text('Save'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppConstants.primaryColor,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
              'Configure your company information for quotes and invoices',
              style: TextStyle(color: Colors.white70, fontSize: 14),
            ),
            const SizedBox(height: 24),

            // Basic Information
            CustomCard(
              useGlassmorphism: true,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Basic Information',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 16),
                    CustomTextField(
                      label: 'Company Name *',
                      hint: 'Your company name',
                      controller: _companyNameController,
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Company name is required';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    CustomTextField(
                      label: 'Address',
                      hint: 'Company address',
                      controller: _companyAddressController,
                      maxLines: 2,
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: CustomTextField(
                            label: 'Phone',
                            hint: 'Contact number',
                            controller: _companyPhoneController,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: CustomTextField(
                            label: 'Email',
                            hint: 'contact@company.com',
                            controller: _companyEmailController,
                            keyboardType: TextInputType.emailAddress,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    CustomTextField(
                      label: 'Website',
                      hint: 'www.company.com',
                      controller: _companyWebsiteController,
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 16),

            // Registration Details
            CustomCard(
              useGlassmorphism: true,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Registration Details',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: CustomTextField(
                            label: 'Tax Number',
                            hint: 'VAT/Tax registration number',
                            controller: _taxNumberController,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: CustomTextField(
                            label: 'Registration Number',
                            hint: 'Company registration number',
                            controller: _registrationNumberController,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 16),

            // Banking Details
            CustomCard(
              useGlassmorphism: true,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Banking Details',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 16),
                    CustomTextField(
                      label: 'Bank Name',
                      hint: 'Name of your bank',
                      controller: _bankNameController,
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: CustomTextField(
                            label: 'Account Number',
                            hint: 'Bank account number',
                            controller: _bankAccountController,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: CustomTextField(
                            label: 'Branch Code',
                            hint: 'Branch code',
                            controller: _bankBranchController,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 24),

            // Save Button
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _saveCompanySettings,
                icon: const Icon(Icons.save),
                label: const Text('Save Company Settings'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppConstants.primaryColor,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ============ EMAIL SETTINGS ============

  final _emailFormKey = GlobalKey<FormState>();
  final _smtpHostController = TextEditingController();
  final _smtpPortController = TextEditingController();
  final _smtpUserController = TextEditingController();
  final _smtpPasswordController = TextEditingController();
  final _fromEmailController = TextEditingController();
  final _fromNameController = TextEditingController();
  final _replyToController = TextEditingController();
  String _smtpEncryption = 'tls';
  bool _isTestingEmail = false;

  void _loadEmailSettingsToForm() {
    if (_emailSettings != null) {
      _smtpHostController.text =
          (_emailSettings!['smtp_host'] as String?) ?? '';
      _smtpPortController.text = _emailSettings!['smtp_port']?.toString() ?? '';
      _smtpUserController.text =
          (_emailSettings!['smtp_user'] as String?) ?? '';
      _smtpPasswordController.text =
          (_emailSettings!['smtp_password'] as String?) ?? '';
      _fromEmailController.text =
          (_emailSettings!['from_email'] as String?) ?? '';
      _fromNameController.text =
          (_emailSettings!['from_name'] as String?) ?? '';
      _replyToController.text =
          (_emailSettings!['reply_to_email'] as String?) ?? '';
      _smtpEncryption =
          (_emailSettings!['smtp_encryption'] as String?) ?? 'tls';
    }
  }

  Future<void> _saveEmailSettings() async {
    if (!_emailFormKey.currentState!.validate()) return;

    try {
      final settings = {
        'smtp_host': _smtpHostController.text.trim(),
        'smtp_port': int.parse(_smtpPortController.text.trim()),
        'smtp_user': _smtpUserController.text.trim(),
        'smtp_password': _smtpPasswordController.text.trim(),
        'smtp_encryption': _smtpEncryption,
        'from_email': _fromEmailController.text.trim(),
        'from_name': _fromNameController.text.trim().isEmpty
            ? null
            : _fromNameController.text.trim(),
        'reply_to_email': _replyToController.text.trim().isEmpty
            ? null
            : _replyToController.text.trim(),
        'is_active': true,
      };

      await _settingsService.saveEmailSettings(settings);
      await _loadAllSettings();

      if (mounted) {
        Helpers.showSuccessSnackbar(
          context,
          'Email settings saved successfully',
        );
      }
    } catch (e) {
      if (mounted) {
        Helpers.showErrorSnackbar(
          context,
          'Error saving email settings: ${e.toString()}',
        );
      }
    }
  }

  Future<void> _testEmailSettings() async {
    if (!_emailFormKey.currentState!.validate()) {
      Helpers.showWarningSnackbar(
        context,
        'Please fill in all required fields first',
      );
      return;
    }

    setState(() {
      _isTestingEmail = true;
    });

    try {
      final settings = {
        'smtp_host': _smtpHostController.text.trim(),
        'smtp_port': int.parse(_smtpPortController.text.trim()),
        'smtp_user': _smtpUserController.text.trim(),
        'smtp_password': _smtpPasswordController.text.trim(),
        'smtp_encryption': _smtpEncryption,
        'from_email': _fromEmailController.text.trim(),
      };

      final success = await _settingsService.testEmailSettings(settings);

      setState(() {
        _isTestingEmail = false;
      });

      if (mounted) {
        if (success) {
          Helpers.showSuccessSnackbar(context, 'Email settings are valid!');
        } else {
          Helpers.showErrorSnackbar(
            context,
            'Email settings validation failed',
          );
        }
      }
    } catch (e) {
      setState(() {
        _isTestingEmail = false;
      });
      if (mounted) {
        Helpers.showErrorSnackbar(
          context,
          'Error testing email: ${e.toString()}',
        );
      }
    }
  }

  void _loadEmailPreset(String preset) {
    switch (preset) {
      case 'gmail':
        _smtpHostController.text = 'smtp.gmail.com';
        _smtpPortController.text = '587';
        _smtpEncryption = 'tls';
        break;
      case 'outlook':
        _smtpHostController.text = 'smtp-mail.outlook.com';
        _smtpPortController.text = '587';
        _smtpEncryption = 'tls';
        break;
      case 'yahoo':
        _smtpHostController.text = 'smtp.mail.yahoo.com';
        _smtpPortController.text = '587';
        _smtpEncryption = 'tls';
        break;
      case 'sendgrid':
        _smtpHostController.text = 'smtp.sendgrid.net';
        _smtpPortController.text = '587';
        _smtpEncryption = 'tls';
        break;
    }
    setState(() {});
  }

  Widget _buildEmailSettingsTab() {
    // Load settings into form when first opened
    if (_emailSettings != null && _smtpHostController.text.isEmpty) {
      _loadEmailSettingsToForm();
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Form(
        key: _emailFormKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Email Settings',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                Row(
                  children: [
                    ElevatedButton.icon(
                      onPressed: _isTestingEmail ? null : _testEmailSettings,
                      icon: _isTestingEmail
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.send),
                      label: Text(_isTestingEmail ? 'Testing...' : 'Test'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.blue,
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton.icon(
                      onPressed: _saveEmailSettings,
                      icon: const Icon(Icons.save),
                      label: const Text('Save'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppConstants.primaryColor,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
              'Configure SMTP settings for sending emails (Super Admin Only)',
              style: TextStyle(color: Colors.white70, fontSize: 14),
            ),
            const SizedBox(height: 24),

            // Email Provider Presets
            CustomCard(
              useGlassmorphism: true,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Quick Setup',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ElevatedButton.icon(
                          onPressed: () => _loadEmailPreset('gmail'),
                          icon: const Icon(Icons.email, size: 16),
                          label: const Text('Gmail'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.red,
                          ),
                        ),
                        ElevatedButton.icon(
                          onPressed: () => _loadEmailPreset('outlook'),
                          icon: const Icon(Icons.email, size: 16),
                          label: const Text('Outlook'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.blue,
                          ),
                        ),
                        ElevatedButton.icon(
                          onPressed: () => _loadEmailPreset('yahoo'),
                          icon: const Icon(Icons.email, size: 16),
                          label: const Text('Yahoo'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.purple,
                          ),
                        ),
                        ElevatedButton.icon(
                          onPressed: () => _loadEmailPreset('sendgrid'),
                          icon: const Icon(Icons.email, size: 16),
                          label: const Text('SendGrid'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.teal,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 16),

            // SMTP Settings
            CustomCard(
              useGlassmorphism: true,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'SMTP Server',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 16),
                    CustomTextField(
                      label: 'SMTP Host *',
                      hint: 'smtp.gmail.com',
                      controller: _smtpHostController,
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'SMTP host is required';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: CustomTextField(
                            label: 'SMTP Port *',
                            hint: '587',
                            controller: _smtpPortController,
                            keyboardType: TextInputType.number,
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return 'Port is required';
                              }
                              if (int.tryParse(value) == null) {
                                return 'Invalid port number';
                              }
                              return null;
                            },
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Encryption',
                                style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: 14,
                                ),
                              ),
                              const SizedBox(height: 8),
                              DropdownButtonFormField<String>(
                                initialValue: _smtpEncryption,
                                dropdownColor: Colors.grey[850],
                                style: const TextStyle(color: Colors.white),
                                decoration: InputDecoration(
                                  filled: true,
                                  fillColor: Colors.grey[850],
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(8),
                                    borderSide: BorderSide.none,
                                  ),
                                ),
                                items: const [
                                  DropdownMenuItem(
                                    value: 'tls',
                                    child: Text('TLS'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'ssl',
                                    child: Text('SSL'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'none',
                                    child: Text('None'),
                                  ),
                                ],
                                onChanged: (value) {
                                  setState(() {
                                    _smtpEncryption = value!;
                                  });
                                },
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    CustomTextField(
                      label: 'SMTP Username *',
                      hint: 'your-email@gmail.com',
                      controller: _smtpUserController,
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Username is required';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    CustomTextField(
                      label: 'SMTP Password *',
                      hint: 'Your app password',
                      controller: _smtpPasswordController,
                      obscureText: true,
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Password is required';
                        }
                        return null;
                      },
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 16),

            // Email Details
            CustomCard(
              useGlassmorphism: true,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Email Details',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 16),
                    CustomTextField(
                      label: 'From Email *',
                      hint: 'noreply@company.com',
                      controller: _fromEmailController,
                      keyboardType: TextInputType.emailAddress,
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'From email is required';
                        }
                        if (!value.contains('@')) {
                          return 'Invalid email address';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    CustomTextField(
                      label: 'From Name',
                      hint: 'Company Name',
                      controller: _fromNameController,
                    ),
                    const SizedBox(height: 16),
                    CustomTextField(
                      label: 'Reply-To Email',
                      hint: 'support@company.com',
                      controller: _replyToController,
                      keyboardType: TextInputType.emailAddress,
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 24),

            // Action Buttons
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _isTestingEmail ? null : _testEmailSettings,
                    icon: _isTestingEmail
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.send),
                    label: Text(
                      _isTestingEmail
                          ? 'Testing Email...'
                          : 'Test Email Settings',
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _saveEmailSettings,
                    icon: const Icon(Icons.save),
                    label: const Text('Save Email Settings'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppConstants.primaryColor,
                      padding: const EdgeInsets.symmetric(vertical: 16),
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

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(title: const Text('System Settings')),
        drawer: AppDrawer(
          currentUser: widget.currentUser,
          currentScreen: 'system_settings',
        ),
        body: const Center(child: LoadingIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('System Settings'),
        backgroundColor: const Color(0xFFEF6C00),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(icon: Icon(Icons.receipt_long), text: 'Tax'),
            Tab(icon: Icon(Icons.business), text: 'Company'),
            Tab(icon: Icon(Icons.email), text: 'Email'),
          ],
        ),
      ),
      drawer: AppDrawer(
        currentUser: widget.currentUser,
        currentScreen: 'system_settings',
      ),
      body: Container(
        decoration: BoxDecoration(
          image: DecorationImage(
            image: AssetImage(AppConstants.coverPath),
            fit: BoxFit.cover,
            alignment: const Alignment(-0.3, 0),
            colorFilter: ColorFilter.mode(
              Colors.black.withAlpha(150),
              BlendMode.darken,
            ),
          ),
        ),
        child: TabBarView(
          controller: _tabController,
          children: [
            _buildTaxSettingsTab(),
            _buildCompanySettingsTab(),
            _buildEmailSettingsTab(),
          ],
        ),
      ),
    );
  }
}

import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import '../providers/clients_provider.dart';

import '../models/client_model.dart';
import '../services/client_service.dart';
import '../widgets/custom_button.dart';
import '../widgets/custom_text_field.dart';
import '../widgets/loading_indicator.dart';
import '../utils/constants.dart';
import '../utils/validators.dart';

class AddClientScreen extends StatefulWidget {
  final ClientModel? clientToEdit;

  const AddClientScreen({super.key, this.clientToEdit});

  @override
  State<AddClientScreen> createState() => _AddClientScreenState();
}

class _AddClientScreenState extends State<AddClientScreen> {
  final _formKey = GlobalKey<FormState>();
  // Essential client fields that map to PDF invoice
  final _companyNameController = TextEditingController();
  final _locationController = TextEditingController();
  final _vatNumberController = TextEditingController();
  final _contactPersonController = TextEditingController();
  final _mobileNoController = TextEditingController();
  final _emailAddressController = TextEditingController();
  final _creditLimitController = TextEditingController();

  bool _isLoading = false;
  String? _errorMessage;
  String? _successMessage;

  @override
  void initState() {
    super.initState();
    if (widget.clientToEdit != null) {
      _populateFieldsForEdit();
    } else {
      _loadCurrentUser();
    }
  }

  void _populateFieldsForEdit() {
    final client = widget.clientToEdit!;
    _companyNameController.text = client.name;
    _locationController.text = client.address;
    _vatNumberController.text = client.vatNumber;
    _contactPersonController.text = client.contactFirstName;
    _mobileNoController.text = client.contactPhone;
    _emailAddressController.text = client.contactEmail;
    _creditLimitController.text = client.creditLimit.toString();
  }

  Future<void> _loadCurrentUser() async {
    // No longer needed - removed auto-population
  }

  @override
  void dispose() {
    _companyNameController.dispose();
    _locationController.dispose();
    _vatNumberController.dispose();
    _contactPersonController.dispose();
    _mobileNoController.dispose();
    _emailAddressController.dispose();
    _creditLimitController.dispose();
    super.dispose();
  }

  Future<void> _addClient() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _successMessage = null;
    });

    try {
      final clientService = Provider.of<ClientService>(context, listen: false);
      final isEditing = widget.clientToEdit != null;

      // Create client model with the essential fields
      final creditLimit =
          double.tryParse(_creditLimitController.text.trim()) ?? 0.0;

      final client = ClientModel(
        id: isEditing ? widget.clientToEdit!.id : const Uuid().v4(),
        name: _companyNameController.text.trim(),
        address: _locationController.text.trim(),
        vatNumber: _vatNumberController.text.trim(),
        contactFirstName: _contactPersonController.text.trim(),
        contactPhone: _mobileNoController.text.trim(),
        contactEmail: _emailAddressController.text.trim(),
        creditLimit: creditLimit,
      );

      // Add or update client in database
      final clientsProvider = Provider.of<ClientsProvider>(
        context,
        listen: false,
      );
      ClientModel resultClient;
      if (isEditing) {
        await clientService.updateClient(client);
        // Fetch the updated client from database to ensure we have latest data
        final updatedClient = await clientService.getClientById(client.id);
        resultClient = updatedClient ?? client;
      } else {
        resultClient = await clientService.addClient(client);
      }

      // Notify provider to refresh clients list
      await clientsProvider.refresh();

      // Set success message
      setState(() {
        _successMessage = isEditing
            ? 'Client updated successfully!'
            : 'Client added successfully!';
        _isLoading = false;
      });

      // Use a simpler approach without Future.delayed
      if (mounted) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            Navigator.pop(context, resultClient);
          }
        });
      }
    } catch (e) {
      setState(() {
        _errorMessage = e.toString();
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.clientToEdit != null;
    return Scaffold(
      appBar: AppBar(
        title: Text(isEditing ? 'Edit Client' : 'Add Client'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      extendBodyBehindAppBar: true,
      body: Stack(
        children: [
          SizedBox.expand(
            child: Container(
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
            ),
          ),
          SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16.0, 60, 16.0, 16.0),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Error Message
                  if (_errorMessage != null)
                    Container(
                      padding: const EdgeInsets.all(12),
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(
                        color: Colors.red.shade100,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.red),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            _errorMessage!,
                            style: const TextStyle(color: Colors.red),
                          ),
                        ],
                      ),
                    ),

                  // Success Message
                  if (_successMessage != null)
                    Container(
                      padding: const EdgeInsets.all(12),
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(
                        color: Colors.green.shade100,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.green),
                      ),
                      child: Text(
                        _successMessage!,
                        style: const TextStyle(color: Colors.green),
                      ),
                    ),

                  // Client Information Heading - outside card, centered
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.only(bottom: 20),
                      child: Text(
                        'Client Information',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                          letterSpacing: 1.2,
                          shadows: [
                            Shadow(
                              color: Colors.black54,
                              offset: Offset(2, 2),
                              blurRadius: 4,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  // Client Information Section with glassmorphism styling
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: const Color(
                            0x26FFFFFF,
                          ), // White with 15% opacity
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: const Color(
                              0x33FFFFFF,
                            ), // White with 20% opacity
                            width: 1.5,
                          ),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(
                                0x4D000000,
                              ), // Black with 30% opacity
                              blurRadius: 10,
                              spreadRadius: 1,
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            CustomTextField(
                              label: 'Company Name',
                              hint: "Please enter the Company's Name",
                              controller: _companyNameController,
                              validator: (value) {
                                if (value == null || value.isEmpty) {
                                  return 'Please enter company name';
                                }
                                return null;
                              },
                              useLoginStyle: true,
                            ),
                            const SizedBox(height: 16),
                            CustomTextField(
                              label: 'Location',
                              hint: "Please enter the company's Location",
                              controller: _locationController,
                              maxLines: 3,
                              validator: (value) {
                                if (value == null || value.isEmpty) {
                                  return 'Please enter location';
                                }
                                return null;
                              },
                              useLoginStyle: true,
                            ),
                            const SizedBox(height: 16),
                            CustomTextField(
                              label: 'VAT No',
                              hint: "Please enter the company's VAT Number",
                              controller: _vatNumberController,
                              keyboardType: TextInputType.text,
                              useLoginStyle: true,
                            ),
                            const SizedBox(height: 16),
                            CustomTextField(
                              label: 'Contact Person',
                              hint:
                                  "Please enter the contact Person's First & Last Name",
                              controller: _contactPersonController,
                              useLoginStyle: true,
                            ),
                            const SizedBox(height: 16),
                            CustomTextField(
                              label: 'Mobile No',
                              hint:
                                  "Please enter the mobile number of your Contact Person",
                              controller: _mobileNoController,
                              keyboardType: TextInputType.phone,
                              useLoginStyle: true,
                            ),
                            const SizedBox(height: 16),
                            CustomTextField(
                              label: 'Email Address',
                              hint:
                                  "Please enter the email address of the contact person",
                              controller: _emailAddressController,
                              keyboardType: TextInputType.emailAddress,
                              validator: Validators.email,
                              useLoginStyle: true,
                            ),
                            const SizedBox(height: 16),
                            CustomTextField(
                              label: 'Credit Limit (Optional)',
                              hint: "Enter maximum credit limit (e.g., 50000)",
                              controller: _creditLimitController,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              validator: (value) {
                                if (value == null || value.isEmpty) {
                                  return null; // Optional field
                                }
                                final number = double.tryParse(value);
                                if (number == null) {
                                  return 'Please enter a valid number';
                                }
                                if (number < 0) {
                                  return 'Credit limit cannot be negative';
                                }
                                return null;
                              },
                              useLoginStyle: true,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Add Client Button with glassmorphism styling
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: const Color(
                            0x26FFFFFF,
                          ), // White with 15% opacity
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: const Color(
                              0x33FFFFFF,
                            ), // White with 20% opacity
                            width: 1.5,
                          ),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(
                                0x4D000000,
                              ), // Black with 30% opacity
                              blurRadius: 10,
                              spreadRadius: 1,
                            ),
                          ],
                        ),
                        child: _isLoading
                            ? Center(
                                child: LoadingIndicator(
                                  message: isEditing
                                      ? 'Updating client...'
                                      : 'Adding client...',
                                ),
                              )
                            : CustomButton(
                                text: isEditing
                                    ? 'Update Client'
                                    : 'Add Client',
                                onPressed: _addClient,
                                icon: isEditing
                                    ? Icons.save
                                    : Icons.add_business,
                              ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

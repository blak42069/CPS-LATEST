import '../utils/validators.dart';

class ClientModel {
  final String id;
  final String name;
  final String clientCode; // Format: CC0001, CC0002, etc.
  final String address;
  final String deliveryAddress;
  // Legacy field - will be replaced by contact_first_name and contact_last_name
  final String contactPerson;
  // Legacy fields - will be replaced by more specific fields
  final String phone;
  final String email;

  // New company fields
  final String vatNumber;
  final String location;
  final String locationMapPin;

  // New contact person fields
  final String contactFirstName;
  final String contactLastName;
  final String contactPhone;
  final String contactEmail;

  // Surveyor fields
  final String surveyorName;
  final String surveyorPhone;
  final String surveyorEmail;

  // Quote preparer fields
  final String preparerName;
  final String preparerPhone;
  final String preparerEmail;

  // Credit management
  final double creditLimit;
  final bool creditLimitEnabled;

  // Additional address fields
  final String city;
  final String province;
  final String postalCode;

  // Status
  final bool isActive;

  ClientModel({
    required this.id,
    required this.name,
    this.clientCode = '', // Will be generated when client is created
    required this.address,
    this.deliveryAddress = '',
    this.contactPerson = '',
    this.phone = '',
    this.email = '',
    this.vatNumber = '',
    this.location = '',
    this.locationMapPin = '',
    this.contactFirstName = '',
    this.contactLastName = '',
    this.contactPhone = '',
    this.contactEmail = '',
    this.surveyorName = '',
    this.surveyorPhone = '',
    this.surveyorEmail = '',
    this.preparerName = '',
    this.preparerPhone = '',
    this.preparerEmail = '',
    this.creditLimit = 0.0,
    this.creditLimitEnabled = false,
    this.city = '',
    this.province = '',
    this.postalCode = '',
    this.isActive = true,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'client_code': clientCode,
      'address': address,
      'deliveryAddress': deliveryAddress,
      'contactPerson': contactPerson,
      'phone': phone,
      'email': email,
      'vatNumber': vatNumber,
      'location': location,
      'locationMapPin': locationMapPin,
      'contactFirstName': contactFirstName,
      'contactLastName': contactLastName,
      'contactPhone': contactPhone,
      'contactEmail': contactEmail,
      'surveyorName': surveyorName,
      'surveyorPhone': surveyorPhone,
      'surveyorEmail': surveyorEmail,
      'preparerName': preparerName,
      'preparerPhone': preparerPhone,
      'preparerEmail': preparerEmail,
      'creditLimit': creditLimit,
      'creditLimitEnabled': creditLimitEnabled,
      'city': city,
      'province': province,
      'postalCode': postalCode,
      'isActive': isActive,
    };
  }

  factory ClientModel.fromMap(Map<String, dynamic> map, String id) {
    return ClientModel(
      id: id,
      name: (map['name'] as String?) ?? '',
      clientCode: (map['client_code'] as String?) ?? '',
      address: (map['address'] as String?) ?? '',
      deliveryAddress: (map['delivery_address'] as String?) ?? '',
      contactPerson: (map['contact_person'] as String?) ?? '',
      phone: (map['phone'] as String?) ?? '',
      email: (map['email'] as String?) ?? '',
      vatNumber: (map['vat_number'] as String?) ?? '',
      location: (map['location'] as String?) ?? '',
      locationMapPin: (map['location_map_pin'] as String?) ?? '',
      contactFirstName: (map['contact_first_name'] as String?) ?? '',
      contactLastName: (map['contact_last_name'] as String?) ?? '',
      contactPhone: (map['contact_phone'] as String?) ?? '',
      contactEmail: (map['contact_email'] as String?) ?? '',
      surveyorName: (map['surveyor_name'] as String?) ?? '',
      surveyorPhone: (map['surveyor_phone'] as String?) ?? '',
      surveyorEmail: (map['surveyor_email'] as String?) ?? '',
      preparerName: (map['preparer_name'] as String?) ?? '',
      preparerPhone: (map['preparer_phone'] as String?) ?? '',
      preparerEmail: (map['preparer_email'] as String?) ?? '',
      creditLimit: ((map['credit_limit'] as num?) ?? 0.0).toDouble(),
      creditLimitEnabled: (map['credit_limit_enabled'] as bool?) ?? false,
      city: (map['city'] as String?) ?? '',
      province: (map['province'] as String?) ?? '',
      postalCode: (map['postal_code'] as String?) ?? '',
      isActive: (map['is_active'] as bool?) ?? true,
    );
  }

  ClientModel copyWith({
    String? id,
    String? name,
    String? clientCode,
    String? address,
    String? deliveryAddress,
    String? contactPerson,
    String? phone,
    String? email,
    String? vatNumber,
    String? location,
    String? locationMapPin,
    String? contactFirstName,
    String? contactLastName,
    String? contactPhone,
    String? contactEmail,
    String? surveyorName,
    String? surveyorPhone,
    String? surveyorEmail,
    String? preparerName,
    String? preparerPhone,
    String? preparerEmail,
    double? creditLimit,
    bool? creditLimitEnabled,
    String? city,
    String? province,
    String? postalCode,
    bool? isActive,
  }) {
    return ClientModel(
      id: id ?? this.id,
      name: name ?? this.name,
      clientCode: clientCode ?? this.clientCode,
      address: address ?? this.address,
      deliveryAddress: deliveryAddress ?? this.deliveryAddress,
      contactPerson: contactPerson ?? this.contactPerson,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      vatNumber: vatNumber ?? this.vatNumber,
      location: location ?? this.location,
      locationMapPin: locationMapPin ?? this.locationMapPin,
      contactFirstName: contactFirstName ?? this.contactFirstName,
      contactLastName: contactLastName ?? this.contactLastName,
      contactPhone: contactPhone ?? this.contactPhone,
      contactEmail: contactEmail ?? this.contactEmail,
      surveyorName: surveyorName ?? this.surveyorName,
      surveyorPhone: surveyorPhone ?? this.surveyorPhone,
      surveyorEmail: surveyorEmail ?? this.surveyorEmail,
      preparerName: preparerName ?? this.preparerName,
      preparerPhone: preparerPhone ?? this.preparerPhone,
      preparerEmail: preparerEmail ?? this.preparerEmail,
      creditLimit: creditLimit ?? this.creditLimit,
      creditLimitEnabled: creditLimitEnabled ?? this.creditLimitEnabled,
      city: city ?? this.city,
      province: province ?? this.province,
      postalCode: postalCode ?? this.postalCode,
      isActive: isActive ?? this.isActive,
    );
  }

  /// Validate the client
  List<String> validate() {
    final errors = <String>[];

    // Validate name (required)
    final nameError = Validators.required(name, fieldName: 'Company name');
    if (nameError != null) errors.add(nameError);

    // Validate address/location (required)
    final addressError = Validators.required(address, fieldName: 'Location');
    if (addressError != null) errors.add(addressError);

    // Validate contact email if provided (optional but validated if present)
    if (contactEmail.isNotEmpty) {
      final emailError = Validators.email(contactEmail);
      if (emailError != null) errors.add('Email: $emailError');
    }

    // Validate contact phone if provided (optional but validated if present)
    if (contactPhone.isNotEmpty) {
      final phoneError = Validators.phone(contactPhone);
      if (phoneError != null) errors.add('Mobile No: $phoneError');
    }

    // VAT number is optional - no validation required

    return errors;
  }
}

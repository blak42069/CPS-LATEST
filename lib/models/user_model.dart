import '../utils/validators.dart';

class UserModel {
  final String id;
  final String firstName;
  final String lastName;
  final String pin;
  final String? email;
  final String? phone;
  final bool isAdmin;
  final int failedAttempts;
  final DateTime? lockedUntil;
  final bool isLocked;
  final String? profilePicture;
  final String? contactNumber;
  final bool isActive;
  final String? authId; // Supabase Auth user ID

  UserModel({
    required this.id,
    required this.firstName,
    required this.lastName,
    required this.pin,
    this.email,
    this.phone,
    this.isAdmin = false,
    this.failedAttempts = 0,
    this.lockedUntil,
    this.isLocked = false,
    this.profilePicture,
    this.contactNumber,
    this.isActive = true,
    this.authId,
  });

  String get fullName => '$firstName $lastName';

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'firstName': firstName,
      'lastName': lastName,
      'pin': pin,
      'email': email,
      'phone': phone,
      'isAdmin': isAdmin,
      'failedAttempts': failedAttempts,
      'lockedUntil': lockedUntil?.millisecondsSinceEpoch,
      'isLocked': isLocked,
      'profilePicture': profilePicture,
      'contactNumber': contactNumber,
      'isActive': isActive,
      'authId': authId,
    };
  }

  factory UserModel.fromMap(Map<String, dynamic> map, String id) {
    return UserModel(
      id: id,
      firstName: (map['firstName'] as String?) ?? '',
      lastName: (map['lastName'] as String?) ?? '',
      pin: (map['pin'] as String?) ?? '',
      email: map['email'] as String?,
      phone: map['phone'] as String?,
      isAdmin: (map['isAdmin'] as bool?) ?? false,
      failedAttempts: (map['failedAttempts'] as int?) ?? 0,
      lockedUntil: map['lockedUntil'] != null
          ? DateTime.fromMillisecondsSinceEpoch(map['lockedUntil'] as int)
          : null,
      isLocked: (map['isLocked'] as bool?) ?? false,
      profilePicture: map['profilePicture'] as String?,
      contactNumber:
          (map['contactNumber'] as String?) ?? (map['phone'] as String?),
      isActive: (map['isActive'] as bool?) ?? true,
      authId: map['authId'] as String?,
    );
  }

  UserModel copyWith({
    String? id,
    String? firstName,
    String? lastName,
    String? pin,
    String? email,
    String? phone,
    bool? isAdmin,
    int? failedAttempts,
    DateTime? lockedUntil,
    bool? isLocked,
    String? profilePicture,
    String? contactNumber,
    bool? isActive,
    String? authId,
  }) {
    return UserModel(
      id: id ?? this.id,
      firstName: firstName ?? this.firstName,
      lastName: lastName ?? this.lastName,
      pin: pin ?? this.pin,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      isAdmin: isAdmin ?? this.isAdmin,
      failedAttempts: failedAttempts ?? this.failedAttempts,
      lockedUntil: lockedUntil ?? this.lockedUntil,
      isLocked: isLocked ?? this.isLocked,
      profilePicture: profilePicture ?? this.profilePicture,
      contactNumber: contactNumber ?? this.contactNumber,
      isActive: isActive ?? this.isActive,
      authId: authId ?? this.authId,
    );
  }

  /// Validate the user
  List<String> validate() {
    final errors = <String>[];

    // Validate first name
    final firstNameError = Validators.required(
      firstName,
      fieldName: 'First name',
    );
    if (firstNameError != null) errors.add(firstNameError);

    // Validate last name
    final lastNameError = Validators.required(lastName, fieldName: 'Last name');
    if (lastNameError != null) errors.add(lastNameError);

    // Validate PIN
    final pinError = Validators.pin(pin);
    if (pinError != null) errors.add(pinError);

    // Validate email if provided
    if (email != null && email!.isNotEmpty) {
      final emailError = Validators.cpsEmail(email);
      if (emailError != null) errors.add('Email: $emailError');
    }

    // Validate phone if provided
    if (phone != null && phone!.isNotEmpty) {
      final phoneError = Validators.phone(phone);
      if (phoneError != null) errors.add('Phone: $phoneError');
    }

    // Validate failed attempts
    if (failedAttempts < 0 || failedAttempts > 10) {
      errors.add('Failed attempts must be between 0 and 10');
    }

    return errors;
  }
}

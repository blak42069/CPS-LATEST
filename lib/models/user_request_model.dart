class UserRequestModel {
  final String id;
  final String firstName;
  final String lastName;
  final String email;
  final String phone;
  final String pin;
  final DateTime requestDate;
  final String status; // 'pending', 'approved', 'rejected'
  final DateTime? actionedAt;
  final String? actionedBy;

  UserRequestModel({
    required this.id,
    required this.firstName,
    required this.lastName,
    required this.email,
    this.phone = '',
    required this.pin,
    required this.requestDate,
    required this.status,
    this.actionedAt,
    this.actionedBy,
  });

  String get fullName => '$firstName $lastName';

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'firstName': firstName,
      'lastName': lastName,
      'email': email,
      'phone': phone,
      'pin': pin,
      'requestDate': requestDate.millisecondsSinceEpoch,
      'status': status,
      'actionedAt': actionedAt?.millisecondsSinceEpoch,
      'actionedBy': actionedBy,
    };
  }

  factory UserRequestModel.fromMap(Map<String, dynamic> map, String id) {
    return UserRequestModel(
      id: id,
      firstName: (map['firstName'] as String?) ?? '',
      lastName: (map['lastName'] as String?) ?? '',
      email: (map['email'] as String?) ?? '',
      phone: (map['phone'] as String?) ?? '',
      pin: (map['pin'] as String?) ?? '',
      requestDate: map['requestDate'] != null
          ? DateTime.fromMillisecondsSinceEpoch(map['requestDate'] as int)
          : DateTime.now(),
      status: (map['status'] as String?) ?? 'pending',
      actionedAt: map['actionedAt'] != null
          ? DateTime.fromMillisecondsSinceEpoch(map['actionedAt'] as int)
          : null,
      actionedBy: map['actionedBy'] as String?,
    );
  }

  UserRequestModel copyWith({
    String? id,
    String? firstName,
    String? lastName,
    String? email,
    String? phone,
    String? pin,
    DateTime? requestDate,
    String? status,
    DateTime? actionedAt,
    String? actionedBy,
  }) {
    return UserRequestModel(
      id: id ?? this.id,
      firstName: firstName ?? this.firstName,
      lastName: lastName ?? this.lastName,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      pin: pin ?? this.pin,
      requestDate: requestDate ?? this.requestDate,
      status: status ?? this.status,
      actionedAt: actionedAt ?? this.actionedAt,
      actionedBy: actionedBy ?? this.actionedBy,
    );
  }
}

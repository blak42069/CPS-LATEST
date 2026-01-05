/// Comprehensive validation utilities for the CPS Smart Central app
class Validators {
  // ==================== STRING VALIDATIONS ====================

  /// Validate that a string is not empty
  static String? required(String? value, {String fieldName = 'This field'}) {
    if (value == null || value.trim().isEmpty) {
      return '$fieldName is required';
    }
    return null;
  }

  /// Validate minimum length
  static String? minLength(
    String? value,
    int minLength, {
    String fieldName = 'This field',
  }) {
    if (value == null || value.isEmpty) return null;
    if (value.length < minLength) {
      return '$fieldName must be at least $minLength characters';
    }
    return null;
  }

  /// Validate maximum length
  static String? maxLength(
    String? value,
    int maxLength, {
    String fieldName = 'This field',
  }) {
    if (value == null || value.isEmpty) return null;
    if (value.length > maxLength) {
      return '$fieldName must not exceed $maxLength characters';
    }
    return null;
  }

  /// Validate length range
  static String? lengthRange(
    String? value,
    int min,
    int max, {
    String fieldName = 'This field',
  }) {
    if (value == null || value.isEmpty) return null;
    if (value.length < min || value.length > max) {
      return '$fieldName must be between $min and $max characters';
    }
    return null;
  }

  // ==================== EMAIL VALIDATIONS ====================

  /// Validate email format
  static String? email(String? value) {
    if (value == null || value.isEmpty) return null;

    final emailRegex = RegExp(
      r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$',
    );

    if (!emailRegex.hasMatch(value)) {
      return 'Please enter a valid email address';
    }
    return null;
  }

  /// Validate CPS email (must be @cprotections.co.za)
  static String? cpsEmail(String? value) {
    if (value == null || value.isEmpty) return null;

    final emailError = email(value);
    if (emailError != null) return emailError;

    if (!value.toLowerCase().endsWith('@cprotections.co.za')) {
      return 'Email must be a valid @cprotections.co.za address';
    }
    return null;
  }

  // ==================== NUMERIC VALIDATIONS ====================

  /// Validate that value is a number
  static String? numeric(String? value, {String fieldName = 'This field'}) {
    if (value == null || value.isEmpty) return null;

    if (double.tryParse(value) == null) {
      return '$fieldName must be a valid number';
    }
    return null;
  }

  /// Validate that value is a positive number
  static String? positiveNumber(
    String? value, {
    String fieldName = 'This field',
  }) {
    if (value == null || value.isEmpty) return null;

    final number = double.tryParse(value);
    if (number == null) {
      return '$fieldName must be a valid number';
    }
    if (number <= 0) {
      return '$fieldName must be greater than 0';
    }
    return null;
  }

  /// Validate that value is non-negative
  static String? nonNegativeNumber(
    String? value, {
    String fieldName = 'This field',
  }) {
    if (value == null || value.isEmpty) return null;

    final number = double.tryParse(value);
    if (number == null) {
      return '$fieldName must be a valid number';
    }
    if (number < 0) {
      return '$fieldName cannot be negative';
    }
    return null;
  }

  /// Validate number range
  static String? numberRange(
    String? value,
    double min,
    double max, {
    String fieldName = 'This field',
  }) {
    if (value == null || value.isEmpty) return null;

    final number = double.tryParse(value);
    if (number == null) {
      return '$fieldName must be a valid number';
    }
    if (number < min || number > max) {
      return '$fieldName must be between $min and $max';
    }
    return null;
  }

  // ==================== PRICE/DISCOUNT VALIDATIONS ====================

  /// Validate price (must be positive)
  static String? price(String? value) {
    return positiveNumber(value, fieldName: 'Price');
  }

  /// Validate discount (currency amount, must be positive)
  static String? discount(String? value) {
    if (value == null || value.isEmpty) return null;

    final number = double.tryParse(value);
    if (number == null) {
      return 'Discount must be a valid number';
    }
    if (number < 0) {
      return 'Discount cannot be negative';
    }
    return null;
  }

  /// Validate discount (as double, currency amount)
  static String? discountValue(double? value) {
    if (value == null) return null;

    if (value < 0) {
      return 'Discount cannot be negative';
    }
    return null;
  }

  // ==================== PIN VALIDATIONS ====================

  /// Validate PIN (must be 4 digits)
  static String? pin(String? value) {
    if (value == null || value.isEmpty) {
      return 'PIN is required';
    }

    final pinRegex = RegExp(r'^\d{4}$');
    if (!pinRegex.hasMatch(value)) {
      return 'PIN must be exactly 4 digits';
    }
    return null;
  }

  // ==================== PHONE VALIDATIONS ====================

  /// Validate phone number
  static String? phone(String? value) {
    if (value == null || value.isEmpty) return null;

    // Remove spaces, dashes, and parentheses for validation
    final cleaned = value.replaceAll(RegExp(r'[\s\-\(\)]'), '');

    // Check if it's a valid phone number (10+ digits, optional + prefix)
    final phoneRegex = RegExp(r'^\+?\d{10,}$');
    if (!phoneRegex.hasMatch(cleaned)) {
      return 'Please enter a valid phone number (at least 10 digits)';
    }
    return null;
  }

  // ==================== VAT NUMBER VALIDATIONS ====================

  /// Validate South African VAT number
  static String? vatNumber(String? value) {
    if (value == null || value.isEmpty) return null;

    // South African VAT numbers are 10 digits
    final cleaned = value.replaceAll(RegExp(r'\s'), '');
    final vatRegex = RegExp(r'^\d{10}$');

    if (!vatRegex.hasMatch(cleaned)) {
      return 'VAT number must be 10 digits';
    }
    return null;
  }

  // ==================== COMPOSITE VALIDATIONS ====================

  /// Combine multiple validators
  static String? Function(String?) combine(
    List<String? Function(String?)> validators,
  ) {
    return (String? value) {
      for (final validator in validators) {
        final error = validator(value);
        if (error != null) return error;
      }
      return null;
    };
  }

  /// Validate required email
  static String? requiredEmail(String? value) {
    return combine([(v) => required(v, fieldName: 'Email'), email])(value);
  }

  /// Validate required CPS email
  static String? requiredCpsEmail(String? value) {
    return combine([(v) => required(v, fieldName: 'Email'), cpsEmail])(value);
  }

  /// Validate required phone
  static String? requiredPhone(String? value) {
    return combine([(v) => required(v, fieldName: 'Phone number'), phone])(
      value,
    );
  }

  /// Validate required price
  static String? requiredPrice(String? value) {
    return combine([(v) => required(v, fieldName: 'Price'), price])(value);
  }

  // ==================== CUSTOM VALIDATIONS ====================

  /// Validate that two values match (e.g., password confirmation)
  static String? match(
    String? value,
    String? otherValue, {
    String fieldName = 'This field',
  }) {
    if (value == null || value.isEmpty) return null;

    if (value != otherValue) {
      return '$fieldName does not match';
    }
    return null;
  }

  /// Validate using a custom regex pattern
  static String? pattern(
    String? value,
    RegExp pattern, {
    String errorMessage = 'Invalid format',
  }) {
    if (value == null || value.isEmpty) return null;

    if (!pattern.hasMatch(value)) {
      return errorMessage;
    }
    return null;
  }

  /// Validate using a custom condition
  static String? custom(
    String? value,
    bool Function(String) condition, {
    String errorMessage = 'Invalid value',
  }) {
    if (value == null || value.isEmpty) return null;

    if (!condition(value)) {
      return errorMessage;
    }
    return null;
  }
}

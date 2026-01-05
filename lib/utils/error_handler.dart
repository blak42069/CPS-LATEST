import 'package:flutter/foundation.dart';
import 'logger.dart';

/// Centralized error handling utility
/// Provides user-friendly error messages and logging
class ErrorHandler {
  static final Logger _logger = Logger.getLogger('ErrorHandler');

  /// Convert technical errors to user-friendly messages
  static String getUserFriendlyMessage(dynamic error) {
    final errorString = error.toString();

    // Network errors
    if (errorString.contains('SocketException') ||
        errorString.contains('NetworkException') ||
        errorString.contains('Failed host lookup')) {
      return 'Unable to connect to the server. Please check your internet connection and try again.';
    }

    // Timeout errors
    if (errorString.contains('TimeoutException') ||
        errorString.contains('timeout')) {
      return 'The request took too long. Please try again.';
    }

    // Authentication errors
    if (errorString.contains('Invalid login credentials') ||
        errorString.contains('Authentication failed')) {
      return 'Invalid email or password. Please try again.';
    }

    if (errorString.contains('locked')) {
      return errorString.replaceFirst('Exception: ', '');
    }

    // Database errors
    if (errorString.contains('UNIQUE constraint failed') ||
        errorString.contains('duplicate key')) {
      return 'This record already exists. Please use a different value.';
    }

    if (errorString.contains('FOREIGN KEY constraint failed')) {
      return 'Cannot delete this record because it is being used elsewhere.';
    }

    // Validation errors
    if (errorString.contains('PIN must be')) {
      return errorString.replaceFirst('Exception: ', '');
    }

    if (errorString.contains('Email must be')) {
      return errorString.replaceFirst('Exception: ', '');
    }

    // File/Storage errors
    if (errorString.contains('File size exceeds')) {
      return errorString.replaceFirst('Exception: ', '');
    }

    if (errorString.contains('Permission denied')) {
      return 'Permission denied. Please check your access rights.';
    }

    // Supabase errors
    if (errorString.contains('JWT')) {
      return 'Your session has expired. Please log in again.';
    }

    // Generic exception with message
    if (errorString.startsWith('Exception: ')) {
      return errorString.replaceFirst('Exception: ', '');
    }

    // Default fallback
    if (kDebugMode) {
      return 'An error occurred: $errorString';
    } else {
      return 'An unexpected error occurred. Please try again or contact support.';
    }
  }

  /// Log and return user-friendly error
  static String handleError(dynamic error, {String? context}) {
    final contextStr = context != null ? '[$context] ' : '';
    _logger.e('${contextStr}Error: $error');

    if (kDebugMode) {
      debugPrint('${contextStr}Error details: $error');
    }

    return getUserFriendlyMessage(error);
  }

  /// Handle async operation with error handling
  static Future<T> handleAsync<T>(
    Future<T> Function() operation, {
    required String context,
    T? fallbackValue,
  }) async {
    try {
      return await operation();
    } catch (e) {
      final message = handleError(e, context: context);
      if (fallbackValue != null) {
        return fallbackValue;
      }
      throw Exception(message);
    }
  }

  /// Validate and execute operation
  static Future<T> validateAndExecute<T>(
    Future<T> Function() operation, {
    required String context,
    List<ValidationRule>? validations,
  }) async {
    // Run validations first
    if (validations != null) {
      for (final validation in validations) {
        if (!validation.isValid()) {
          throw Exception(validation.errorMessage);
        }
      }
    }

    // Execute operation with error handling
    return handleAsync(operation, context: context);
  }
}

/// Validation rule for use with ErrorHandler
class ValidationRule {
  final bool Function() isValid;
  final String errorMessage;

  ValidationRule({required this.isValid, required this.errorMessage});
}

/// Common validation rules
class CommonValidations {
  static ValidationRule required(dynamic value, String fieldName) {
    return ValidationRule(
      isValid: () => value != null && value.toString().isNotEmpty,
      errorMessage: '$fieldName is required',
    );
  }

  static ValidationRule minLength(
    String value,
    int minLength,
    String fieldName,
  ) {
    return ValidationRule(
      isValid: () => value.length >= minLength,
      errorMessage: '$fieldName must be at least $minLength characters',
    );
  }

  static ValidationRule maxLength(
    String value,
    int maxLength,
    String fieldName,
  ) {
    return ValidationRule(
      isValid: () => value.length <= maxLength,
      errorMessage: '$fieldName must not exceed $maxLength characters',
    );
  }

  static ValidationRule email(String value) {
    return ValidationRule(
      isValid: () {
        final emailRegex = RegExp(
          r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$',
        );
        return emailRegex.hasMatch(value);
      },
      errorMessage: 'Please enter a valid email address',
    );
  }

  static ValidationRule numeric(String value, String fieldName) {
    return ValidationRule(
      isValid: () => double.tryParse(value) != null,
      errorMessage: '$fieldName must be a valid number',
    );
  }

  static ValidationRule positiveNumber(double value, String fieldName) {
    return ValidationRule(
      isValid: () => value > 0,
      errorMessage: '$fieldName must be greater than 0',
    );
  }

  static ValidationRule range(
    double value,
    double min,
    double max,
    String fieldName,
  ) {
    return ValidationRule(
      isValid: () => value >= min && value <= max,
      errorMessage: '$fieldName must be between $min and $max',
    );
  }

  static ValidationRule pin(String value) {
    return ValidationRule(
      isValid: () {
        final pinRegex = RegExp(r'^\d{4}$');
        return pinRegex.hasMatch(value);
      },
      errorMessage: 'PIN must be exactly 4 digits',
    );
  }

  static ValidationRule phone(String value) {
    return ValidationRule(
      isValid: () {
        final phoneRegex = RegExp(r'^\+?[\d\s\-\(\)]{10,}$');
        return phoneRegex.hasMatch(value);
      },
      errorMessage: 'Please enter a valid phone number',
    );
  }
}

import 'dart:convert';
import 'package:crypto/crypto.dart';

/// Security utilities for password/PIN hashing and verification
class SecurityUtils {
  /// Hash a PIN using SHA-256
  ///
  /// This function takes a plain text PIN and returns a hashed version
  /// that can be safely stored in the database.
  ///
  /// Example:
  /// ```dart
  /// final hashedPin = SecurityUtils.hashPin('1234');
  /// ```
  static String hashPin(String pin) {
    // Add a salt to make the hash more secure
    // In production, you might want to use a unique salt per user
    final salt = 'cps_quote_invoice_salt_2024';
    final saltedPin = '$pin$salt';

    // Convert to bytes and hash
    final bytes = utf8.encode(saltedPin);
    final digest = sha256.convert(bytes);

    return digest.toString();
  }

  /// Verify a PIN against a stored hash
  ///
  /// This function takes a plain text PIN and a stored hash,
  /// and returns true if they match.
  ///
  /// Example:
  /// ```dart
  /// final isValid = SecurityUtils.verifyPin('1234', storedHash);
  /// ```
  static bool verifyPin(String pin, String storedHash) {
    final hashedPin = hashPin(pin);
    return hashedPin == storedHash;
  }

  /// Hash a password using SHA-256
  ///
  /// Similar to hashPin but for passwords
  static String hashPassword(String password) {
    final salt = 'cps_quote_invoice_password_salt_2024';
    final saltedPassword = '$password$salt';

    final bytes = utf8.encode(saltedPassword);
    final digest = sha256.convert(bytes);

    return digest.toString();
  }

  /// Verify a password against a stored hash
  static bool verifyPassword(String password, String storedHash) {
    final hashedPassword = hashPassword(password);
    return hashedPassword == storedHash;
  }

  /// Generate a random token for password reset, etc.
  static String generateToken(int length) {
    const chars =
        'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789';
    final random = DateTime.now().millisecondsSinceEpoch;

    return List.generate(length, (index) {
      final charIndex = (random + index) % chars.length;
      return chars[charIndex];
    }).join();
  }
}

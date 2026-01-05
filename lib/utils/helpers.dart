import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'constants.dart';

class Helpers {
  // Show success snackbar with consistent styling
  static void showSuccessSnackbar(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.check_circle, color: Colors.white),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
        backgroundColor: AppConstants.successColor,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  // Show error snackbar with consistent styling
  static void showErrorSnackbar(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.error, color: Colors.white),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
        backgroundColor: AppConstants.errorColor,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        duration: const Duration(seconds: 4),
      ),
    );
  }

  // Show info snackbar with consistent styling
  static void showInfoSnackbar(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.info, color: Colors.white),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
        backgroundColor: AppConstants.primaryColor,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  // Show warning snackbar with consistent styling
  static void showWarningSnackbar(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.warning, color: Colors.white),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
        backgroundColor: Colors.orange,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  // Round to 2 decimal places (for currency calculations)
  static double roundCurrency(double amount) {
    return (amount * 100).roundToDouble() / 100;
  }

  // Format currency with R symbol
  static String formatCurrency(double amount) {
    final formatter = NumberFormat.currency(
      symbol: AppConstants.currencySymbol,
      decimalDigits: 2,
    );
    return formatter.format(amount);
  }

  // Format date
  static String formatDate(DateTime date) {
    return DateFormat('dd/MM/yyyy').format(date);
  }

  // Format date in short format for document numbers (dd-mm-yy)
  static String formatDateShort(DateTime date) {
    return DateFormat('dd-MM-yy').format(date);
  }

  // Format time for document numbers (_Thh:mm:ss)
  static String formatTimeForDocNumber(DateTime dateTime) {
    return '_T${DateFormat('HH:mm:ss').format(dateTime)}';
  }

  // Validate PIN (must be 4 digits)
  static bool isValidPin(String pin) {
    final RegExp pinRegex = RegExp(r'^\d{4}$');
    return pinRegex.hasMatch(pin);
  }

  // Validate email (must be @cprotections.co.za for all users)
  static bool isValidEmail(String email) {
    // Basic email validation
    final RegExp emailRegex = RegExp(
      r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$',
    );

    if (!emailRegex.hasMatch(email)) {
      return false;
    }

    // All users must have @cprotections.co.za email
    return email.toLowerCase().endsWith('@cprotections.co.za');
  }

  // Calculate if a user is locked out
  static bool isUserLocked(DateTime? lockedUntil) {
    if (lockedUntil == null) return false;
    return DateTime.now().isBefore(lockedUntil);
  }

  // Calculate lock date (3 days from now)
  static DateTime calculateLockDate() {
    return DateTime.now().add(Duration(days: AppConstants.lockDurationDays));
  }

  static DateTime toSouthAfricaTime(DateTime dateTime) {
    return dateTime.toUtc().add(const Duration(hours: 2));
  }

  static String formatDateTime(DateTime dateTime) {
    return DateFormat('dd/MM/yyyy HH:mm').format(toSouthAfricaTime(dateTime));
  }

  static String formatChatTimestamp(DateTime dateTime) {
    final saNow = toSouthAfricaTime(DateTime.now());
    final saDateTime = toSouthAfricaTime(dateTime);
    final today = DateTime(saNow.year, saNow.month, saNow.day);
    final messageDate = DateTime(saDateTime.year, saDateTime.month, saDateTime.day);
    final daysDifference = today.difference(messageDate).inDays;

    final time = DateFormat('h:mm a').format(saDateTime);
    if (daysDifference == 0) return time;
    if (daysDifference == 1) return 'Yesterday $time';
    if (daysDifference <= 7) return '${DateFormat('EEEE').format(saDateTime)} $time';
    return '${DateFormat('dd/MM/yyyy').format(saDateTime)} $time';
  }

  static String formatRelativeTimestamp(DateTime dateTime) {
    final now = toSouthAfricaTime(DateTime.now());
    final dt = toSouthAfricaTime(dateTime);
    final difference = now.difference(dt);

    if (difference.inMinutes < 1) return 'Just now';
    if (difference.inMinutes < 60) return '${difference.inMinutes}m ago';
    if (difference.inHours < 24) return '${difference.inHours}h ago';
    if (difference.inDays < 7) return '${difference.inDays}d ago';
    return DateFormat('MMM d, y').format(dt);
  }

  // Extract number of days from terms and conditions text
  // Example: "Quotes valid for 11 days from quotation date..." -> 11
  // Example: "Quotes valid for 60 days from quotation date..." -> 60
  static int extractDaysFromTerms(String termsAndConditions) {
    try {
      // Pattern to match "valid for X days" where X is a number
      final regex = RegExp(r'valid for (\d+)\s+days?', caseSensitive: false);
      final match = regex.firstMatch(termsAndConditions);
      if (match != null && match.groupCount >= 1) {
        final daysStr = match.group(1);
        if (daysStr != null) {
          final days = int.tryParse(daysStr);
          if (days != null && days > 0) {
            return days;
          }
        }
      }
    } catch (e) {
      // If parsing fails, return default of 60 days
    }
    // Default to 60 days if parsing fails
    return 60;
  }

  // Get appropriate ImageProvider for profile picture
  // Handles data URLs (base64), network URLs, and local file paths
  static ImageProvider? getProfileImageProvider(String? imagePath) {
    if (imagePath == null || imagePath.isEmpty) {
      return null;
    }

    // Check if it's a data URL (base64)
    if (imagePath.startsWith('data:')) {
      try {
        // Extract base64 data from data URL
        final base64String = imagePath.split(',').last;
        final bytes = base64Decode(base64String);
        return MemoryImage(bytes);
      } catch (e) {
        return null;
      }
    }

    // Check if it's a network URL (http/https)
    if (imagePath.startsWith('http://') || imagePath.startsWith('https://')) {
      return NetworkImage(imagePath);
    }

    // Otherwise, treat it as a local file path
    if (!kIsWeb) {
      try {
        final file = File(imagePath);
        if (file.existsSync()) {
          return FileImage(file);
        }
      } catch (e) {
        // If file doesn't exist or error, return null
        return null;
      }
    }

    return null;
  }
}

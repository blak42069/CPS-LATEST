import 'package:flutter/material.dart';

class AppConstants {
  // Company Information
  static const String companyName = 'Canyon Protection Services (Pty) Ltd';
  static const String companyLocation = 'Menar';
  static const String companyAddress =
      '68 Grayston Dr, Sandown, Sandton, 2031, Johannesburg';
  static const String companyPhone = '(+27) 11 594 9101';
  static const String companyEmail = 'info@cprotections.co.za';
  static const String companyWebsite = 'www.cprotections.co.za';
  static const String companyRegistration = 'CK2008/123456/23';

  // Company Hours
  static const Map<String, String> companyHours = {
    'Monday': '8 am to 5 pm',
    'Tuesday': '8 am to 5 pm',
    'Wednesday': '8 am to 5 pm',
    'Thursday': '8 am to 5 pm',
    'Friday': '8 am to 5 pm',
    'Saturday': 'Closed',
    'Sunday': 'Closed',
  };

  // App Theme Colors
  static const Color primaryColor = Color(0xFFEF6C00); // Orange 800
  static const Color accentColor = Color(0xFFEB8937); // Orange
  static const Color backgroundColor = Color(
    0xFFF8F9FA,
  ); // Light gray (slightly lighter for better contrast)
  static const Color textColor = Color(0xFF1F2937); // Dark gray
  static const Color errorColor = Color(0xFFDC2626); // Red
  static const Color successColor = Color(0xFF059669); // Green

  // Text Colors
  static const Color lightTextColor = Color(
    0xFFF8F9FA,
  ); // Light text for dark backgrounds
  static const Color secondaryTextColor = Color(
    0xFF6B7280,
  ); // Secondary text color

  // Dashboard Card Colors - Based on company logo
  static const Color orangeColor = Color(0xFFEB8937); // Orange
  static const Color darkOrangeColor = Color(0xFFC44C27); // Dark Orange/Red
  static const Color redBrownColor = Color(0xFF8D261C); // Red Brown
  static const Color grayColor = Color(0xFF656766); // Gray
  static const Color greenColor = Color(0xFF2E7D32); // Green

  // UI Enhancement Colors
  static const Color cardBackgroundColor = Color(
    0x99000000,
  ); // Semi-transparent black for cards
  static const Color cardColor = Color(
    0x99000000,
  ); // Alias for cardBackgroundColor
  static const Color shadowColor = Color(0x40000000); // Shadow color
  static const Color dividerColor = Color(0xFF323232); // Darker divider color

  // Currency Symbol
  static const String currencySymbol = 'R';

  // VAT Rate (15%)
  static const double vatRate = 0.15;

  // Lock Duration (in days) for failed PIN attempts
  static const int lockDurationDays = 3;

  // Max Failed PIN Attempts
  static const int maxFailedAttempts = 3;

  // App Version
  static const String appVersion = '1.0.0';
  static const String appBuildNumber = '1';

  // Assets
  static const String logoPath = 'assets/images/CPS_Logo.png';
  static const String logo2Path = 'assets/images/CPS_Logo2.png';
  static const String companyLogoPath = 'assets/logo/thecpslogo.png';
  static const String companyLogoPathFallback =
      'assets/images/CPS_Logo.png'; // Changed fallback to a different image
  static const String coverPath = 'assets/images/cps_cover5.jpg';
}

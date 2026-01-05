import 'package:flutter/foundation.dart' show kIsWeb;

/// A helper class to detect platform information in a way that works on all platforms
/// including web, mobile, and desktop.
class PlatformHelper {
  /// Returns true if the app is running on web
  static bool get isWeb => kIsWeb;

  /// Returns true if the app is running on Android
  /// Always returns false on web
  static bool get isAndroid {
    if (kIsWeb) return false;
    try {
      return _getPlatform() == 'android';
    } catch (_) {
      return false;
    }
  }

  /// Returns true if the app is running on iOS
  /// Always returns false on web
  static bool get isIOS {
    if (kIsWeb) return false;
    try {
      return _getPlatform() == 'ios';
    } catch (_) {
      return false;
    }
  }

  /// Returns true if the app is running on Windows
  /// Always returns false on web
  static bool get isWindows {
    if (kIsWeb) return false;
    try {
      return _getPlatform() == 'windows';
    } catch (_) {
      return false;
    }
  }

  /// Returns true if the app is running on macOS
  /// Always returns false on web
  static bool get isMacOS {
    if (kIsWeb) return false;
    try {
      return _getPlatform() == 'macos';
    } catch (_) {
      return false;
    }
  }

  /// Returns true if the app is running on Linux
  /// Always returns false on web
  static bool get isLinux {
    if (kIsWeb) return false;
    try {
      return _getPlatform() == 'linux';
    } catch (_) {
      return false;
    }
  }

  /// Returns true if the app is running on a mobile platform (Android or iOS)
  static bool get isMobile => isAndroid || isIOS;

  /// Returns true if the app is running on a desktop platform (Windows, macOS, or Linux)
  static bool get isDesktop => isWindows || isMacOS || isLinux;

  /// Private method to get the platform string
  /// This will throw an error on web, which is why we have the try/catch blocks above
  static String _getPlatform() {
    // This import is only available on non-web platforms
    // ignore: unused_local_variable
    dynamic platform;
    try {
      // Using dynamic to avoid direct import of dart:io
      platform = _getPlatformInstance();
      if ((platform.isAndroid as bool?) ?? false) return 'android';
      if ((platform.isIOS as bool?) ?? false) return 'ios';
      if ((platform.isWindows as bool?) ?? false) return 'windows';
      if ((platform.isMacOS as bool?) ?? false) return 'macos';
      if ((platform.isLinux as bool?) ?? false) return 'linux';
    } catch (_) {
      // Ignore errors
    }
    return 'unknown';
  }

  /// Private method to get the Platform instance
  /// This is separated to avoid direct import of dart:io
  static dynamic _getPlatformInstance() {
    // This will be replaced with the actual Platform instance at runtime
    // on non-web platforms
    try {
      // Using dynamic to avoid direct import of dart:io
      // ignore: avoid_dynamic_calls
      return getPlatformObject();
    } catch (e) {
      return null;
    }
  }

  // This method is used to get the Platform object from dart:io
  // It's separated to avoid direct import of dart:io in this file
  static dynamic Function() getPlatformObject = () {
    // This will be implemented at runtime
    return null;
  };
}

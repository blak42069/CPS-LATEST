import 'dart:io' as io;
import 'platform_helper.dart';

/// Implementation of platform helper methods for IO platforms (non-web)
class PlatformHelperIO {
  /// Register the IO implementation
  static void register() {
    // Override the getPlatformObject method to return the actual Platform object
    PlatformHelper.getPlatformObject = () => io.Platform;
  }
}

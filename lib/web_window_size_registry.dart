import 'package:flutter/foundation.dart' show kIsWeb;
import 'web_window_size.dart';
import 'web_window_size_io.dart'
    if (dart.library.js) 'web_window_size_web.dart';

/// Register the appropriate implementation for the current platform
class WebWindowSizeRegistry {
  static void register() {
    if (kIsWeb) {
      // Override the getDocumentObjectImpl method to return the actual document object
      // on web platforms
      getDocumentObjectImpl = getDocumentObject;
    }
  }
}

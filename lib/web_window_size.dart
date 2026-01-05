// Stub file for web platform
import 'package:flutter/material.dart';

// These functions provide web-specific implementations
// but don't actually do anything on web except for title
void setWindowTitle(String title) {
  // Set document title if available
  try {
    // Using dynamic to avoid direct import of dart:html
    // which would cause issues on non-web platforms
    dynamic document = getDocumentObjectImpl();
    if (document != null) {
      document.title = title;
    }
  } catch (e) {
    // Ignore errors on platforms where this isn't supported
  }
}

void setWindowMinSize(Size size) {
  // Not applicable for web
}

void setWindowMaxSize(Size size) {
  // Not applicable for web
}

// This function is used to get the document object from dart:html
// It's separated to avoid direct import of dart:html in this file
// Making it non-private so it can be accessed from web_window_size_registry.dart
dynamic Function() getDocumentObjectImpl = () {
  // This will be replaced with the actual document object at runtime
  // on web platforms
  return null;
};

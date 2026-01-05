import 'package:flutter/foundation.dart';
import 'dart:collection';

/// Log levels for the application
enum LogLevel { debug, info, warning, error }

/// A simple logging utility for the application
class Logger {
  /// The tag/category for this logger instance
  final String tag;

  /// The minimum log level to display
  static LogLevel _minLevel = kDebugMode ? LogLevel.debug : LogLevel.info;

  /// In-memory log buffer (last 1000 entries)
  static final Queue<LogEntry> _logBuffer = Queue<LogEntry>();
  static const int _maxBufferSize = 1000;

  /// Constructor
  Logger(this.tag);

  /// Set the minimum log level for all loggers
  static void setMinLevel(LogLevel level) {
    _minLevel = level;
  }

  /// Log a debug message
  void d(String message) {
    _log(LogLevel.debug, message);
  }

  /// Log an info message
  void i(String message) {
    _log(LogLevel.info, message);
  }

  /// Log a warning message
  void w(String message) {
    _log(LogLevel.warning, message);
  }

  /// Log an error message
  void e(String message, [Object? error, StackTrace? stackTrace]) {
    _log(LogLevel.error, message, error, stackTrace);
  }

  /// Internal logging method
  void _log(
    LogLevel level,
    String message, [
    Object? error,
    StackTrace? stackTrace,
  ]) {
    if (level.index < _minLevel.index) return;

    final levelStr = level.toString().split('.').last.toUpperCase();
    final timestamp = DateTime.now();
    final logMessage = '[$timestamp] $levelStr/$tag: $message';

    // Add to buffer
    final entry = LogEntry(
      timestamp: timestamp,
      level: level,
      tag: tag,
      message: message,
      error: error,
      stackTrace: stackTrace,
    );

    _logBuffer.add(entry);
    if (_logBuffer.length > _maxBufferSize) {
      _logBuffer.removeFirst();
    }

    if (kDebugMode) {
      if (error != null) {
        debugPrint('$logMessage\nError: $error');
        if (stackTrace != null) {
          debugPrint('StackTrace: $stackTrace');
        }
      } else {
        debugPrint(logMessage);
      }
    }
  }

  /// Create a logger with a specific tag
  static Logger getLogger(String tag) {
    return Logger(tag);
  }

  /// Get all logs from buffer
  static List<LogEntry> getLogs({LogLevel? minLevel}) {
    if (minLevel == null) {
      return _logBuffer.toList();
    }
    return _logBuffer
        .where((entry) => entry.level.index >= minLevel.index)
        .toList();
  }

  /// Clear log buffer
  static void clearLogs() {
    _logBuffer.clear();
  }

  /// Export logs as string
  static String exportLogs({LogLevel? minLevel}) {
    final logs = getLogs(minLevel: minLevel);
    return logs.map((entry) => entry.toString()).join('\n');
  }
}

/// Log entry model
class LogEntry {
  final DateTime timestamp;
  final LogLevel level;
  final String tag;
  final String message;
  final Object? error;
  final StackTrace? stackTrace;

  LogEntry({
    required this.timestamp,
    required this.level,
    required this.tag,
    required this.message,
    this.error,
    this.stackTrace,
  });

  @override
  String toString() {
    final levelStr = level.toString().split('.').last.toUpperCase();
    final buffer = StringBuffer();
    buffer.write('[$timestamp] $levelStr/$tag: $message');

    if (error != null) {
      buffer.write('\nError: $error');
    }

    if (stackTrace != null) {
      buffer.write('\nStackTrace: $stackTrace');
    }

    return buffer.toString();
  }
}

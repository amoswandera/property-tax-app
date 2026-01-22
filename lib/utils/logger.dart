import 'dart:developer' as developer;
import 'package:flutter/foundation.dart';
import 'package:logging/logging.dart';

class AppLogger {
  static final AppLogger _instance = AppLogger._internal();
  final Logger _logger = Logger('PropertyTaxApp');
  bool _isInitialized = false;

  factory AppLogger() => _instance;

  AppLogger._internal() {
    _init();
  }

  void _init() {
    if (_isInitialized) return;

    // Configure logging
    Logger.root.level = kDebugMode ? Level.ALL : Level.INFO;
    
    Logger.root.onRecord.listen((record) {
      final message = '${record.level.name}: ${record.time}: ${record.message}';
      
      // Print to console in debug mode
      if (kDebugMode) {
        developer.log(
          message,
          time: record.time,
          sequenceNumber: record.sequenceNumber,
          level: record.level.value,
          name: record.loggerName,
          zone: record.zone,
          error: record.error,
          stackTrace: record.stackTrace,
        );
      }
      
      // TODO: In production, you might want to log to a file or remote service
      // _logToFile(message, record);
    });

    _isInitialized = true;
  }

  // Log methods
  void v(String message, {dynamic error, StackTrace? stackTrace}) {
    _logger.finest(message, error, stackTrace);
  }

  void d(String message, {dynamic error, StackTrace? stackTrace}) {
    _logger.fine(message, error, stackTrace);
  }

  void i(String message, {dynamic error, StackTrace? stackTrace}) {
    _logger.info(message, error, stackTrace);
  }

  void w(String message, {dynamic error, StackTrace? stackTrace}) {
    _logger.warning(message, error, stackTrace);
  }

  void e(String message, {dynamic error, StackTrace? stackTrace}) {
    _logger.severe(message, error, stackTrace);
  }

  void wtf(String message, {dynamic error, StackTrace? stackTrace}) {
    _logger.shout(message, error, stackTrace);
  }

  // Log network requests
  void network(String method, String url, {dynamic body, dynamic headers, dynamic response, int? statusCode}) {
    final buffer = StringBuffer()
      ..writeln('$method $url')
      ..writeln('Status: $statusCode');
    
    if (headers != null) {
      buffer.writeln('Headers:');
      if (headers is Map) {
        headers.forEach((key, value) => buffer.writeln('  $key: $value'));
      } else {
        buffer.writeln('  $headers');
      }
    }
    
    if (body != null) {
      buffer.writeln('Body:');
      buffer.writeln('  $body');
    }
    
    if (response != null) {
      buffer.writeln('Response:');
      buffer.writeln('  $response');
    }
    
    _logger.fine(buffer.toString());
  }

  // Log sync operations
  void sync(String operation, {String? details, dynamic data}) {
    final buffer = StringBuffer('Sync: $operation');
    if (details != null) buffer.writeln(' - $details');
    if (data != null) buffer.writeln('Data: $data');
    _logger.info(buffer.toString());
  }

  // Log database operations
  void db(String operation, {String? table, dynamic data}) {
    final buffer = StringBuffer('DB: $operation');
    if (table != null) buffer.write(' on $table');
    if (data != null) buffer.writeln('\nData: $data');
    _logger.fine(buffer.toString());
  }

  // Log UI events
  void ui(String event, {String? screen, dynamic data}) {
    final buffer = StringBuffer('UI: $event');
    if (screen != null) buffer.write(' on $screen');
    if (data != null) buffer.writeln('\nData: $data');
    _logger.finest(buffer.toString());
  }

  // Log authentication events
  void auth(String event, {String? userId, bool? success}) {
    final buffer = StringBuffer('AUTH: $event');
    if (userId != null) buffer.write(' for user $userId');
    if (success != null) buffer.write(' - ${success ? 'SUCCESS' : 'FAILED'}');
    _logger.info(buffer.toString());
  }

  // Log errors with additional context
  void error(String message, dynamic error, StackTrace? stackTrace, {String? context}) {
    final buffer = StringBuffer('ERROR: $message');
    if (context != null) buffer.writeln('\nContext: $context');
    _logger.severe(buffer.toString(), error, stackTrace);
  }
}

// Global logger instance
final logger = AppLogger();

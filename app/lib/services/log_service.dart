import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

class LogEntry {
  final DateTime timestamp;
  final String level;
  final String tag;
  final String message;
  final String? error;
  final String? stackTrace;

  const LogEntry({
    required this.timestamp,
    required this.level,
    required this.tag,
    required this.message,
    this.error,
    this.stackTrace,
  });

  Map<String, dynamic> toJson() => {
    'timestamp': timestamp.toIso8601String(),
    'level': level,
    'tag': tag,
    'message': message,
    if (error != null) 'error': error,
    if (stackTrace != null) 'stackTrace': stackTrace,
  };

  @override
  String toString() {
    final timeStr = timestamp.toIso8601String().substring(11, 19);
    final errStr = error != null ? ' | error: $error' : '';
    return '[$timeStr][$level][$tag] $message$errStr';
  }
}

class LogService extends ChangeNotifier {
  static final LogService instance = LogService._internal();
  factory LogService() => instance;
  LogService._internal();

  static const int maxCapacity = 200;
  static const String prefShakeKey = 'spinbite_shake_to_report';

  final List<LogEntry> _buffer = [];
  bool _isShakeToReportEnabled = true;
  bool _isInitialized = false;

  bool get isShakeToReportEnabled => _isShakeToReportEnabled;
  bool get isInitialized => _isInitialized;
  List<LogEntry> get logs => List.unmodifiable(_buffer);

  Future<void> init({SharedPreferences? prefs}) async {
    if (_isInitialized) return;
    try {
      final p = prefs ?? await SharedPreferences.getInstance();
      _isShakeToReportEnabled = p.getBool(prefShakeKey) ?? true;
    } catch (_) {
      _isShakeToReportEnabled = true;
    }
    _isInitialized = true;
    info('SYSTEM', 'LogService initialized. Shake detection active.');
  }

  Future<void> setShakeToReportEnabled(bool enabled, {SharedPreferences? prefs}) async {
    _isShakeToReportEnabled = enabled;
    scheduleMicrotask(notifyListeners);
    try {
      final p = prefs ?? await SharedPreferences.getInstance();
      await p.setBool(prefShakeKey, enabled);
    } catch (_) {}
    info('SETTINGS', 'Shake to report preference updated to $enabled.');
  }

  void log(String level, String tag, String message, {Object? error, StackTrace? stackTrace}) {
    final entry = LogEntry(
      timestamp: DateTime.now(),
      level: level,
      tag: tag,
      message: message,
      error: error?.toString(),
      stackTrace: stackTrace?.toString(),
    );

    if (_buffer.length >= maxCapacity) {
      _buffer.removeAt(0);
    }
    _buffer.add(entry);

    debugPrint(entry.toString());
    scheduleMicrotask(notifyListeners);
  }

  void info(String tag, String message) => log('INFO', tag, message);
  void warn(String tag, String message, [Object? error]) => log('WARN', tag, message, error: error);
  void error(String tag, String message, [Object? error, StackTrace? stackTrace]) =>
      log('ERROR', tag, message, error: error, stackTrace: stackTrace);
  void debug(String tag, String message) => log('DEBUG', tag, message);

  void clearLogs() {
    _buffer.clear();
    scheduleMicrotask(notifyListeners);
  }

  String exportLogsAsJson() {
    final list = _buffer.map((e) => e.toJson()).toList();
    return jsonEncode({
      'app': 'SpinBite',
      'exportedAt': DateTime.now().toIso8601String(),
      'entryCount': list.length,
      'logs': list,
    });
  }

  Future<Map<String, dynamic>> Function(Map<String, dynamic> payload)? _telemetryDispatcher;

  void setTelemetryDispatcher(Future<Map<String, dynamic>> Function(Map<String, dynamic> payload)? dispatcher) {
    _telemetryDispatcher = dispatcher;
  }

  Future<Map<String, dynamic>> sendLogs({
    String? userFeedback,
    Future<Map<String, dynamic>> Function(Map<String, dynamic> payload)? dispatcher,
  }) async {
    info('TELEMETRY', 'Diagnostic report generated with ${_buffer.length} logs.');
    final payload = {
      'timestamp': DateTime.now().toIso8601String(),
      'user_feedback': userFeedback ?? 'Reported via shake gesture',
      'log_count': _buffer.length,
      'logs': _buffer.map((e) => e.toJson()).toList(),
    };

    final sendFn = dispatcher ?? _telemetryDispatcher;
    String? reportId;
    if (sendFn != null) {
      try {
        final res = await sendFn(payload);
        reportId = res['report_id']?.toString();
      } catch (e) {
        warn('TELEMETRY', 'Remote telemetry dispatch skipped: $e');
      }
    }

    final result = <String, dynamic>{
      'success': true,
      'entriesCount': _buffer.length,
      'payload': payload,
    };
    if (reportId != null) {
      result['reportId'] = reportId;
    }
    return result;
  }

  void setupGlobalErrorHooks() {
    FlutterError.onError = (details) {
      error('FLUTTER_ERROR', details.exceptionAsString(), details.exception, details.stack);
      FlutterError.presentError(details);
    };

    PlatformDispatcher.instance.onError = (errorObj, stack) {
      error('PLATFORM_ERROR', errorObj.toString(), errorObj, stack);
      return false;
    };
  }
}

final logServiceProvider = Provider<LogService>((ref) {
  return LogService.instance;
});


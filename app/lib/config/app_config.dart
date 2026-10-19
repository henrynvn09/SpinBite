import 'dart:async';
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart';

/// Centralized compile-time configuration provider for SpinBite.
///
/// All values are compile-time constants supplied via `--dart-define-from-file`
/// or `--dart-define`. No backend base URLs or API keys are hardcoded in source.
class AppConfig {
  /// The active remote API endpoint URL supplied at compile time.
  static const String apiBaseUrl = String.fromEnvironment('API_BASE_URL');

  /// Backwards-compatible alias for apiBaseUrl.
  static String get remoteBaseUrl => activeBaseUrl;

  /// Optional Google Places API key supplied at compile time.
  static const String googlePlacesApiKey = String.fromEnvironment('GOOGLE_PLACES_API_KEY');

  /// Default scan radius in miles.
  static const String _defaultRadiusMilesStr = String.fromEnvironment(
    'DEFAULT_RADIUS_MILES',
    defaultValue: '10.0',
  );
  static double get defaultRadiusMiles =>
      double.tryParse(_defaultRadiusMilesStr) ?? 10.0;

  /// Default dish pool size on wheel.
  static const int defaultDishPoolSize = int.fromEnvironment(
    'DEFAULT_DISH_POOL_SIZE',
    defaultValue: 8,
  );

  /// Whether a remote base URL has been configured.
  static bool get hasRemoteBaseUrl => activeBaseUrl.isNotEmpty;

  /// Test override support for unit and widget testing.
  static String? _testApiBaseUrl;
  static double? _testRadiusMiles;
  static int? _testDishPoolSize;

  /// Resolved active API base URL (prefers test override if configured).
  static String get activeBaseUrl {
    if (_testApiBaseUrl != null) return _testApiBaseUrl!;
    if (apiBaseUrl.isNotEmpty) return apiBaseUrl;
    if (kIsWeb) {
      final origin = Uri.base.origin;
      if (origin.isNotEmpty && origin != 'null') return origin;
    }
    return '';
  }

  /// Resolved active default radius.
  static double get activeDefaultRadiusMiles => _testRadiusMiles ?? defaultRadiusMiles;

  /// Resolved active default dish pool size.
  static int get activeDefaultDishPoolSize => _testDishPoolSize ?? defaultDishPoolSize;

  /// Override configuration values for automated testing.
  static void setForTesting({
    String? remoteBaseUrl,
    double? defaultRadiusMiles,
    int? defaultDishPoolSize,
  }) {
    if (remoteBaseUrl != null) _testApiBaseUrl = remoteBaseUrl;
    if (defaultRadiusMiles != null) _testRadiusMiles = defaultRadiusMiles;
    if (defaultDishPoolSize != null) _testDishPoolSize = defaultDishPoolSize;
  }

  /// Reset test overrides.
  static void resetForTesting() {
    _testApiBaseUrl = null;
    _testRadiusMiles = null;
    _testDishPoolSize = null;
  }

  /// Validates that required compile-time constants are provided.
  /// Throws a StateError on startup if API_BASE_URL is missing.
  static void validate() {
    if (_testApiBaseUrl != null) return;
    if (kDebugMode && PlatformEnvironment.isTest) return;
    if (activeBaseUrl.isEmpty) {
      throw StateError(
        'API_BASE_URL is not configured. SpinBite must be built with compile-time environment flags, '
        'e.g. flutter run --dart-define-from-file=.env or flutter build apk --dart-define-from-file=.env',
      );
    }
  }

  /// Deprecated initialization method maintained for backwards compatibility.
  static Future<void> init() async {
    validate();
  }
}

/// Helper to detect if execution is within flutter_test.
class PlatformEnvironment {
  static bool get isTest {
    try {
      if (kIsWeb) return false;
      return Zone.current[#test.declarer] != null ||
          Platform.environment.containsKey('FLUTTER_TEST');
    } catch (_) {
      return false;
    }
  }
}


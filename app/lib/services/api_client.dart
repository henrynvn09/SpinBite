import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:app/config/app_config.dart';
import 'package:app/models/wheel_candidate.dart';
import 'package:app/services/log_service.dart';

abstract class SpinBiteApiClient {
  Future<List<String>> getCuisines();
  Future<Map<String, dynamic>> getConfig();
  Future<List<WheelCandidate>> getWheelCandidates({
    required String mode,
    String? cuisine,
    String? dish,
    List<String>? dietary,
    required double lat,
    required double lng,
    double radius = 15000,
    int count = 8,
    String? provider,
    double? minRating,
    int? minReviews,
  });
  Future<String?> reverseGeocode({required double lat, required double lng});
  Future<Map<String, dynamic>> sendTelemetry(Map<String, dynamic> reportPayload);
}

class HttpSpinBiteApiClient implements SpinBiteApiClient {
  static String get defaultBaseUrl => AppConfig.remoteBaseUrl;

  final String baseUrl;
  final http.Client client;

  HttpSpinBiteApiClient({
    String? baseUrl,
    http.Client? client,
  })  : baseUrl = baseUrl ?? defaultBaseUrl,
        client = client ?? http.Client();

  Future<http.Response> _getWithFallback(Uri uri, {Duration timeout = const Duration(seconds: 15)}) async {
    try {
      return await client.get(uri).timeout(timeout);
    } catch (e) {
      LogService.instance.warn('NETWORK', 'Request to $uri failed: $e');
      rethrow;
    }
  }

  Future<http.Response> _postWithFallback(
    Uri uri, {
    Map<String, String>? headers,
    Object? body,
    Duration timeout = const Duration(seconds: 15),
  }) async {
    try {
      return await client.post(uri, headers: headers, body: body).timeout(timeout);
    } catch (e) {
      LogService.instance.warn('NETWORK', 'POST to $uri failed: $e');
      rethrow;
    }
  }

  @override
  Future<List<String>> getCuisines() async {
    final uri = Uri.parse('$baseUrl/api/v1/cuisines');
    LogService.instance.info('NETWORK', 'GET $uri');
    try {
      final response = await _getWithFallback(uri);
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data is Map && data['cuisines'] is List) {
          final List list = data['cuisines'];
          final results = list.map((e) => e.toString()).toList();
          LogService.instance.info('NETWORK', 'Cuisines loaded: ${results.length} items');
          return results;
        }
        return [];
      }
      LogService.instance.warn('NETWORK', 'Cuisines failed with status: ${response.statusCode}');
      throw Exception('Failed to fetch cuisines: ${response.statusCode}');
    } catch (e, st) {
      LogService.instance.error('NETWORK', 'Cuisines request exception: $e', e, st);
      rethrow;
    }
  }

  @override
  Future<Map<String, dynamic>> getConfig() async {
    try {
      final uri = Uri.parse('$baseUrl/api/v1/config');
      final response = await _getWithFallback(uri, timeout: const Duration(seconds: 5));
      if (response.statusCode == 200) {
        final decoded = json.decode(response.body);
        if (decoded is Map<String, dynamic>) return decoded;
      }
    } catch (_) {}
    return {};
  }

  @override
  Future<List<WheelCandidate>> getWheelCandidates({
    required String mode,
    String? cuisine,
    String? dish,
    List<String>? dietary,
    required double lat,
    required double lng,
    double radius = 15000,
    int count = 8,
    String? provider,
    double? minRating,
    int? minReviews,
  }) async {
    final queryParams = {
      'mode': mode,
      'lat': lat.toString(),
      'lng': lng.toString(),
      'radius': radius.toString(),
      'count': count.toString(),
    };
    if (cuisine != null && cuisine.isNotEmpty) {
      queryParams['cuisine'] = cuisine;
    }
    if (dish != null && dish.isNotEmpty) {
      queryParams['dish'] = dish;
    }
    if (dietary != null && dietary.isNotEmpty) {
      queryParams['dietary'] = dietary.join(',');
    }
    if (provider != null && provider.isNotEmpty) {
      queryParams['provider'] = provider;
    }
    if (minRating != null && minRating > 0) {
      queryParams['min_rating'] = minRating.toString();
    }
    if (minReviews != null && minReviews > 0) {
      queryParams['min_reviews'] = minReviews.toString();
    }

    final uri = Uri.parse('$baseUrl/api/v1/wheel/candidates').replace(queryParameters: queryParams);
    LogService.instance.info('NETWORK', 'Fetching candidates: mode=$mode count=$count');
    try {
      final response = await _getWithFallback(uri);
      if (response.statusCode == 200) {
        final decoded = json.decode(response.body);
        if (decoded is! List) return [];
        final list = decoded.whereType<Map<String, dynamic>>().map(WheelCandidate.fromJson).toList();
        LogService.instance.info('NETWORK', 'Candidates loaded: ${list.length} options');
        return list;
      }
      String message = 'Failed to fetch candidates: ${response.statusCode}';
      try {
        final errBody = json.decode(response.body);
        if (errBody is Map && errBody['error'] != null) {
          message = errBody['error'].toString();
        }
      } catch (_) {}
      LogService.instance.warn('NETWORK', 'Candidate fetch failed: $message');
      throw Exception(message);
    } catch (e, st) {
      if (e is! Exception || !e.toString().contains('Failed to fetch candidates')) {
        LogService.instance.error('NETWORK', 'Candidate fetch exception: $e', e, st);
      }
      rethrow;
    }
  }

  @override
  Future<String?> reverseGeocode({required double lat, required double lng}) async {
    final uri = Uri.parse('$baseUrl/api/v1/location/reverse?lat=$lat&lng=$lng');
    LogService.instance.info('NETWORK', 'GET $uri');
    try {
      final response = await _getWithFallback(uri, timeout: const Duration(seconds: 4));
      if (response.statusCode == 200) {
        final decoded = json.decode(response.body);
        if (decoded is Map<String, dynamic>) {
          final displayName = decoded['display_name'] as String?;
          if (displayName != null && displayName.trim().isNotEmpty) {
            return displayName.trim();
          }
        }
      }
    } catch (e) {
      LogService.instance.warn('NETWORK', 'Reverse geocode failed: $e');
    }
    return null;
  }

  @override
  Future<Map<String, dynamic>> sendTelemetry(Map<String, dynamic> reportPayload) async {
    final uri = Uri.parse('$baseUrl/api/v1/telemetry');
    LogService.instance.info('TELEMETRY', 'POST $uri');
    try {
      final response = await _postWithFallback(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: json.encode(reportPayload),
      );

      if (response.statusCode == 201 || response.statusCode == 200) {
        final decoded = json.decode(response.body);
        if (decoded is Map<String, dynamic>) {
          LogService.instance.info('TELEMETRY', 'Report uploaded successfully: ${decoded['report_id']}');
          return decoded;
        }
      }
      throw Exception('Server returned ${response.statusCode}: ${response.body}');
    } catch (e) {
      LogService.instance.warn('TELEMETRY', 'Telemetry upload offline fallback: $e');
      return {
        'status': 'offline',
        'error': e.toString(),
      };
    }
  }
}


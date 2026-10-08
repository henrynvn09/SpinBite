import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:app/models/wheel_candidate.dart';

abstract class SpinBiteApiClient {
  Future<List<String>> getCuisines();
  Future<List<WheelCandidate>> getWheelCandidates({
    required String mode,
    String? cuisine,
    List<String>? dietary,
    double lat = 32.7767,
    double lng = -96.7970,
    double radius = 15000,
    int count = 8,
  });
}

class HttpSpinBiteApiClient implements SpinBiteApiClient {
  final String baseUrl;
  final http.Client client;

  HttpSpinBiteApiClient({
    this.baseUrl = 'http://localhost:8080',
    http.Client? client,
  }) : client = client ?? http.Client();

  @override
  Future<List<String>> getCuisines() async {
    final uri = Uri.parse('$baseUrl/api/v1/cuisines');
    final response = await client.get(uri);
    if (response.statusCode == 200) {
      final data = json.decode(response.body);
      final List list = data['cuisines'] ?? [];
      return list.map((e) => e.toString()).toList();
    }
    throw Exception('Failed to fetch cuisines: ${response.statusCode}');
  }

  @override
  Future<List<WheelCandidate>> getWheelCandidates({
    required String mode,
    String? cuisine,
    List<String>? dietary,
    double lat = 32.7767,
    double lng = -96.7970,
    double radius = 15000,
    int count = 8,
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
    if (dietary != null && dietary.isNotEmpty) {
      queryParams['dietary'] = dietary.join(',');
    }

    final uri = Uri.parse('$baseUrl/api/v1/wheel/candidates').replace(queryParameters: queryParams);
    final response = await client.get(uri);
    if (response.statusCode == 200) {
      final List data = json.decode(response.body);
      return data.map((item) => WheelCandidate.fromJson(item)).toList();
    }
    throw Exception('Failed to fetch candidates: ${response.statusCode}');
  }
}

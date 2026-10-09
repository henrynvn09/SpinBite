import 'package:app/models/wheel_candidate.dart';
import 'package:app/services/api_client.dart';

class MockSpinBiteApiClient implements SpinBiteApiClient {
  List<String> mockCuisines = [
    'Vietnamese',
    'Mexican',
    'Italian',
    'Japanese',
    'Thai',
    'American',
    'BBQ',
    'Indian',
  ];

  Map<String, List<WheelCandidate>> mockCandidatesByMode = {
    'cuisine': [
      WheelCandidate(id: '1', title: 'Vietnamese', subtitle: 'Cuisine', mode: 'cuisine', rating: 4.8),
      WheelCandidate(id: '2', title: 'Mexican', subtitle: 'Cuisine', mode: 'cuisine', rating: 4.7),
      WheelCandidate(id: '3', title: 'Italian', subtitle: 'Cuisine', mode: 'cuisine', rating: 4.9),
      WheelCandidate(id: '4', title: 'Japanese', subtitle: 'Cuisine', mode: 'cuisine', rating: 4.8),
      WheelCandidate(id: '5', title: 'Thai', subtitle: 'Cuisine', mode: 'cuisine', rating: 4.6),
      WheelCandidate(id: '6', title: 'BBQ', subtitle: 'Cuisine', mode: 'cuisine', rating: 4.7),
      WheelCandidate(id: '7', title: 'Indian', subtitle: 'Cuisine', mode: 'cuisine', rating: 4.8),
      WheelCandidate(id: '8', title: 'American', subtitle: 'Cuisine', mode: 'cuisine', rating: 4.5),
    ],
    'dish': [
      WheelCandidate(id: '101', title: 'Phở Bò', subtitle: 'Pho Saigon • \$14.50', mode: 'dish', rating: 4.9, price: 14.50),
      WheelCandidate(id: '102', title: 'Street Tacos', subtitle: 'Taqueria Los Gallos • \$11.00', mode: 'dish', rating: 4.7, price: 11.00),
      WheelCandidate(id: '103', title: 'Margherita Pizza', subtitle: 'Trattoria Lucca • \$18.00', mode: 'dish', rating: 4.8, price: 18.00),
      WheelCandidate(id: '104', title: 'Tonkotsu Ramen', subtitle: 'Maru Ramen • \$15.50', mode: 'dish', rating: 4.9, price: 15.50),
      WheelCandidate(id: '105', title: 'Pad Thai', subtitle: 'Thai Spice • \$13.50', mode: 'dish', rating: 4.6, price: 13.50),
      WheelCandidate(id: '106', title: 'Smoked Brisket', subtitle: 'Lockhart BBQ • \$22.00', mode: 'dish', rating: 4.8, price: 22.00),
      WheelCandidate(id: '107', title: 'Chicken Tikka', subtitle: 'Spice Bazaar • \$16.00', mode: 'dish', rating: 4.7, price: 16.00),
      WheelCandidate(id: '108', title: 'Cheeseburger', subtitle: 'Rodeo Burger • \$12.50', mode: 'dish', rating: 4.6, price: 12.50),
    ],
    'restaurant': [
      WheelCandidate(id: '201', title: 'Pho Saigon', subtitle: '123 Main St • ★ 4.9', mode: 'restaurant', rating: 4.9, mapUrl: 'https://maps.google.com'),
      WheelCandidate(id: '202', title: 'Taqueria Los Gallos', subtitle: '456 Oak St • ★ 4.7', mode: 'restaurant', rating: 4.7, mapUrl: 'https://maps.google.com'),
      WheelCandidate(id: '203', title: 'Trattoria Lucca', subtitle: '789 Pine St • ★ 4.8', mode: 'restaurant', rating: 4.8, mapUrl: 'https://maps.google.com'),
      WheelCandidate(id: '204', title: 'Maru Ramen', subtitle: '321 Elm St • ★ 4.9', mode: 'restaurant', rating: 4.9, mapUrl: 'https://maps.google.com'),
      WheelCandidate(id: '205', title: 'Thai Spice', subtitle: '654 Maple St • ★ 4.6', mode: 'restaurant', rating: 4.6, mapUrl: 'https://maps.google.com'),
      WheelCandidate(id: '206', title: 'Lockhart BBQ', subtitle: '987 Cedar St • ★ 4.8', mode: 'restaurant', rating: 4.8, mapUrl: 'https://maps.google.com'),
      WheelCandidate(id: '207', title: 'Spice Bazaar', subtitle: '159 Walnut St • ★ 4.7', mode: 'restaurant', rating: 4.7, mapUrl: 'https://maps.google.com'),
      WheelCandidate(id: '208', title: 'Rodeo Burger', subtitle: '753 Birch St • ★ 4.6', mode: 'restaurant', rating: 4.6, mapUrl: 'https://maps.google.com'),
    ],
  };

  bool shouldThrow = false;

  @override
  Future<List<String>> getCuisines() async {
    if (shouldThrow) throw Exception('Mock Network Error');
    return mockCuisines;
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
    if (shouldThrow) throw Exception('Mock Network Error');
    final list = mockCandidatesByMode[mode] ?? mockCandidatesByMode['restaurant']!;
    return list.take(count).toList();
  }
}

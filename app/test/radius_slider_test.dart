import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:app/models/wheel_candidate.dart';
import 'package:app/providers/wheel_provider.dart';
import 'package:app/screens/home_screen.dart';
import 'package:app/services/api_client.dart';
import 'package:app/widgets/radius_slider.dart';
import 'package:app/widgets/scan_filter_panel.dart';

class MockRadiusApiClient implements SpinBiteApiClient {
  double lastRequestedRadius = 0.0;
  int lastRequestedCount = 8;
  String? lastRequestedMode;

  @override
  Future<List<String>> getCuisines() async {
    return ['Mexican', 'Italian', 'Vietnamese'];
  }

  @override
  Future<Map<String, dynamic>> getConfig() async => {};

  @override
  Future<List<WheelCandidate>> getWheelCandidates({
    required String mode,
    String? cuisine,
    String? dish,
    List<String>? dietary,
    double lat = 32.7767,
    double lng = -96.7970,
    double radius = 15000,
    int count = 8,
    String? provider,
    double? minRating,
    int? minReviews,
  }) async {
    lastRequestedMode = mode;
    lastRequestedRadius = radius;
    lastRequestedCount = count;

    return List.generate(
      count,
      (i) => WheelCandidate(
        id: 'c_$i',
        title: 'Option $i',
        subtitle: 'Within radius',
        mode: mode,
        rating: 4.6,
      ),
    );
  }

  @override
  Future<Map<String, dynamic>> sendTelemetry(Map<String, dynamic> reportPayload) async => {};
}

void main() {
  group('RadiusSlider Widget Tests', () {
    testWidgets('Renders label, 10 mi badge, slider, and preset pills', (tester) async {
      double changedMiles = 10.0;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: RadiusSlider(
              currentMiles: 10.0,
              onRadiusChanged: (val) => changedMiles = val,
            ),
          ),
        ),
      );

      expect(find.text('Radius:'), findsOneWidget);
      expect(find.text('10 mi'), findsOneWidget);
      expect(find.text('5'), findsOneWidget);
      expect(find.text('10'), findsOneWidget);
      expect(find.text('15'), findsOneWidget);
      expect(find.text('25'), findsOneWidget);
      expect(find.byType(Slider), findsOneWidget);

      // Tap 25 preset
      await tester.tap(find.text('25'));
      await tester.pumpAndSettle();
      expect(changedMiles, 25.0);

      // Tap 5 preset
      await tester.tap(find.text('5'));
      await tester.pumpAndSettle();
      expect(changedMiles, 5.0);
    });
  });

  group('WheelNotifier Radius Unit Tests', () {
    test('Default radius is 10 miles and clamps between 1 and 40 miles', () {
      final mockClient = MockRadiusApiClient();
      final container = ProviderContainer(
        overrides: [
          apiClientProvider.overrideWithValue(mockClient),
        ],
      );
      final notifier = container.read(wheelProvider.notifier);

      expect(container.read(wheelProvider).radiusMiles, 10.0);

      notifier.setRadiusMiles(25.0);
      expect(container.read(wheelProvider).radiusMiles, 25.0);

      notifier.setRadiusMiles(0.2);
      expect(container.read(wheelProvider).radiusMiles, 1.0);

      notifier.setRadiusMiles(120.0);
      expect(container.read(wheelProvider).radiusMiles, 40.0);
    });

    test('loadCandidates converts radiusMiles to meters and passes to API', () async {
      final mockClient = MockRadiusApiClient();
      final container = ProviderContainer(
        overrides: [
          apiClientProvider.overrideWithValue(mockClient),
        ],
      );
      final notifier = container.read(wheelProvider.notifier);

      // Change radius from default 10 to 25
      notifier.setRadiusMiles(25.0);
      await container.pump();

      // 25 miles in meters is approx 40233.5
      expect(mockClient.lastRequestedRadius, closeTo(40233.5, 1.0));

      // Change radius back to 5
      notifier.setRadiusMiles(5.0);
      await container.pump();

      // 5 miles in meters is approx 8046.7
      expect(mockClient.lastRequestedRadius, closeTo(8046.7, 1.0));
    });
  });

  group('HomeScreen RadiusSlider Integration Tests', () {
    testWidgets('RadiusSlider is always visible across modes and triggers reload with new radius', (tester) async {
      final mockClient = MockRadiusApiClient();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            apiClientProvider.overrideWithValue(mockClient),
          ],
          child: const MaterialApp(
            home: HomeScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // ScanFilterPanel is hidden in cuisine mode
      expect(find.byType(ScanFilterPanel), findsNothing);

      // Switch to Restaurant mode, ScanFilterPanel with radius is present
      await tester.tap(find.text('🏪 Restaurant'));
      await tester.pumpAndSettle();

      expect(find.byType(ScanFilterPanel), findsOneWidget);
      expect(find.text('10 mi'), findsOneWidget);

      // Tap 25 preset pill
      await tester.tap(find.text('25'));
      await tester.pumpAndSettle();

      expect(mockClient.lastRequestedRadius, closeTo(40233.5, 1.0));

      // Switch to Dish mode, ScanFilterPanel remains visible
      await tester.tap(find.text('🍲 Dish'));
      await tester.pumpAndSettle();

      expect(find.byType(ScanFilterPanel), findsOneWidget);

      // Switch back to Cuisine mode, ScanFilterPanel is hidden
      await tester.tap(find.text('🍜 Cuisine'));
      await tester.pumpAndSettle();

      expect(find.byType(ScanFilterPanel), findsNothing);
    });
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:app/models/wheel_candidate.dart';
import 'package:app/providers/wheel_provider.dart';
import 'package:app/screens/home_screen.dart';
import 'package:app/services/api_client.dart';
import 'package:app/widgets/cuisine_filter_bar.dart';
import 'package:app/widgets/dish_pool_slider.dart';
import 'package:app/widgets/scan_filter_panel.dart';

class MockPoolApiClient implements SpinBiteApiClient {
  int lastRequestedCount = 8;
  String? lastRequestedCuisine;
  String? lastRequestedMode;

  @override
  Future<List<String>> getCuisines() async {
    return ['Mexican', 'Italian', 'Vietnamese', 'Japanese'];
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
    lastRequestedCuisine = cuisine;
    lastRequestedCount = count;

    return List.generate(
      count,
      (i) => WheelCandidate(
        id: '$i',
        title: 'Dish $i ($cuisine)',
        subtitle: 'Restaurant $i',
        mode: mode,
        rating: 4.5,
      ),
    );
  }

  @override
  Future<Map<String, dynamic>> sendTelemetry(Map<String, dynamic> reportPayload) async => {};
}

void main() {
  group('DishPoolSlider Widget Tests', () {
    testWidgets('Renders label, badge, slider and preset pills', (tester) async {
      int updatedCount = 8;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DishPoolSlider(
              currentCount: 8,
              onCountChanged: (val) => updatedCount = val,
            ),
          ),
        ),
      );

      expect(find.text('Dishes:'), findsOneWidget);
      expect(find.text('8'), findsNWidgets(2)); // Badge and preset pill
      expect(find.text('20'), findsOneWidget);
      expect(find.text('50'), findsOneWidget);
      expect(find.text('100'), findsOneWidget);
      expect(find.byType(Slider), findsOneWidget);

      // Tap 100 preset
      await tester.tap(find.text('100'));
      await tester.pumpAndSettle();
      expect(updatedCount, 100);

      // Tap 50 preset
      await tester.tap(find.text('50'));
      await tester.pumpAndSettle();
      expect(updatedCount, 50);
    });
  });

  group('CuisineFilterBar Widget Tests', () {
    testWidgets('Renders All Cuisines and custom cuisines', (tester) async {
      String? selected;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CuisineFilterBar(
              cuisines: const ['Mexican', 'Italian', 'Vietnamese'],
              selectedCuisine: null,
              onCuisineSelected: (val) => selected = val,
            ),
          ),
        ),
      );

      expect(find.text('Filter by Cuisine:'), findsOneWidget);
      expect(find.text('All Cuisines'), findsOneWidget);
      expect(find.text('Mexican'), findsOneWidget);
      expect(find.text('Italian'), findsOneWidget);

      // Tap Mexican
      await tester.tap(find.text('Mexican'));
      await tester.pumpAndSettle();
      expect(selected, 'Mexican');
    });

    testWidgets('Shows Clear button when a cuisine is active', (tester) async {
      String? selected = 'Mexican';

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CuisineFilterBar(
              cuisines: const ['Mexican', 'Italian'],
              selectedCuisine: selected,
              onCuisineSelected: (val) => selected = val,
            ),
          ),
        ),
      );

      expect(find.text('Clear'), findsOneWidget);
      await tester.tap(find.text('Clear'));
      await tester.pumpAndSettle();
      expect(selected, isNull);
    });
  });

  group('WheelNotifier Pool & Cuisine Unit Tests', () {
    test('setDishPoolSize clamps between 2 and 100', () {
      final container = ProviderContainer(
        overrides: [
          apiClientProvider.overrideWithValue(MockPoolApiClient()),
        ],
      );
      final notifier = container.read(wheelProvider.notifier);

      notifier.setDishPoolSize(50);
      expect(container.read(wheelProvider).dishPoolSize, 50);

      notifier.setDishPoolSize(150);
      expect(container.read(wheelProvider).dishPoolSize, 100);

      notifier.setDishPoolSize(1);
      expect(container.read(wheelProvider).dishPoolSize, 2);
    });

    test('selectCuisine switches to dish mode and updates cuisine', () async {
      final mockClient = MockPoolApiClient();
      final container = ProviderContainer(
        overrides: [
          apiClientProvider.overrideWithValue(mockClient),
        ],
      );
      final notifier = container.read(wheelProvider.notifier);

      notifier.setDishPoolSize(100);
      notifier.selectCuisine('Mexican');

      expect(container.read(wheelProvider).activeMode, 'dish');
      expect(container.read(wheelProvider).selectedCuisine, 'Mexican');

      // Allow microtask/async load to complete
      await container.pump();

      expect(mockClient.lastRequestedMode, 'dish');
      expect(mockClient.lastRequestedCuisine, 'Mexican');
      expect(mockClient.lastRequestedCount, 100);
    });
  });

  group('HomeScreen Dish Mode Controls Integration Tests', () {
    testWidgets('Displays unified ScanFilterPanel and activates dish controls when switching to Dish mode', (tester) async {
      final mockClient = MockPoolApiClient();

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

      // Initially in cuisine mode, ScanFilterPanel and dish slider should not be visible
      expect(find.byType(ScanFilterPanel), findsNothing);
      expect(find.text('Dishes:'), findsNothing);

      // Tap Dish mode pill
      await tester.tap(find.text('🍲 Dish'));
      await tester.pumpAndSettle();

      // Now Cuisine strip and Dish slider must be present inside ScanFilterPanel!
      expect(find.byType(ScanFilterPanel), findsOneWidget);
      expect(find.text('Cuisine:'), findsOneWidget);
      expect(find.text('Dishes:'), findsOneWidget);

      // Tap 100 preset in ScanFilterPanel
      await tester.tap(find.text('100'));
      await tester.pumpAndSettle();

      expect(mockClient.lastRequestedCount, 100);
    });
  });
}

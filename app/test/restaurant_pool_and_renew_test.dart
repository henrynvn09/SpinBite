import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:app/models/spin_mode.dart';
import 'package:app/models/wheel_candidate.dart';
import 'package:app/providers/wheel_provider.dart';
import 'package:app/widgets/scan_filter_panel.dart';
import 'mocks/mock_api_client.dart';

void main() {
  final List<WheelCandidate> mock20Places = List.generate(
    20,
    (i) => WheelCandidate(
      id: 'gp_place_$i',
      title: 'Restaurant $i',
      subtitle: '$i Main St',
      mode: 'restaurant',
      rating: 4.5,
      reviewCount: 100 + i,
    ),
  );

  group('Restaurant Pool Slider & Odd-Tap Replenish Tests', () {
    test('WheelNotifier sets restaurantPoolSize and updates wheel slice count', () async {
      final mockClient = MockSpinBiteApiClient();
      mockClient.mockCandidatesByMode['restaurant'] = mock20Places;

      final container = ProviderContainer(
        overrides: [
          apiClientProvider.overrideWithValue(mockClient),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(wheelProvider.notifier);
      await notifier.setSpinMode(SpinMode.restaurant);

      // Default restaurantPoolSize is 8
      expect(container.read(wheelProvider).restaurantPoolSize, 8);
      expect(container.read(wheelProvider).candidates.length, 8);
      expect(container.read(wheelProvider).candidatePool.length, 20);

      // Change pool size to 12
      notifier.setRestaurantPoolSize(12);
      expect(container.read(wheelProvider).restaurantPoolSize, 12);
      expect(container.read(wheelProvider).candidates.length, 12);

      // Change pool size to 4
      notifier.setRestaurantPoolSize(4);
      expect(container.read(wheelProvider).restaurantPoolSize, 4);
      expect(container.read(wheelProvider).candidates.length, 4);
    });

    test('Renew alternates between instant local shuffle and background network replenishment', () async {
      final mockClient = MockSpinBiteApiClient();
      mockClient.mockCandidatesByMode['restaurant'] = mock20Places;

      final container = ProviderContainer(
        overrides: [
          apiClientProvider.overrideWithValue(mockClient),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(wheelProvider.notifier);
      await notifier.setSpinMode(SpinMode.restaurant);

      final initialCandidates = List<WheelCandidate>.from(container.read(wheelProvider).candidates);
      expect(initialCandidates.length, 8);

      // Provide new mock candidates for server query
      final newBatch = [
        WheelCandidate(id: 'gp_new_1', title: 'New Bistro', subtitle: 'New St', mode: 'restaurant', rating: 4.9),
        WheelCandidate(id: 'gp_new_2', title: 'New Cafe', subtitle: 'New Ave', mode: 'restaurant', rating: 4.8),
      ];
      mockClient.mockCandidatesByMode['restaurant'] = newBatch;

      // Tap 1 (odd tap): triggers background network fetch and prepends new places
      await notifier.refreshCurrentMode();
      final poolAfterTap1 = container.read(wheelProvider).candidatePool;
      expect(poolAfterTap1.any((c) => c.id == 'gp_new_1'), true);

      // Clear mock candidates so network call would return empty
      mockClient.mockCandidatesByMode['restaurant'] = [];

      // Tap 2 (even tap): pure local shuffle, does not clear or fail even if mock client has 0 items
      await notifier.refreshCurrentMode();
      expect(container.read(wheelProvider).candidates.isNotEmpty, true);
      expect(container.read(wheelProvider).candidatePool.any((c) => c.id == 'gp_new_1'), true);
    });

    testWidgets('ScanFilterPanel displays Restaurants slider in restaurant mode', (tester) async {
      int updatedSize = 8;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ScanFilterPanel(
              radiusMiles: 10.0,
              onRadiusChanged: (_) {},
              spinMode: SpinMode.restaurant,
              dishPoolSize: 8,
              onDishPoolChanged: (_) {},
              restaurantPoolSize: 8,
              onRestaurantPoolSizeChanged: (val) {
                updatedSize = val;
              },
              cuisines: const [],
              selectedCuisine: null,
              onCuisineSelected: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Check header and slider
      expect(find.text('Restaurants:'), findsOneWidget);
      expect(find.text('8'), findsNWidgets(2)); // Badge and preset pill
      expect(find.text('4'), findsOneWidget);
      expect(find.text('12'), findsOneWidget);
      expect(find.text('20'), findsOneWidget);

      // Tap preset pill 12
      await tester.tap(find.text('12'));
      await tester.pumpAndSettle();
      expect(updatedSize, 12);
    });
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:app/models/spin_mode.dart';
import 'package:app/models/wheel_candidate.dart';
import 'package:app/providers/wheel_provider.dart';
import 'package:app/screens/home_screen.dart';
import 'package:app/services/sound_service.dart';
import 'mocks/mock_api_client.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final cuisineCandidates = [
    WheelCandidate(id: 'c1', title: 'Italian', subtitle: 'Cuisine', mode: 'cuisine', rating: 4.5),
    WheelCandidate(id: 'c2', title: 'Mexican', subtitle: 'Cuisine', mode: 'cuisine', rating: 4.6),
  ];

  final restaurantCandidates = [
    WheelCandidate(id: 'r1', title: 'Pasta Bella', subtitle: 'Restaurant', mode: 'restaurant', rating: 4.7),
    WheelCandidate(id: 'r2', title: 'Taco Haven', subtitle: 'Restaurant', mode: 'restaurant', rating: 4.8),
  ];

  final dishCandidates = [
    WheelCandidate(id: 'd1', title: 'Lasagna', subtitle: 'Dish', mode: 'dish', rating: 4.9),
    WheelCandidate(id: 'd2', title: 'Birria Taco', subtitle: 'Dish', mode: 'dish', rating: 4.9),
  ];

  group('Prefetch & Cached Mode Switching Tests', () {
    test('Prefetches all modes on initial data load', () async {
      final mockClient = MockSpinBiteApiClient();
      mockClient.mockCandidatesByMode['cuisine'] = cuisineCandidates;
      mockClient.mockCandidatesByMode['restaurant'] = restaurantCandidates;
      mockClient.mockCandidatesByMode['dish'] = dishCandidates;

      final container = ProviderContainer(
        overrides: [
          apiClientProvider.overrideWithValue(mockClient),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(wheelProvider.notifier);
      await notifier.prefetchCandidates();

      final state = container.read(wheelProvider);
      expect(state.modeCache.containsKey('cuisine'), true);
      expect(state.modeCache.containsKey('restaurant'), true);
      expect(state.modeCache.containsKey('dish'), true);
      expect(state.modeCache['cuisine']!.length, 2);
      expect(state.modeCache['restaurant']!.length, 2);
    });

    test('Switching modes restores from cache without changing candidate items', () async {
      final mockClient = MockSpinBiteApiClient();
      mockClient.mockCandidatesByMode['cuisine'] = cuisineCandidates;
      mockClient.mockCandidatesByMode['restaurant'] = restaurantCandidates;
      mockClient.mockCandidatesByMode['dish'] = dishCandidates;

      final container = ProviderContainer(
        overrides: [
          apiClientProvider.overrideWithValue(mockClient),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(wheelProvider.notifier);
      await notifier.prefetchCandidates();

      // Switch to restaurant
      await notifier.setSpinMode(SpinMode.restaurant);
      expect(container.read(wheelProvider).activeMode, 'restaurant');
      expect(container.read(wheelProvider).candidates.first.title, 'Pasta Bella');

      // Switch back to cuisine
      await notifier.setSpinMode(SpinMode.cuisine);
      expect(container.read(wheelProvider).activeMode, 'cuisine');
      expect(container.read(wheelProvider).candidates.first.title, 'Italian');
    });

    test('Refresh button triggers fresh candidate fetch for active mode', () async {
      final mockClient = MockSpinBiteApiClient();
      mockClient.mockCandidatesByMode['restaurant'] = restaurantCandidates;

      final container = ProviderContainer(
        overrides: [
          apiClientProvider.overrideWithValue(mockClient),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(wheelProvider.notifier);
      await notifier.setSpinMode(SpinMode.restaurant);

      // Now update mock candidates to simulate fresh shuffle
      final freshCandidates = [
        WheelCandidate(id: 'r3', title: 'Burger Barn', subtitle: 'Restaurant', mode: 'restaurant', rating: 4.9),
        WheelCandidate(id: 'r4', title: 'Sushi Spot', subtitle: 'Restaurant', mode: 'restaurant', rating: 4.8),
      ];
      mockClient.mockCandidatesByMode['restaurant'] = freshCandidates;

      await notifier.refreshCurrentMode();

      expect(container.read(wheelProvider).candidates.first.title, 'Burger Barn');
      expect(container.read(wheelProvider).modeCache['restaurant']!.first.title, 'Burger Barn');
    });
  });

  group('HomeScreen Renew Button & Header ModeSelector Widget Tests', () {
    testWidgets('Renders Renew button next to Show Ranked List and triggers refresh', (tester) async {
      final mockClient = MockSpinBiteApiClient();
      mockClient.mockCandidatesByMode['restaurant'] = restaurantCandidates;
      mockClient.mockCandidatesByMode['cuisine'] = cuisineCandidates;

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

      // In initial cuisine mode, Renew and Show Ranked List must not be visible
      expect(find.text('Renew'), findsNothing);
      expect(find.text('Show Ranked List'), findsNothing);

      // Verify ModeSelector is in the top header row with History and Settings
      expect(find.byIcon(Icons.history_rounded), findsOneWidget);
      expect(find.byIcon(Icons.settings_outlined), findsOneWidget);
      expect(find.text('🍜 Cuisine'), findsOneWidget);
      expect(find.text('🍲 Dish'), findsOneWidget);
      expect(find.text('🏪 Restaurant'), findsOneWidget);

      // Switch to Restaurant mode
      await tester.tap(find.text('🏪 Restaurant'));
      await tester.pumpAndSettle();

      // Verify Renew button is present in Restaurant mode
      expect(find.text('Renew'), findsOneWidget);
      expect(find.byIcon(Icons.refresh_rounded), findsOneWidget);
      expect(find.text('Show Ranked List'), findsOneWidget);

      // Tap Renew button
      await tester.tap(find.text('Renew'));
      await tester.pumpAndSettle();

      expect(find.text('Renew'), findsOneWidget);
    });
  });

  group('SoundService Rolling Loop Tests', () {
    test('startRolling and stopRolling do not throw in test environment', () async {
      await SoundService.instance.init();
      await expectLater(SoundService.instance.startRolling(), completes);
      await expectLater(SoundService.instance.playTick(), completes);
      await expectLater(SoundService.instance.stopRolling(), completes);
    });
  });
}

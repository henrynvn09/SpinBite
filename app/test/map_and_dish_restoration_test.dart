import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:app/models/history_entry.dart';
import 'package:app/models/spin_mode.dart';
import 'package:app/models/wheel_candidate.dart';
import 'package:app/providers/wheel_provider.dart';
import 'package:app/widgets/winner_modal.dart';
import 'package:app/widgets/history_sheet.dart';
import 'mocks/mock_api_client.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final dishCandidate1 = WheelCandidate(
    id: 'd101',
    title: 'Pad Thai',
    subtitle: 'Thai Taste • \$12.99',
    mode: 'dish',
    rating: 4.8,
    mapUrl: 'https://www.google.com/maps/search/?api=1&query=Thai+Taste',
  );

  final dishCandidate2 = WheelCandidate(
    id: 'd102',
    title: 'Green Curry',
    subtitle: 'Siam Kitchen • \$14.50',
    mode: 'dish',
    rating: 4.6,
  );

  final restaurantCandidate = WheelCandidate(
    id: 'r201',
    title: 'Thai Taste',
    subtitle: '123 Main St',
    mode: 'restaurant',
    rating: 4.7,
    mapUrl: 'https://www.google.com/maps/search/?api=1&query=Thai+Taste',
  );

  group('Google Maps Launching & UI Tests', () {
    testWidgets('WinnerModal shows Open in Google Maps button for restaurant winner', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: WinnerModal(
              winner: restaurantCandidate,
              isBookmarked: false,
              onBookmark: () {},
              onRespin: () {},
              onVetoAndRespin: () {},
            ),
          ),
        ),
      );

      expect(find.text('Open in Google Maps'), findsOneWidget);
      expect(find.byIcon(Icons.map), findsOneWidget);

      await tester.tap(find.text('Open in Google Maps'));
      await tester.pumpAndSettle();
    });

    testWidgets('WinnerModal shows Find Restaurants and Open in Google Maps for dish winner with mapUrl', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: WinnerModal(
              winner: dishCandidate1,
              isBookmarked: false,
              onBookmark: () {},
              onRespin: () {},
              onVetoAndRespin: () {},
            ),
          ),
        ),
      );

      expect(find.text('Find Restaurants Serving This'), findsOneWidget);
      expect(find.text('Open in Google Maps'), findsOneWidget);

      await tester.tap(find.text('Open in Google Maps'));
      await tester.pumpAndSettle();
    });

    testWidgets('HistorySheet displays map buttons and triggers openMap', (tester) async {
      final mockClient = MockSpinBiteApiClient();
      final container = ProviderContainer(
        overrides: [
          apiClientProvider.overrideWithValue(mockClient),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(wheelProvider.notifier);
      await notifier.recordWinner(restaurantCandidate);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: Scaffold(
              body: HistorySheet(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final mapButton = find.byTooltip('Open in Maps');
      expect(mapButton, findsOneWidget);
      await tester.tap(mapButton);
      await tester.pumpAndSettle();
    });

    test('WheelCandidate and HistoryEntry serialize and retain coordinates', () {
      final candidateWithCoords = WheelCandidate(
        id: 'r_coords',
        title: 'Whataburger',
        subtitle: '850 Market Pl Blvd, Irving, TX 75063',
        mode: 'restaurant',
        rating: 4.9,
        latitude: 32.9170394,
        longitude: -96.9595296,
        mapUrl: 'https://www.google.com/maps/search/?api=1&query=Whataburger%2C+850+Market+Pl+Blvd%2C+Irving%2C+TX+75063&center=32.9170394,-96.9595296',
      );

      final json = candidateWithCoords.toJson();
      expect(json['latitude'], 32.9170394);
      expect(json['longitude'], -96.9595296);

      final decoded = WheelCandidate.fromJson(json);
      expect(decoded.latitude, 32.9170394);
      expect(decoded.longitude, -96.9595296);
      expect(decoded.mapUrl.contains('&center=32.9170394,-96.9595296'), true);

      final historyEntry = HistoryEntry.fromCandidate(candidateWithCoords);
      expect(historyEntry.latitude, 32.9170394);
      expect(historyEntry.longitude, -96.9595296);
      expect(historyEntry.toJson()['latitude'], 32.9170394);
    });
  });

  group('Dish to Restaurant Bridge & Dish Restoration Tests', () {
    test('Switching from dish to restaurant and back preserves the same dish', () async {
      final mockClient = MockSpinBiteApiClient();
      mockClient.mockCandidatesByMode['dish'] = [dishCandidate1, dishCandidate2];
      mockClient.mockCandidatesByMode['restaurant'] = [restaurantCandidate];

      final container = ProviderContainer(
        overrides: [
          apiClientProvider.overrideWithValue(mockClient),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(wheelProvider.notifier);
      // Start in dish mode
      await notifier.setMode('dish');
      var state = container.read(wheelProvider);
      expect(state.activeMode, 'dish');
      expect(state.candidates.any((c) => c.title == 'Pad Thai'), true);

      // Record winner and bridge to restaurant mode for Pad Thai
      await notifier.recordWinner(dishCandidate1);
      await notifier.setMode('restaurant', dish: dishCandidate1.title, dishCandidate: dishCandidate1);

      state = container.read(wheelProvider);
      expect(state.activeMode, 'restaurant');
      expect(state.selectedDish, 'Pad Thai');
      expect(state.lastDishCandidate?.title, 'Pad Thai');

      // Now switch from restaurant BACK to dishes
      await notifier.setSpinMode(SpinMode.dish);

      state = container.read(wheelProvider);
      expect(state.activeMode, 'dish');
      // The same dish 'Pad Thai' MUST show again
      expect(state.candidates.any((c) => c.title == 'Pad Thai'), true);
      final padThai = state.candidates.firstWhere((c) => c.title == 'Pad Thai');
      expect(padThai.subtitle, 'Thai Taste • \$12.99');
    });

    test('Reloading dish candidates preserves lastDishCandidate in the candidate pool', () async {
      final mockClient = MockSpinBiteApiClient();
      // Suppose backend returns dishes that don't happen to have Pad Thai
      mockClient.mockCandidatesByMode['dish'] = [
        WheelCandidate(id: 'd999', title: 'Pho Ga', subtitle: 'Pho House', mode: 'dish', rating: 4.5),
      ];

      final container = ProviderContainer(
        overrides: [
          apiClientProvider.overrideWithValue(mockClient),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(wheelProvider.notifier);
      await notifier.recordWinner(dishCandidate1);
      await notifier.setMode('restaurant', dish: dishCandidate1.title, dishCandidate: dishCandidate1);

      // Clear cache to simulate refetch
      container.read(wheelProvider.notifier).setMode('dish');
      await container.read(wheelProvider.notifier).loadCandidates();

      final state = container.read(wheelProvider);
      expect(state.activeMode, 'dish');
      expect(state.candidates.any((c) => c.title == 'Pad Thai'), true);
    });
  });
}

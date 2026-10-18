import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:app/main.dart';
import 'package:app/providers/wheel_provider.dart';
import 'package:app/models/wheel_candidate.dart';
import 'package:app/widgets/spinning_wheel.dart';
import 'package:app/widgets/winner_modal.dart';
import 'mocks/mock_api_client.dart';

void main() {
  group('SpinBite UI Component & Flow Tests', () {
    testWidgets('Renders mode pills and spinning wheel', (WidgetTester tester) async {
      final mockClient = MockSpinBiteApiClient();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            apiClientProvider.overrideWithValue(mockClient),
          ],
          child: const SpinBiteApp(),
        ),
      );

      // Verify mode selector
      expect(find.text('🍜 Cuisine'), findsOneWidget);
      expect(find.text('🍲 Dish'), findsOneWidget);
      expect(find.text('🏪 Restaurant'), findsOneWidget);

      await tester.pumpAndSettle();

      // Verify the spinning wheel widget is present
      expect(find.byType(SpinningWheelWidget), findsOneWidget);
      expect(find.text('SPIN!'), findsOneWidget);
    });

    testWidgets('Toggles between wheel and ranked list view', (WidgetTester tester) async {
      final mockClient = MockSpinBiteApiClient();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            apiClientProvider.overrideWithValue(mockClient),
          ],
          child: const SpinBiteApp(),
        ),
      );

      await tester.pumpAndSettle();

      // Switch to restaurant mode where ranked list toggle is present
      await tester.tap(find.text('🏪 Restaurant'));
      await tester.pumpAndSettle();

      // Tap Show Ranked List
      final toggleButton = find.text('Show Ranked List');
      expect(toggleButton, findsOneWidget);
      await tester.tap(toggleButton);
      await tester.pumpAndSettle();

      // Verify ListView rendered
      expect(find.byType(ListView), findsOneWidget);
      expect(find.text('Show Wheel'), findsOneWidget);

      // Tap back to Wheel
      await tester.tap(find.text('Show Wheel'));
      await tester.pumpAndSettle();
      expect(find.byType(SpinningWheelWidget), findsOneWidget);
    });

    testWidgets('Winner modal displays winner details and triggers bridge actions', (WidgetTester tester) async {
      final winner = WheelCandidate(
        id: '1',
        title: 'Vietnamese',
        subtitle: 'Cuisine',
        mode: 'cuisine',
        rating: 4.8,
        reviewCount: 320,
      );

      String? bridgeMode;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: WinnerModal(
              winner: winner,
              onRespin: () {},
              onVetoAndRespin: () {},
              onBridgeAction: (mode) => bridgeMode = mode,
            ),
          ),
        ),
      );

      expect(find.text('We Have a Winner!'), findsOneWidget);
      expect(find.text('Vietnamese'), findsOneWidget);
      expect(find.text('Spin Vietnamese Dishes'), findsOneWidget);

      // Tap bridge button
      await tester.tap(find.text('Spin Vietnamese Dishes'));
      expect(bridgeMode, 'dish');
    });

    testWidgets('Winner modal bookmark button toggles saved state and triggers callback', (WidgetTester tester) async {
      final winner = WheelCandidate(
        id: '1',
        title: 'Vietnamese',
        subtitle: 'Cuisine',
        mode: 'cuisine',
        rating: 4.8,
      );

      bool bookmarked = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: WinnerModal(
              winner: winner,
              isBookmarked: false,
              onBookmark: () => bookmarked = true,
              onRespin: () {},
              onVetoAndRespin: () {},
            ),
          ),
        ),
      );

      expect(find.byIcon(Icons.bookmark_border), findsOneWidget);
      expect(find.byIcon(Icons.bookmark), findsNothing);

      await tester.tap(find.byIcon(Icons.bookmark_border));
      await tester.pumpAndSettle();

      expect(bookmarked, true);
      expect(find.byIcon(Icons.bookmark), findsOneWidget);
      expect(find.byIcon(Icons.bookmark_border), findsNothing);
    });

    testWidgets('Winner modal displays dish winner and triggers restaurant bridge action', (WidgetTester tester) async {
      final winner = WheelCandidate(
        id: '101',
        title: 'Phở Bò',
        subtitle: 'Pho Saigon • \$14.50',
        mode: 'dish',
        rating: 4.9,
        price: 14.50,
      );

      String? bridgeMode;

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: Scaffold(
            body: WinnerModal(
              winner: winner,
              onRespin: () {},
              onVetoAndRespin: () {},
              onBridgeAction: (mode) => bridgeMode = mode,
            ),
          ),
        ),
      );

      expect(find.text('We Have a Winner!'), findsOneWidget);
      expect(find.text('Phở Bò'), findsOneWidget);
      expect(find.text('Find Restaurants Serving This'), findsOneWidget);

      await tester.tap(find.text('Find Restaurants Serving This'));
      expect(bridgeMode, 'restaurant');
    });

    testWidgets('Spinning wheel displays single option card when only 1 candidate exists', (WidgetTester tester) async {
      final singleCandidate = WheelCandidate(
        id: 'single_1',
        title: 'Lone Star Tacos',
        subtitle: 'Only Survivor',
        mode: 'restaurant',
        rating: 4.9,
      );

      WheelCandidate? selectedWinner;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SpinningWheelWidget(
              candidates: [singleCandidate],
              isSpinning: false,
              onSpinTriggered: () {},
              onWinnerSelected: (w) => selectedWinner = w,
            ),
          ),
        ),
      );

      expect(find.text('🎯 Only 1 Option Found'), findsOneWidget);
      expect(find.text('Lone Star Tacos'), findsOneWidget);
      expect(find.text('View Details'), findsOneWidget);

      await tester.tap(find.text('View Details'));
      expect(selectedWinner?.id, 'single_1');
    });
  });
}

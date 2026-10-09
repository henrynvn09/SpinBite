import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:app/main.dart';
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

      // Verify header and mode selector
      expect(find.text('SpinBite'), findsOneWidget);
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
  });
}

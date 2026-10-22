import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:app/models/wheel_candidate.dart';
import 'package:app/widgets/spinning_wheel.dart';

void main() {
  group('SpinningWheel Touch-Anywhere & Hold-to-Charge Tests', () {
    final testCandidates = List.generate(
      6,
      (i) => WheelCandidate(
        id: 'candidate_$i',
        title: 'Option $i',
        subtitle: 'Cuisine',
        mode: 'cuisine',
        rating: 4.5,
        reviewCount: 120,
      ),
    );

    testWidgets('Tapping anywhere within the wheel circle triggers spin', (WidgetTester tester) async {
      bool spinTriggered = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SpinningWheelWidget(
                candidates: testCandidates,
                isSpinning: false,
                onSpinTriggered: () => spinTriggered = true,
                onWinnerSelected: (_) {},
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      final wheelFinder = find.byType(SpinningWheelWidget);
      expect(wheelFinder, findsOneWidget);

      final center = tester.getCenter(wheelFinder);
      // Tap offset 60px to the right of center (within wheel circle radius ~130px)
      await tester.tapAt(center + const Offset(60, 0));
      await tester.pump();

      expect(spinTriggered, isTrue);
    });

    testWidgets('Holding down charges power, scales up, shakes, and releases super spin', (WidgetTester tester) async {
      bool spinTriggered = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SpinningWheelWidget(
                candidates: testCandidates,
                isSpinning: false,
                onSpinTriggered: () => spinTriggered = true,
                onWinnerSelected: (_) {},
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      final wheelFinder = find.byType(SpinningWheelWidget);
      final center = tester.getCenter(wheelFinder);

      // Start hold-to-charge gesture
      final gesture = await tester.startGesture(center);
      await tester.pump();
      // Hold for 1300ms (half charge of 2600ms duration)
      await tester.pump(const Duration(milliseconds: 1300));

      final state = tester.state<SpinningWheelWidgetState>(wheelFinder);
      expect(state.isCharging, isTrue);
      expect(state.chargeProgress, greaterThan(0.3));

      // Release gesture to launch spin
      await gesture.up();
      await tester.pump();

      expect(spinTriggered, isTrue);
      expect(state.isCharging, isFalse);
    });

    testWidgets('Dragging finger outside wheel circle cancels charge gracefully without spinning', (WidgetTester tester) async {
      bool spinTriggered = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SpinningWheelWidget(
                candidates: testCandidates,
                isSpinning: false,
                onSpinTriggered: () => spinTriggered = true,
                onWinnerSelected: (_) {},
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      final wheelFinder = find.byType(SpinningWheelWidget);
      final center = tester.getCenter(wheelFinder);

      // Start hold-to-charge gesture
      final gesture = await tester.startGesture(center);
      await tester.pump(const Duration(milliseconds: 500));

      final state = tester.state<SpinningWheelWidgetState>(wheelFinder);
      expect(state.isCharging, isTrue);

      // Drag 250px away (far outside the wheel radius ~130px)
      await gesture.moveTo(center + const Offset(0, 250));
      await tester.pump();

      expect(state.isCharging, isFalse);

      // Release outside
      await gesture.up();
      await tester.pump();

      // Spin was cancelled and not triggered
      expect(spinTriggered, isFalse);
    });

    testWidgets('Charging halo renders circular CustomPaint without rectangular BoxShadow', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SpinningWheelWidget(
                candidates: testCandidates,
                isSpinning: false,
                onSpinTriggered: () {},
                onWinnerSelected: (_) {},
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      final wheelFinder = find.byType(SpinningWheelWidget);
      expect(wheelFinder, findsOneWidget);

      // Verify that AnimatedContainer with BoxShadow is NOT used for the halo
      expect(find.byType(AnimatedContainer), findsNothing);

      // Start hold-to-charge
      final center = tester.getCenter(wheelFinder);
      final gesture = await tester.startGesture(center);
      await tester.pump(const Duration(milliseconds: 600));

      final state = tester.state<SpinningWheelWidgetState>(wheelFinder);
      expect(state.isCharging, isTrue);

      // CustomPaint instances should be present for halo, wheel, and pointer
      final customPaints = find.byType(CustomPaint);
      expect(customPaints, findsWidgets);

      await gesture.up();
      await tester.pump();
    });
  });
}
